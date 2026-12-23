"""Create the original 16-bit score for Sky Assault.

The tracks are deliberately dry, mono and bar-aligned.  Godot can therefore
loop them at their exact final sample without a reverb tail or click.  No
external samples or packages are used beyond NumPy.
"""
from __future__ import annotations

from pathlib import Path
import math
import wave

import numpy as np


RATE = 16_000
OUT = Path(__file__).resolve().parents[1] / "game" / "audio"


def midi(note: int) -> float:
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def envelope(length: int, attack: float = .006, release: float = .08) -> np.ndarray:
    a = min(length, max(1, round(attack * RATE)))
    r = min(length, max(1, round(release * RATE)))
    result = np.ones(length, dtype=np.float64)
    result[:a] = np.linspace(0., 1., a, endpoint=False)
    result[-r:] *= np.linspace(1., 0., r, endpoint=True)
    return result


def osc(freq: float, length: int, kind: str, phase: float = 0.) -> np.ndarray:
    phase_line = (np.arange(length) * freq / RATE + phase) % 1.
    if kind == "square":
        # A restrained pulse avoids a piercing high end on phone speakers.
        return np.where(phase_line < .43, 1., -.78)
    if kind == "triangle":
        return 1. - 4. * np.abs(phase_line - .5)
    if kind == "saw":
        return 2. * phase_line - 1.
    return np.sin(phase_line * math.tau)


def note(track: np.ndarray, start: int, beats: float, bpm: float, pitch: int,
         kind: str, level: float, release: float = .06, detune: float = 0.) -> None:
    length = max(1, round(beats * 60. * RATE / bpm))
    if start >= len(track):
        return
    length = min(length, len(track) - start)
    wave_data = osc(midi(pitch) * (1. + detune), length, kind)
    # A quiet octave sine carries the melody once the square has decayed.
    if kind == "square":
        wave_data = wave_data * .73 + osc(midi(pitch) * .5, length, "sine") * .19
    track[start:start + length] += wave_data * envelope(length, .005, release) * level


def kick(track: np.ndarray, start: int, bpm: float, level: float = .35) -> None:
    length = min(len(track) - start, round(.22 * RATE))
    if length <= 0:
        return
    t = np.arange(length) / RATE
    frequency = 116. * np.exp(-t * 21.) + 43.
    phase = np.cumsum(frequency) / RATE * math.tau
    track[start:start + length] += np.sin(phase) * np.exp(-t * 16.) * level


def snare(track: np.ndarray, start: int, level: float = .20) -> None:
    length = min(len(track) - start, round(.15 * RATE))
    if length <= 0:
        return
    rng = np.random.default_rng(90210 + start)
    t = np.arange(length) / RATE
    noise = rng.normal(0., 1., length)
    noise -= np.convolve(noise, np.ones(19) / 19, mode="same")
    track[start:start + length] += noise * np.exp(-t * 24.) * level


def hat(track: np.ndarray, start: int, open_hat: bool = False) -> None:
    length = min(len(track) - start, round((.13 if not open_hat else .28) * RATE))
    if length <= 0:
        return
    rng = np.random.default_rng(381 + start)
    raw = rng.normal(0., 1., length)
    raw -= np.convolve(raw, np.ones(7) / 7, mode="same")
    t = np.arange(length) / RATE
    track[start:start + length] += raw * np.exp(-t * (19. if open_hat else 46.)) * .052


def beat_index(bar: int, beat: float, bpm: float) -> int:
    return round((bar * 4. + beat) * 60. * RATE / bpm)


