#!/usr/bin/env python3
"""Compute the placeholder sounds in assets/audio (plain Python, no packages).

Usage: python3 tools/make_sounds.py [name ...]      (default: all)

Each sound is a sum of layers: a gliding tone or a burst of filtered noise, with an
attack and an exponential decay. Replace a file with a recording of the same name and
the game uses that one; do not run this script for it afterwards.
"""
from __future__ import annotations

import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"

# start, attack and decay in seconds, frequencies in Hz. "peak" is the loudest sample,
# "soft" the frequency above which the whole sound is rounded off.
SOUNDS = {
    # A card is turned over: a breath of air, then the light snap of stiff paper.
    "card_flip": {"length": 0.17, "peak": 0.55, "soft": 3800, "layers": [
        {"noise": (1500, 3400), "q": 0.8, "start": 0.0, "attack": 0.045, "decay": 0.030, "level": 0.55},
        {"noise": (5200, 3600), "q": 0.6, "start": 0.088, "attack": 0.002, "decay": 0.011, "level": 1.0},
        {"noise": (950, 700), "q": 1.1, "start": 0.090, "attack": 0.002, "decay": 0.018, "level": 0.7},
        {"tone": (240, 170), "start": 0.090, "attack": 0.002, "decay": 0.012, "level": 0.10},
    ]},
    # A figure is picked up: a light, bright tick with a short upward slide.
    "pawn_lift": {"length": 0.11, "peak": 0.5, "soft": 6500, "layers": [
        {"tone": (1250, 1720), "start": 0.0, "attack": 0.002, "decay": 0.018, "glide": 0.045, "level": 0.7},
        {"tone": (2510, 3380), "start": 0.0, "attack": 0.001, "decay": 0.008, "glide": 0.045, "level": 0.28},
        {"noise": (4200, 5200), "q": 0.7, "start": 0.0, "attack": 0.001, "decay": 0.004, "level": 0.5},
        {"noise": (1800, 2600), "q": 0.6, "start": 0.012, "attack": 0.018, "decay": 0.018, "level": 0.22},
    ]},
    # A figure is put down: the full, deep clack of a solid foot on the table, then the
    # quiet tick of the small bounce.
    "pawn_set": {"length": 0.30, "peak": 0.85, "soft": 4200, "drive": 1.5, "layers": [
        {"tone": (215, 150), "start": 0.0, "attack": 0.0015, "decay": 0.030, "glide": 0.05, "level": 0.75},
        {"tone": (418, 384), "start": 0.0, "attack": 0.001, "decay": 0.024, "level": 0.95},
        {"tone": (787, 745), "start": 0.0, "attack": 0.001, "decay": 0.015, "level": 0.75},
        {"tone": (1330, 1270), "start": 0.0, "attack": 0.0007, "decay": 0.007, "level": 0.35},
        {"noise": (2600, 1700), "q": 0.8, "start": 0.0, "attack": 0.0005, "decay": 0.006, "level": 1.2},
        {"tone": (455, 420), "start": 0.136, "attack": 0.001, "decay": 0.014, "level": 0.15},
        {"noise": (2100, 1700), "q": 0.8, "start": 0.136, "attack": 0.0005, "decay": 0.004, "level": 0.16},
    ]},
    # A card flies: nothing but soft air that swells and is gone.
    "card_swish": {"length": 0.30, "peak": 0.5, "soft": 3200, "layers": [
        {"noise": (650, 2300), "q": 0.9, "start": 0.0, "attack": 0.11, "decay": 0.048, "glide": 0.17, "level": 1.0},
        {"noise": (2600, 4200), "q": 0.7, "start": 0.03, "attack": 0.09, "decay": 0.030, "glide": 0.12, "level": 0.45},
    ]},
    # A card lands in the storyline: the flat slap of stiff paper on wood, warm and short.
    "card_set": {"length": 0.19, "peak": 0.85, "soft": 2700, "drive": 1.6, "layers": [
        {"tone": (152, 98), "start": 0.0, "attack": 0.002, "decay": 0.034, "glide": 0.07, "level": 0.55},
        {"tone": (284, 226), "start": 0.0, "attack": 0.0012, "decay": 0.021, "level": 0.6},
        {"noise": (900, 520), "q": 0.7, "start": 0.0, "attack": 0.0008, "decay": 0.018, "level": 3.6},
        {"noise": (2900, 2000), "q": 0.6, "start": 0.0, "attack": 0.0005, "decay": 0.007, "level": 3.0},
    ]},
    # The villain's card is slammed onto the table: a deep, dull boom that falls away, with
    # overtones for small speakers and the slap of heavy cardboard at the very start.
    "plan_slam": {"length": 0.62, "peak": 0.95, "soft": 1500, "drive": 2.2, "layers": [
        {"tone": (126, 47), "start": 0.0, "attack": 0.003, "decay": 0.150, "glide": 0.11, "level": 1.0},
        {"tone": (238, 104), "start": 0.0, "attack": 0.002, "decay": 0.060, "glide": 0.08, "level": 0.5},
        {"noise": (210, 95), "q": 1.0, "start": 0.0, "attack": 0.002, "decay": 0.070, "level": 3.4},
        {"noise": (1100, 480), "q": 0.7, "start": 0.0, "attack": 0.0008, "decay": 0.014, "level": 3.4},
    ]},
    # A symbol is stamped onto a threat card: a short, dry thump with the slap of cardboard.
    "symbol_set": {"length": 0.20, "peak": 0.88, "soft": 3400, "drive": 1.8, "layers": [
        {"tone": (190, 108), "start": 0.0, "attack": 0.0015, "decay": 0.034, "glide": 0.06, "level": 0.72},
        {"tone": (392, 326), "start": 0.0, "attack": 0.001, "decay": 0.022, "level": 0.85},
        {"tone": (690, 610), "start": 0.0, "attack": 0.0008, "decay": 0.010, "level": 0.5},
        {"noise": (1700, 900), "q": 0.8, "start": 0.0, "attack": 0.0006, "decay": 0.012, "level": 2.1},
        {"noise": (3900, 2700), "q": 0.7, "start": 0.0, "attack": 0.0004, "decay": 0.005, "level": 1.3},
    ]},
    # Glass bursts: the crack of the blow, a spray of splinters, then single pieces that ring.
    "glass_break": {"length": 1.15, "peak": 0.8, "soft": 9500, "drive": 1.4, "layers": [
        {"noise": (2400, 1500), "q": 0.7, "start": 0.0, "attack": 0.0005, "decay": 0.030, "level": 2.6},
        {"noise": (6200, 5200), "q": 0.6, "start": 0.002, "attack": 0.001, "decay": 0.110, "level": 1.9},
        {"tone": (170, 90), "start": 0.0, "attack": 0.001, "decay": 0.050, "glide": 0.06, "level": 0.6},
        *[{"tone": (f, f * 0.997), "start": s, "attack": 0.0006, "decay": d, "level": v} for f, s, d, v in (
            (3120, 0.000, 0.070, 0.42), (4370, 0.004, 0.055, 0.36), (5630, 0.011, 0.050, 0.30), (2510, 0.026, 0.060, 0.26),
            (6890, 0.041, 0.040, 0.24), (3910, 0.083, 0.055, 0.24), (5170, 0.121, 0.045, 0.22), (7240, 0.168, 0.035, 0.18),
            (4680, 0.214, 0.050, 0.17), (3380, 0.291, 0.050, 0.13), (6120, 0.347, 0.040, 0.12), (5480, 0.452, 0.045, 0.09),
            (7010, 0.561, 0.035, 0.06), (4210, 0.690, 0.045, 0.05))],
        *[{"noise": (7000, 6400), "q": 1.2, "start": s, "attack": 0.0005, "decay": 0.012, "level": v} for s, v in (
            (0.083, 0.9), (0.121, 0.8), (0.168, 0.7), (0.214, 0.6), (0.291, 0.45), (0.347, 0.4), (0.452, 0.3), (0.561, 0.2))],
    ]},
    # The pointer reaches an action button: barely more than a touch.
    "dock_tick": {"length": 0.05, "peak": 0.4, "soft": 5200, "layers": [
        {"tone": (1480, 1320), "start": 0.0, "attack": 0.001, "decay": 0.007, "level": 0.6},
        {"noise": (3600, 3000), "q": 0.9, "start": 0.0, "attack": 0.0006, "decay": 0.004, "level": 0.5},
    ]},
    # An action button is pushed in: a firm key with a full bottom that snaps into place.
    "dock_press": {"length": 0.16, "peak": 0.8, "soft": 4600, "drive": 1.5, "layers": [
        {"tone": (240, 150), "start": 0.0, "attack": 0.0012, "decay": 0.026, "glide": 0.05, "level": 0.8},
        {"tone": (620, 540), "start": 0.0, "attack": 0.0008, "decay": 0.012, "level": 0.6},
        {"noise": (2600, 1800), "q": 0.8, "start": 0.0, "attack": 0.0005, "decay": 0.006, "level": 1.3},
        {"tone": (1180, 1120), "start": 0.045, "attack": 0.0008, "decay": 0.008, "level": 0.28},
    ]},
    # The list of targets unfolds: a quick breath upwards that ends in a small click.
    "dock_open": {"length": 0.20, "peak": 0.5, "soft": 4800, "layers": [
        {"noise": (900, 3200), "q": 0.9, "start": 0.0, "attack": 0.06, "decay": 0.025, "glide": 0.1, "level": 1.0},
        {"tone": (420, 880), "start": 0.0, "attack": 0.05, "decay": 0.030, "glide": 0.1, "level": 0.22},
        {"noise": (3200, 2600), "q": 0.8, "start": 0.105, "attack": 0.0006, "decay": 0.006, "level": 0.8},
    ]},
}


