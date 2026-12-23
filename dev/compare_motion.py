"""Measure temporal shimmer proxies in Sky Assault capture videos.

This is a comparative aid, not a perceptual-quality score.  It removes a small
whole-frame camera shift before looking for pixels whose brightness changes and
then immediately changes back.  The latter pattern is useful for spotting
high-frequency sparkle in static-looking foliage and water.

Examples
--------
python dev/compare_motion.py release/SkyAssault-v0.1.1-Pixel.mp4
python dev/compare_motion.py old.mp4 new.mp4 --out artifacts/comfort/metrics
"""
from __future__ import annotations

import argparse
import json
import pathlib
import subprocess
import sys

# Regions on the 320x180 landscape of the separate hands-off, HUD-free flight.
# The free-flight comparison below uses the ordinary scripted turn recording.
STRAIGHT = {
    'near_crowns': (.25, 1.45, 5, 70, 54, 94),
    'far_crowns': (1.0, 3.0, 201, 63, 294, 76),
    'sunlit_water': (7.0, 10.0, 10, 84, 88, 113),
    'approach': (11.5, 14.0, 80, 63, 248, 85),
    'low_pass': (14.5, 17.0, 6, 62, 103, 124),
}

import numpy as np


WIDTH, HEIGHT, FPS = 160, 90, 30


def probe(video: pathlib.Path) -> float:
    """Return duration without relying on a Python video package."""
    result = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "default=noprint_wrappers=1:nokey=1", str(video)],
        check=True, capture_output=True, text=True,
    )
    return float(result.stdout.strip())


def decode(video: pathlib.Path, start: float, seconds: float) -> np.ndarray:
    """Decode an intentionally small, deterministic grayscale proxy."""
    command = [
        "ffmpeg", "-v", "error", "-ss", f"{start:.3f}", "-i", str(video),
        "-t", f"{seconds:.3f}", "-vf", f"fps={FPS},scale={WIDTH}:{HEIGHT}:flags=area",
        "-pix_fmt", "gray", "-f", "rawvideo", "-",
    ]
    result = subprocess.run(command, check=True, capture_output=True)
    count = len(result.stdout) // (WIDTH * HEIGHT)
    if count < 4:
        raise ValueError(f"{video} has too few decoded frames in the requested window")
    return np.frombuffer(result.stdout[:count * WIDTH * HEIGHT], dtype=np.uint8).reshape(count, HEIGHT, WIDTH).astype(np.int16)


def translate(image: np.ndarray, dy: int, dx: int) -> np.ndarray:
    """Shift and fill exposed edges with the nearest source edge."""
    rows = np.clip(np.arange(HEIGHT) - dy, 0, HEIGHT - 1)
    cols = np.clip(np.arange(WIDTH) - dx, 0, WIDTH - 1)
    return image[np.ix_(rows, cols)]


def best_shift(reference: np.ndarray, moving: np.ndarray, limit: int = 3) -> tuple[int, int]:
    """Find a tiny global camera translation using robust absolute error."""
    # Ignore the outer edge where filled pixels would bias the estimate.
    crop = (slice(5, HEIGHT - 5), slice(5, WIDTH - 5))
    best = (10**18, 0, 0)
    for dy in range(-limit, limit + 1):
        for dx in range(-limit, limit + 1):
            error = np.mean(np.abs(reference[crop] - translate(moving, dy, dx)[crop]))
            if error < best[0]:
                best = (float(error), dy, dx)
    return best[1], best[2]


def roi_masks() -> dict[str, np.ndarray]:
    """Approximate clean landscape areas after excluding the cockpit/HUD edges."""
    masks: dict[str, np.ndarray] = {}
    tree = np.zeros((HEIGHT, WIDTH), dtype=bool)
    tree[27:68, 5:155] = True
    tree[:34, :] = False  # sky and horizon
    tree[57:, 20:142] = False  # water and lower controls
    tree[43:, 56:104] = False  # aircraft
    masks["foliage_band"] = tree
    water = np.zeros((HEIGHT, WIDTH), dtype=bool)
    water[47:78, 23:140] = True
    water[62:, :] = False  # controls
    water[:, 56:104] = False  # aircraft
    masks["water_band"] = water
    return masks