def write(name: str, data: np.ndarray) -> None:
    # Gentle saturation gives the little chips body while retaining headroom for
    # gameplay effects.  A 16 kHz mono PCM score keeps the whole soundtrack
    # under the requested footprint.
    pcm = (np.tanh(data * 1.17) * 20_500).astype("<i2")
    with wave.open(str(OUT / name), "wb") as stream:
        stream.setparams((1, 2, RATE, len(pcm), "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())
    print(f"{name}: {len(pcm) / RATE:.2f}s, {(OUT / name).stat().st_size} bytes")


def title() -> None:
    bpm = 100.
    bars = 10
    data = np.zeros(round(bars * 4 * 60. * RATE / bpm), dtype=np.float64)
    # A gentle rising hook.  The last bar intentionally resolves to the first
    # chord, so the loop feels like another glide across the sunset bay.
    chords = [(57, 60, 64), (53, 57, 60), (50, 53, 57), (55, 59, 62),
              (57, 60, 64), (60, 64, 67), (53, 57, 60), (55, 59, 62),
              (50, 53, 57), (57, 60, 64)]
    hook = [[76, 79, 81, 79, 76, 72, 74, 76],
            [74, 76, 79, 76, 72, 69, 72, 74],
            [69, 72, 74, 72, 69, 65, 67, 69],
            [71, 74, 76, 74, 71, 67, 69, 71],
            [76, 79, 81, 84, 81, 79, 76, 74]]
    for bar, chord in enumerate(chords):
        for tone in chord:
            note(data, beat_index(bar, 0., bpm), 3.7, bpm, tone, "triangle", .060, .25)
        root = chord[0] - 12
        for beat in (0., 2.):
            note(data, beat_index(bar, beat, bpm), .72, bpm, root, "sine", .105, .12)
        phrase = hook[(bar // 2) % len(hook)]
        for step, pitch in enumerate(phrase):
            note(data, beat_index(bar, step * .5, bpm), .38, bpm, pitch, "square", .075, .055)
        for beat in (1., 3.):
            hat(data, beat_index(bar, beat, bpm))
    write("score_title.wav", data)


def battle() -> None:
    bpm = 144.
    bars = 16
    data = np.zeros(round(bars * 4 * 60. * RATE / bpm), dtype=np.float64)
    roots = [45, 45, 48, 43, 45, 50, 48, 43, 45, 45, 48, 43, 50, 48, 43, 45]
    riff = [69, 72, 76, 79, 76, 72, 81, 79, 76, 72, 69, 72, 76, 79, 84, 81]
    for bar, root in enumerate(roots):
        for beat in range(4):
            kick(data, beat_index(bar, float(beat), bpm), bpm)
            note(data, beat_index(bar, float(beat), bpm), .48, bpm, root - (12 if beat in (0, 2) else 0), "square", .105, .045)
        for beat in (1., 3.):
            snare(data, beat_index(bar, beat, bpm))
        for step in range(8):
            hat(data, beat_index(bar, step * .5, bpm), step == 7 and bar % 4 == 3)
            pitch = riff[(bar * 2 + step) % len(riff)]
            if step in (0, 2, 4, 6):
                note(data, beat_index(bar, step * .5, bpm), .31, bpm, pitch, "square", .068, .035)
        if bar % 4 in (2, 3):
            note(data, beat_index(bar, 2.5, bpm), 1.12, bpm, root + 12, "triangle", .055, .20)
    write("score_battle.wav", data)


def stinger(name: str, pitches: list[int], falling: bool = False) -> None:
    bpm = 132.
    data = np.zeros(round(1.65 * RATE), dtype=np.float64)
    for i, pitch in enumerate(pitches):
        start = round(i * .18 * RATE)
        note(data, start, .72 if i == len(pitches) - 1 else .34, bpm, pitch, "square", .14, .18)
        note(data, start, .68, bpm, pitch - 12, "triangle", .08, .22)
    if falling:
        for i in range(4):
            note(data, round((.08 + i * .13) * RATE), .20, bpm, 60 - i * 4, "saw", .045, .09)
    write(name, data)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    title()
    battle()
    stinger("score_win.wav", [72, 76, 79, 84])
    stinger("score_loss.wav", [67, 64, 60], True)
