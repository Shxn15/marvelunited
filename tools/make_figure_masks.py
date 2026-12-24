#!/usr/bin/env python3
"""Cut the figures out of their portraits for the holo stands (scripts/view/figures).

Usage: python3 tools/make_figure_masks.py <folder with one PNG per portrait> [id ...]

Needs the packages rembg, onnxruntime, numpy, scipy and pillow. The portraits are the pictures
TableStyle.portrait() gives, saved as <id>.png ("horsemen/war" as horsemen__war.png).

A mask holds no picture, only the distance to the outline of the figure: 128 is the outline,
brighter is inside, and SPREAD (a part of the width) is the way to 0 or 255. So a small file
gives a sharp edge at every size, and the paper rim around the figure comes from it too.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image
from rembg import new_session, remove
from scipy import ndimage

OUT = Path(__file__).resolve().parent.parent / "assets" / "figures" / "masks"
WIDTH = 320
SPREAD = 0.06
# Loose pieces smaller than this part of the picture are leftovers of the background.
CRUMB = 0.004
# Portraits whose backdrop has a colour of its own: what is left of it goes by colour.
CLEAN = {
    "ant_man", "black_panther", "blade", "captain_america", "cyclops", "daredevil", "ghost_spider", "groot", "hawkeye",
    "hulk", "iceman_first_class", "spider_ham", "taskmaster"}
CLOSE = 17.0
# Tight pictures cut from dashboards: they stay whole and fill the frame (HoloStand).
WHOLE = {"stryfe", "sinister_six", "scarlet_witch_quicksilver__quicksilver", "scarlet_witch_quicksilver__scarlet_witch"}


def without_backdrop(picture: Image.Image, solid: np.ndarray) -> np.ndarray:
    lab = np.asarray(picture.convert("LAB"), dtype=np.float32)
    lab = ndimage.gaussian_filter(lab, (2.0, 2.0, 0))
    sample = lab[~ndimage.binary_dilation(solid, iterations=12)]
    if len(sample) < 0.01 * solid.size:
        return solid
    low = np.percentile(sample[:, 0], (8, 30, 50, 70, 92))
    tones = np.array([sample[np.abs(sample[:, 0] - v) < 6].mean(axis=0) for v in low])
    away = np.min(np.linalg.norm(lab[:, :, None, :] - tones[None, None], axis=3), axis=2)
    rest = ndimage.binary_closing(solid & (away < CLOSE), iterations=6)
    rest = ndimage.binary_opening(rest, iterations=7)
    # Only from outside: a red belt buckle before a red backdrop stays.
    left = np.pad(solid & ~rest, ((0, 1), (0, 0)), constant_values=True)
    return ndimage.binary_fill_holes(left)[:-1] & solid


def cut(name: str, picture: Image.Image, session) -> Image.Image:
    alpha = np.asarray(remove(picture, session=session, only_mask=True), dtype=np.float32) / 255.0
    solid = alpha > 0.5
    if name in CLEAN:
        solid = without_backdrop(picture, solid)
    for fill in (True, False):
        shape = solid if fill else ~solid
        parts, count = ndimage.label(shape)
        sizes = ndimage.sum_labels(shape, parts, range(1, count + 1))
        for i, size in enumerate(sizes, 1):
            if size < CRUMB * solid.size:
                solid[parts == i] = not fill
    # The figure goes on where the picture ends: the border is no outline.
    pad = int(picture.width * SPREAD) + 2
    wide = np.pad(solid, pad, mode="edge")
    away = ndimage.distance_transform_edt(wide) - ndimage.distance_transform_edt(~wide)
    away = ndimage.gaussian_filter(away, 1.2)[pad:-pad, pad:-pad]
    field = np.clip(away / (SPREAD * picture.width) * 127.0 + 128.0, 0, 255).astype(np.uint8)
    height = round(WIDTH * picture.height / picture.width)
    return Image.fromarray(field).resize((WIDTH, height), Image.Resampling.BOX)


def main() -> None:
    source = Path(sys.argv[1])
    wanted = set(sys.argv[2:])
    session = new_session("isnet-anime")
    OUT.mkdir(parents=True, exist_ok=True)
    for path in sorted(source.glob("*.png")):
        if path.stem not in WHOLE and (not wanted or path.stem in wanted):
            cut(path.stem, Image.open(path).convert("RGB"), session).save(OUT / path.name, optimize=True)
            print(path.stem, flush=True)


if __name__ == "__main__":
    main()
