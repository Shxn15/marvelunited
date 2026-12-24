#!/usr/bin/env python3
"""Ink the portraits of the villains for the impact pictures at the end of a match
(scripts/view/end/end_impact.gd).

Usage: python3 tools/make_villain_ink.py <folder with one PNG per portrait> [id ...]

Needs the packages numpy and opencv-python-headless. The portraits are the same folder as for
tools/make_figure_masks.py, which has to run first: the outline of the figure comes from there.

A picture holds three tones instead of colours: red is solid ink (lines and black areas),
green is paper (the light), blue is shadow (printed as dots). The edges are soft ramps; the
shader makes them sharp at every size. data/villain_ink.json keeps for each villain where the
head is in the picture and how much of its height the figure takes: [x, y, height].
"""
from __future__ import annotations

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "figures" / "ink"
MASKS = ROOT / "assets" / "figures" / "masks"
HEADS = ROOT / "data" / "villain_ink.json"
# Width the picture is inked at, and the width it is kept at.
WORK = 1100
WIDTH = 640
# Steps per tone: fewer make smaller files, these still give a smooth edge.
STEPS = 12
# Hoods, horns and helmets: here the face lies lower than the head begins (height in the picture).
FACE = {"stryfe": 0.32, "taskmaster": 0.31, "proxima_midnight": 0.31, "vulture": 0.30, "killmonger": 0.29}


def blur(field: np.ndarray, sigma: float) -> np.ndarray:
    return cv2.GaussianBlur(field, (0, 0), sigma)


def without_crumbs(shape: np.ndarray, least: int) -> np.ndarray:
    _, parts, facts, _ = cv2.connectedComponentsWithStats(shape.astype(np.uint8), connectivity=8)
    keep = facts[:, 4] >= least
    keep[0] = False
    return keep[parts]


def brushed(shape: np.ndarray, sigma: float) -> np.ndarray:
    return np.clip((blur(shape.astype(np.float32), sigma) - 0.5) * 3.2 + 0.5, 0, 1)


def ink(name: str, picture: np.ndarray, mask: np.ndarray | None) -> np.ndarray:
    size = (WORK, round(WORK * picture.shape[0] / picture.shape[1]))
    picture = cv2.resize(picture, size, interpolation=cv2.INTER_CUBIC)
    for _ in range(3):
        picture = cv2.bilateralFilter(picture, 11, 42, 9)
    picture = cv2.edgePreservingFilter(picture, flags=1, sigma_s=20, sigma_r=0.22).astype(np.float32) / 255
    inside = np.ones(picture.shape[:2], bool) if mask is None else cv2.resize(mask, size, interpolation=cv2.INTER_CUBIC) > 140
    light = picture[..., 2] * 0.36 + picture[..., 1] * 0.50 + picture[..., 0] * 0.14
    # Dark and bright pictures get the same range, then the same shares of ink and paper.
    low, high = np.percentile(light[inside], (3, 97))
    light = np.clip((light - low) / max(high - low, 0.01), 0, 1)
    tones = np.sort(light[inside])
    dark = np.clip(tones[int(0.26 * (len(tones) - 1))], 0.13, 0.36)
    bright = np.clip(tones[int(0.72 * (len(tones) - 1))], 0.42, 0.74)
    line = (((blur(light, 24) - light) > 0.115) | ((blur(light, 8) - light) > 0.055)) & (light < bright)
    solid = brushed(without_crumbs(line | (blur(light, 2.0) < dark), 230), 2.0)
    paper = brushed(without_crumbs(blur(light, 3.0) > bright, 450), 2.8)
    shade = brushed(without_crumbs(blur(light, 5.0) < dark + (bright - dark) * 0.34, 1300), 4.0)
    tones = cv2.resize(cv2.merge([shade, paper, solid]), (WIDTH, round(WIDTH * size[1] / size[0])), interpolation=cv2.INTER_AREA)
    if mask is not None:
        # Nothing is ever seen outside of the figure: empty areas keep the file small.
        around = cv2.resize(mask, (tones.shape[1], tones.shape[0]), interpolation=cv2.INTER_CUBIC) > 96
        tones[~around] = 0
    return (np.round(np.clip(tones, 0, 1) * STEPS) / STEPS * 255).astype(np.uint8)


def head(mask: np.ndarray | None) -> list[float]:
    """The head is what the outline holds in its topmost part."""
    if mask is None:
        return [0.5, 0.2, 1.0]
    solid = mask > 127
    rows = np.where(solid.sum(1) > solid.shape[1] * 0.04)[0]
    top, height = rows[0], rows[-1] - rows[0]
    across = np.where(solid[top:top + int(height * 0.36)])[1]
    return [round(float(v), 4) for v in (np.median(across) / solid.shape[1], (top + 0.20 * height) / solid.shape[0], height / solid.shape[0])]


def work(path: Path) -> tuple[str, list[float]]:
    cv2.setNumThreads(1)
    outline = MASKS / path.name
    mask = cv2.imread(str(outline), cv2.IMREAD_GRAYSCALE) if outline.exists() else None
    cv2.imwrite(str(OUT / path.name), ink(path.stem, cv2.imread(str(path)), mask), [cv2.IMWRITE_PNG_COMPRESSION, 9])
    place = head(mask)
    return path.stem, [place[0], FACE.get(path.stem, place[1]), place[2]]


def main() -> None:
    source = Path(sys.argv[1])
    # The end screen shows the portrait of the villain, never the one of a hero.
    wanted = set(sys.argv[2:]) or {path.stem for path in (ROOT / "data" / "villains").glob("*.json")}
    OUT.mkdir(parents=True, exist_ok=True)
    heads = json.loads(HEADS.read_text()) if HEADS.exists() else {}
    with ProcessPoolExecutor() as pool:
        heads.update(pool.map(work, [path for path in sorted(source.glob("*.png")) if path.stem in wanted]))
    lines = ",\n".join("\t%s: %s" % (json.dumps(name), json.dumps(heads[name])) for name in sorted(heads))
    HEADS.write_text("{\n%s\n}\n" % lines)


if __name__ == "__main__":
    main()