def score(frames: np.ndarray, label: str, start: float) -> dict:
    masks = roi_masks()
    pairs: list[tuple[np.ndarray, np.ndarray, np.ndarray]] = []
    shifts: list[tuple[int, int]] = []
    # Each triple is expressed in the centre frame's coordinate system.
    for i in range(1, len(frames) - 1):
        prev = translate(frames[i - 1], *best_shift(frames[i], frames[i - 1]))
        nxt = translate(frames[i + 1], *best_shift(frames[i], frames[i + 1]))
        shifts.append(best_shift(frames[i], frames[i - 1]))
        pairs.append((prev, frames[i], nxt))
    output = {
        "file": label,
        "window_seconds": [round(start, 3), round(start + len(frames) / FPS, 3)],
        "proxy_resolution": [WIDTH, HEIGHT],
        "frames": len(frames),
        "notes": "Scores are comparative shimmer proxies after small global-shift compensation. Lower is calmer within the same capture path.",
        "regions": {},
    }
    for name, mask in masks.items():
        change: list[float] = []
        reversal: list[float] = []
        impulse: list[float] = []
        for prev, current, nxt in pairs:
            before = current - prev
            after = nxt - current
            active = (np.abs(before) >= 9) & (np.abs(after) >= 9) & mask
            change.append(float((np.abs(before)[mask].mean() + np.abs(after)[mask].mean()) / 2))
            # A negative product means a bright-to-dark change was followed by
            # dark-to-bright, or the reverse, in two consecutive frames.
            reversal.append(float(np.mean((before[mask].astype(np.int32) * after[mask]) < 0)))
            impulse.append(float(np.mean((active & (np.abs(before + after) <= 7))[mask])))
        output["regions"][name] = {
            "mean_aligned_change": round(float(np.mean(change)), 3),
            "reversal_fraction": round(float(np.mean(reversal)), 5),
            "strong_return_fraction": round(float(np.mean(impulse)), 5),
        }
    shifts_abs = np.asarray(shifts, dtype=np.int16)
    output["estimated_global_shift_mean_px"] = [round(float(abs(shifts_abs[:, 0]).mean()), 3), round(float(abs(shifts_abs[:, 1]).mean()), 3)]
    return output


def straight_pass(video: pathlib.Path) -> dict:
    """Measure isolated quick brightness reversals at the game's native pixel pitch.

    Use source frames rather than inserting duplicate frames. For a static camera
    heading the fixed ROIs give us roughly the same scenery on both versions.
    Moving edges, in particular trees passing close by, also contribute.
    """
    report = {"file": str(video), "proxy_resolution": [320, 180], "regions": {}}
    for region, (start, end, x, y, x2, y2) in STRAIGHT.items():
        command = ["ffmpeg", "-v", "error", "-ss", str(start), "-i", str(video),
                   "-t", str(end - start), "-vf", "scale=320:180:flags=area",
                   "-fps_mode", "passthrough", "-pix_fmt", "gray", "-f", "rawvideo", "-"]
        data = subprocess.run(command, check=True, capture_output=True).stdout
        frames = np.frombuffer(data, dtype=np.uint8).reshape(-1,180,320)[:, y:y2, x:x2]
        if len(frames) < 3:
            raise ValueError(f"{video} is too short for {region}")
        delta = np.diff(frames.astype(np.int16), axis=0)
        a, b = delta[:-1], delta[1:]
        reversal = ((a >= 24) & (b <= -24)) | ((a <= -24) & (b >= 24))
        report["regions"][region] = {
            "interval": [start,end], "rect_xyxy": [x, y, x2, y2], "frames": len(frames),
            "mean_abs_change": round(float(np.mean(np.abs(delta))), 3),
            "reversal_24_fraction": round(float(reversal.mean()), 6),
        }
        print(region, report["regions"][region])
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", nargs="+", type=pathlib.Path, help="one or more MP4 captures")
    parser.add_argument("--start", type=float, default=2.0, help="seconds to skip at the beginning, default 2")
    parser.add_argument("--seconds", type=float, default=10.0, help="analysis duration, default 10 seconds")
    parser.add_argument("--out", type=pathlib.Path, default=pathlib.Path("artifacts/comfort/metrics"))
    parser.add_argument("--straight", action="store_true", help="19s straight flight with controls hidden, no manual turns")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    reports = []
    for video in args.video:
        if not video.is_file():
            raise FileNotFoundError(video)
        if args.straight:
            result = straight_pass(video)
            target = args.out / f"{video.stem}-regions.json"
            target.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
            continue
        duration = probe(video)
        window = min(args.seconds, duration - args.start)
        if window <= 0:
            raise ValueError(f"start time is beyond {video}")
        report = score(decode(video, args.start, window), str(video), args.start)
        reports.append(report)
        destination = args.out / f"{video.stem}-motion.json"
        destination.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(destination)
        for region, values in report["regions"].items():
            print(f"{video.name} {region}: change={values['mean_aligned_change']}, return={values['strong_return_fraction']}")
    if len(reports) > 1:
        comparison = {"reports": reports, "caveat": "Different turns, encoder cadence and camera motion affect the values. Use this only alongside side-by-side viewing of the same scripted flight."}
        destination = args.out / "comparison-motion.json"
        destination.write_text(json.dumps(comparison, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(destination)


if __name__ == "__main__":
    try:
        main()
    except (subprocess.CalledProcessError, ValueError, FileNotFoundError) as error:
        print(f"compare_motion: {error}", file=sys.stderr)
        raise SystemExit(2)
