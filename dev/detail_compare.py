"""Compare temporal scene stability between two captured Sky Assault frame sets.

The script does not alter screenshots.  It measures world-only luminance changes
after a small global-motion correction, then calls out alternating changes in
low-detail pixels.  That last restriction is important here: a denser pixel
grid should increase edge detail without being treated as flicker by itself.

Example
-------
python dev/detail_compare.py ^
  --reference artifacts/v182/ref/artifacts/v182/visual ^
  --candidate artifacts/v182/visual ^
  --output artifacts/v182/visual-detail-compare.json

The scene is not camera-static and this is not a certification of "no flicker".
It is a repeatable risk comparison for the same scripted route.  Read the saved
frame images alongside the JSON before making a visual-quality claim.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Iterable

import numpy as np
from PIL import Image


# Two 60 Hz simulation ticks produce each 30 fps capture. Boundaries are explicit
# so future visual tests can keep their labels while extending the route.
SEGMENTS = (
    ("coast_bank", 0, 180),
    ("snow_ridge", 180, 300),
    ("moon_escort", 300, 420),
    ("combat_hud", 420, 540),
)
FRAME_RATE = 30


def luminance(path: Path, scale: int = 8) -> np.ndarray:
    """Return a 0..1 luma image by averaging whole blocks to avoid analysis aliasing."""
    with Image.open(path) as image:
        image = image.convert("RGB")
        width = max(1, image.width // scale)
        height = max(1, image.height // scale)
        reduced = image.resize((width, height), Image.Resampling.BOX)
        rgb = np.asarray(reduced, dtype=np.float32) / 255.0
    return rgb[..., 0] * 0.2126 + rgb[..., 1] * 0.7152 + rgb[..., 2] * 0.0722


def frame_paths(folder: Path) -> list[Path]:
    paths = sorted(folder.glob("f[0-9][0-9][0-9][0-9].png"))
    if [p.stem for p in paths] != [f"f{i:04d}" for i in range(SEGMENTS[-1][2])]:
        raise ValueError(f"Expected a continuous 540-frame replay in {folder}")
    return paths


def world_mask(height: int, width: int, hud: bool) -> np.ndarray:
    """Exclude instrumentation, controls and the persistent chase-camera jet."""
    yy, xx = np.mgrid[0:height, 0:width]
    x = (xx + 0.5) / width
    y = (yy + 0.5) / height
    # A broad world band avoids the upper flight HUD and lower touch controls.
    mask = (x > 0.075) & (x < 0.925) & (y > 0.245) & (y < 0.765)
    # The player plane, reticle and its trails occupy this central lower zone.
    mask &= ~((x > 0.255) & (x < 0.745) & (y > 0.395) & (y < 0.90))
    # Side radar and fire/roll controls can overlap the world band in combat.
    if hud:
        mask &= ~((x < 0.245) & (y > 0.34) & (y < 0.72))
        mask &= ~((x > 0.755) & (y > 0.35) & (y < 0.78))
        mask &= ~((x > .31) & (x < .69) & (y < .43))
    return mask


def shift(image: np.ndarray, dx: int, dy: int) -> tuple[np.ndarray, np.ndarray]:
    """Translate image into a zero-filled canvas and return its valid pixels."""
    height, width = image.shape
    result = np.zeros_like(image)
    valid = np.zeros_like(image, dtype=bool)
    source_x0, source_x1 = max(0, -dx), min(width, width - dx)
    source_y0, source_y1 = max(0, -dy), min(height, height - dy)
    target_x0, target_x1 = max(0, dx), min(width, width + dx)
    target_y0, target_y1 = max(0, dy), min(height, height + dy)
    result[target_y0:target_y1, target_x0:target_x1] = image[source_y0:source_y1, source_x0:source_x1]
    valid[target_y0:target_y1, target_x0:target_x1] = True
    return result, valid


def estimate_shift(previous: np.ndarray, current: np.ndarray, mask: np.ndarray) -> tuple[int, int]:
    """Find the small camera translation that best aligns previous to current."""
    best_score = float("inf")
    best = (0, 0)
    # The analysis image is one eighth resolution. Five cells covers a
    # 40-pixel source-frame camera displacement without fitting parallax.
    for dy in range(-5, 6):
        for dx in range(-5, 6):
            moved, valid = shift(previous, dx, dy)
            use = mask & valid
            if use.sum() < 600:
                continue
            # A trimmed mean resists real aircraft, bullets and cloud edges
            # left inside the conservative world mask.
            delta = np.abs(current[use] - moved[use])
            score = float(np.mean(np.partition(delta, int(delta.size * 0.82))[: int(delta.size * 0.82)]))
            if score < best_score:
                best_score, best = score, (dx, dy)
    return best


def local_edge(image: np.ndarray) -> np.ndarray:
    """Compare each cell to its left and upper neighbours to estimate local contrast."""
    right = np.abs(image - np.roll(image, 1, axis=1))
    down = np.abs(image - np.roll(image, 1, axis=0))
    return np.maximum(right, down)


def percentile(values: np.ndarray, q: float) -> float:
    return float(np.percentile(values, q)) if values.size else 0.0


def analyse_segment(images: list[np.ndarray], label: str) -> dict:
    mask = world_mask(*images[0].shape, label == "combat_hud")
    raw_residuals: list[float] = []
    alternating_residuals: list[float] = []
    normalised_residuals: list[float] = []
    quiet_flicker_hits: list[float] = []
    vectors: list[tuple[int, int]] = []

    # Estimate each adjacent pair once. For a triplet the following frame's
    # vector is the inverse of its own forward pair. This keeps a 3-second
    # comparison comfortably fast even for 540-frame captures.
    forward_vectors = [
        estimate_shift(images[index], images[index + 1], mask)
        for index in range(len(images) - 1)
    ]
    for index in range(1, len(images) - 1):
        previous, current, following = images[index - 1 : index + 2]
        previous_shift = forward_vectors[index - 1]
        next_forward = forward_vectors[index]
        following_shift = (-next_forward[0], -next_forward[1])
        aligned_previous, previous_valid = shift(previous, *previous_shift)
        aligned_following, following_valid = shift(following, *following_shift)
        use = mask & previous_valid & following_valid
        if use.sum() < 600:
            continue
        raw = np.abs(current - aligned_previous)
        alternating = np.abs(current - (aligned_previous + aligned_following) * 0.5)
        edge = local_edge(current)
        # Fine, intentional details have a high local edge. Low-edge luminance
        # jumps are the more uncomfortable tree/terrain shimmer signal.
        normalized = alternating / (0.055 + edge)
        quiet = (alternating > 0.060) & (edge < 0.115)
        raw_residuals.append(float(np.mean(raw[use])))
        alternating_residuals.append(float(np.mean(alternating[use])))
        normalised_residuals.append(float(np.mean(np.minimum(normalized[use], 2.5))))
        quiet_flicker_hits.append(float(np.mean(quiet[use])))
        vectors.extend([previous_shift, following_shift])

    def series(values: list[float]) -> dict:
        array = np.asarray(values, dtype=np.float32)
        return {
            "mean": round(float(array.mean()), 6) if array.size else 0.0,
            "p95": round(percentile(array, 95), 6),
        }

    return {
        "segment": label,
        "analysis_frames": len(images),
        "triplet_samples": len(alternating_residuals),
        "world_pixels_per_sample": int(mask.sum()),
        "mean_motion_vector_cells": [
            round(float(np.mean([item[0] for item in vectors])), 3) if vectors else 0.0,
            round(float(np.mean([item[1] for item in vectors])), 3) if vectors else 0.0,
        ],
        "motion_compensated_luma_residual": series(raw_residuals),
        "alternating_luma_residual": series(alternating_residuals),
        "edge_normalised_alternating_residual": series(normalised_residuals),
        "low_detail_flicker_ratio": series(quiet_flicker_hits),
    }


def analyse(folder: Path, seconds: float) -> dict:
    paths = frame_paths(folder)
    images = [luminance(path) for path in paths]
    if any(image.shape != images[0].shape for image in images):
        raise ValueError(f"Frame dimensions differ in {folder}")
    wanted = max(3, round(seconds * FRAME_RATE))
    results = []
    for name, start, end in SEGMENTS:
        selected = images[start:min(end, start + wanted, len(images))]
        if len(selected) >= 3:
            results.append(analyse_segment(selected, name))
    with Image.open(paths[0]) as original:
        source_size = [original.width, original.height]
    return {
        "frame_count_found": len(paths),
        "source_frame_size": source_size,
        "analysis_scale": 8,
        "analysis_frame_size": [images[0].shape[1], images[0].shape[0]],
        "segments": results,
    }


def paired_delta(reference: dict, candidate: dict) -> list[dict]:
    old = {item["segment"]: item for item in reference["segments"]}
    report = []
    for newer in candidate["segments"]:
        older = old.get(newer["segment"])
        if not older:
            continue
        report.append({
            "segment": newer["segment"],
            "low_detail_flicker_ratio_mean_delta": round(
                newer["low_detail_flicker_ratio"]["mean"] - older["low_detail_flicker_ratio"]["mean"], 6
            ),
            "edge_normalised_alternating_residual_mean_delta": round(
                newer["edge_normalised_alternating_residual"]["mean"]
                - older["edge_normalised_alternating_residual"]["mean"], 6
            ),
        })
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path,
                        default=Path("artifacts/v182/ref/artifacts/v182/visual"))
    parser.add_argument("--candidate", type=Path, default=Path("artifacts/v182/visual"))
    parser.add_argument("--output", type=Path, default=Path("artifacts/v182/visual-detail-compare.json"))
    parser.add_argument("--seconds", type=float, default=3.0,
                        help="seconds sampled from the start of each route segment")
    options = parser.parse_args()
    if options.seconds <= 0:
        raise SystemExit("--seconds must be positive")
    reference = analyse(options.reference, options.seconds)
    candidate = analyse(options.candidate, options.seconds)
    if candidate["source_frame_size"] != reference["source_frame_size"]:
        raise SystemExit("Replays must use the same canvas dimensions")
    report = {
        "purpose": "relative temporal-stability comparison for the same captured route",
        "limitations": [
            "This is a risk indicator, not proof that a render is flicker-free.",
            "Global translation corrects camera drift but cannot fully correct parallax, particles, clouds or lighting changes.",
            "The centre aircraft, HUD, radar and touch controls are excluded. Inspect source frames for those areas separately.",
            "The low-detail metric excludes high local edges so a denser intended pixel grid is not automatically penalised.",
        ],
        "method": {
            "frame_rate_assumption": FRAME_RATE,
            "seconds_per_segment": options.seconds,
            "sampling": "first requested seconds of each named route segment",
            "motion_compensation": "trimmed-mean search over plus or minus 5 cells at one-eighth resolution",
            "flicker_signal": "three-frame alternating luminance residual in low-edge world pixels",
            "excluded_regions": "top HUD, lower controls, side radar/buttons and central chase aircraft/trails",
        },
        "reference": reference,
        "candidate": candidate,
        "candidate_minus_reference": paired_delta(reference, candidate),
    }
    options.output.parent.mkdir(parents=True, exist_ok=True)
    options.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print(options.output)
    for row in report["candidate_minus_reference"]:
        print(row["segment"], "low-detail delta", row["low_detail_flicker_ratio_mean_delta"],
              "edge-normalised delta", row["edge_normalised_alternating_residual_mean_delta"])


if __name__ == "__main__":
    main()