def layer(spec: dict, samples: int, rng: random.Random) -> list[float]:
    out = [0.0] * samples
    begin = int(spec["start"] * RATE)
    low, high = spec.get("tone", spec.get("noise"))
    tail = max(1, samples - begin)
    glide = spec.get("glide", spec["attack"] + spec["decay"] * 3.0)
    phase = 0.0
    held = band = 0.0
    damp = 1.0 / max(0.3, spec.get("q", 1.0))
    for i in range(tail):
        t = i / RATE
        part = min(1.0, t / glide)
        freq = low * (high / low) ** part
        envelope = min(1.0, t / spec["attack"]) * math.exp(-max(0.0, t - spec["attack"]) / spec["decay"])
        if "tone" in spec:
            phase += freq / RATE
            value = math.sin(math.tau * phase)
        else:
            # State variable filter: the band around `freq` of white noise.
            k = 2.0 * math.sin(math.pi * min(freq, RATE / 6.5) / RATE)
            held += k * band
            band += k * (rng.uniform(-1.0, 1.0) - held - damp * band)
            value = band
        out[begin + i] = value * envelope * spec["level"]
    return out


def render(name: str) -> None:
    spec = SOUNDS[name]
    rng = random.Random(name)
    samples = int(spec["length"] * RATE)
    mix = [0.0] * samples
    for part in spec["layers"]:
        for i, value in enumerate(layer(part, samples, rng)):
            mix[i] += value
    if "soft" in spec:
        share = 1.0 - math.exp(-math.tau * spec["soft"] / RATE)
        for _pass in range(2):
            held = 0.0
            for i in range(samples):
                held += share * (mix[i] - held)
                mix[i] = held
    # Soft limit, then fade the very end so that nothing clicks.
    drive = spec.get("drive", 1.0)
    mix = [math.tanh(value * drive) for value in mix]
    fade = min(samples, int(0.012 * RATE))
    for i in range(fade):
        mix[samples - 1 - i] *= i / fade
    scale = spec["peak"] / max(1e-9, max(abs(value) for value in mix))
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", int(value * scale * 32767)) for value in mix))
    print(f"{path.name}: {spec['length']:.2f} s, peak {spec['peak']:.2f}")


if __name__ == "__main__":
    for key in sys.argv[1:] or SOUNDS:
        if key not in SOUNDS:
            sys.exit(f"unknown sound: {key} (known: {', '.join(SOUNDS)})")
        render(key)
