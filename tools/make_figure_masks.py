#!/usr/bin/env python3
"""Cut the figures out of their portraits for the holo stands (scripts/view/figures).

Usage: python3 tools/make_figure_masks.py <folder with one PNG per portrait> [id ...]

Needs the packages rembg (which brings opencv), onnxruntime, numpy, scipy, scikit-image and pillow. The portraits are the pictures
TableStyle.portrait() gives, saved as <id>.png ("horsemen/war" as horsemen__war.png).

A mask holds no picture, only the distance to the outline of the figure: 128 is the outline,
brighter is inside, and SPREAD (a part of the width) is the way to 0 or 255. So a small file
gives a sharp edge at every size, and the paper rim around the figure comes from it too.
data/figure_edges.json keeps the outlines, data/figure_heads.json where the head is: its left
and right side and its top, as parts of the picture.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from rembg import new_session, remove
from scipy import ndimage
from skimage import measure

OUT = Path(__file__).resolve().parent.parent / "assets" / "figures" / "masks"
WIDTH = 320
SPREAD = 0.06
# Width of the dark rim (stand_figure.gdshader), and how find_contours goes round a figure.
RIM = 0.016
SIGN = 1
EDGES = OUT.parent.parent.parent / "data" / "figure_edges.json"
HEADS = EDGES.with_name("figure_heads.json")
# Hair, capes and weapons beside the head: left and right side of the head itself.
HEAD_SIDES = {
    "mister_sinister": (0.22, 0.85), "mister_sinister_hero": (0.22, 0.85), "punisher": (0.22, 0.88),
    "spider_woman": (0.12, 0.84), "spider_man_2099": (0.0, 0.66), "storm": (0.06, 0.82),
    "boom_boom": (0.20, 0.95), "spider_man_noir": (0.07, 0.87), "spider_punk": (0.19, 0.73), "scarlet_spider": (0.28, 0.87),
    "anti_venom": (0.36, 0.95), "anti_venom_hero": (0.36, 0.95),
    "black_panther_shuri": (0.07, 0.72), "captain_carter": (0.24, 0.92), "cosmic_ghost_rider": (0.18, 0.78), "cosmic_ghost_rider_hero": (0.18, 0.78),
    "emperor_doom": (0.2, 0.91), "immortus": (0.27, 0.76), "maestro": (0.2, 0.74), "mighty_thor": (0.13, 0.88)}
# Something held higher than the head: where the head itself begins.
HEAD_TOP = {"boom_boom": 0.125}
# Loose pieces smaller than this part of the picture are leftovers of the background.
CRUMB = 0.004
# Portraits whose backdrop has a colour of its own: what is left of it goes by colour.
CLEAN = {
    "ant_man", "blade", "captain_america", "cyclops", "daredevil", "groot", "hawkeye",
    "hulk", "iceman_first_class", "spider_ham", "taskmaster"}
CLOSE = 17.0
# A backdrop in one strong colour the figure has nowhere, as a point in it (parts of the picture):
# there the colour alone tells what is figure.
PLAIN = {"black_panther": (0.06, 0.06), "ghost_spider": (0.05, 0.12)}
PLAIN_CLOSE = 20.0
# The backdrops are printed with dots, always in one of these grids (waves per 128 pixels of a
# picture DOT_WIDTH wide). What is left of a backdrop beside an arm or between the legs shows them.
DOT_WIDTH = 700
DOT_GRIDS = (((11, 4), (-4, 11)), ((7, 2), (-2, 7)), ((13, 4), (-4, 13)))
# Their own dress looks like dots.
NO_DOTS = {"mystique", "mystique_hero"}
# Drawn by hand, in thousandths of the picture: a black costume before a dark backdrop, and
# corners of the backdrop that go for a part of the figure.
BODY = {"cloak": [[(257, 658), (292, 710), (285, 784), (264, 852), (254, 896), (271, 930), (342, 1000), (742, 1000), (799, 930), (806, 881), (792, 784), (777, 754), (767, 686), (799, 646), (571, 627)]],
    "spider_man_noir": [[(0, 168), (30, 195), (52, 215), (62, 190), (80, 135), (110, 118), (270, 100), (345, 75), (430, 42), (510, 30), (575, 50),
        (690, 118), (745, 130), (768, 152), (760, 245), (800, 275), (865, 350), (868, 400), (835, 462), (640, 492), (595, 505), (700, 560), (692, 578),
        (720, 545), (780, 512), (840, 478), (1000, 398), (1000, 815), (895, 860), (850, 860), (750, 905), (1000, 1000), (0, 1000)]],
    "spot": [[(0, 207), (60, 245), (150, 282), (240, 290), (235, 250), (250, 210), (285, 200), (300, 140), (345, 95), (420, 40), (490, 22), (560, 20),
        (660, 30), (800, 65), (880, 115), (945, 190), (958, 240), (945, 310), (890, 400), (850, 450), (848, 480), (770, 530), (750, 545), (790, 590),
        (870, 600), (905, 600), (930, 588), (1000, 580), (1000, 750), (905, 757), (880, 748), (760, 745), (645, 715), (600, 740), (545, 785), (500, 840),
        (560, 905), (590, 950), (615, 1000), (0, 1000)]]}
SUPERIOR = [[(595, 685), (825, 570), (800, 640), (805, 705), (700, 778), (690, 820), (640, 830), (535, 880), (470, 915), (375, 985), (395, 920), (440, 815), (530, 740)],
        [(795, 235), (850, 205), (900, 215), (930, 235), (960, 270), (985, 340), (930, 325), (880, 335), (800, 390), (740, 430), (755, 330)],
        [(1000, 535), (850, 590), (880, 620), (900, 655), (960, 690), (1000, 700)]]
GAPS = {
    "ironheart": [[(725, 505), (820, 500), (900, 520), (960, 545), (960, 665), (800, 668), (790, 600), (745, 590), (735, 550)]],
    "mighty_thor": [[(330, 0), (850, 0), (838, 40), (800, 110), (775, 185), (715, 170), (640, 135), (560, 108), (515, 72), (485, 85), (465, 100),
        (390, 130), (385, 90), (370, 60), (340, 30)], [(0, 820), (60, 820), (150, 850), (155, 880), (150, 930), (100, 975), (0, 1000)],
        [(875, 965), (1000, 915), (1000, 1000), (870, 1000)]],
    "emperor_doom": [[(190, 0), (310, 0), (300, 40), (230, 90), (218, 125), (200, 100), (205, 50)]],
    "immortus": [[(0, 0), (110, 0), (40, 40), (0, 60)], [(0, 100), (60, 140), (130, 190), (215, 255), (140, 245), (60, 232), (0, 220)],
        [(0, 235), (90, 262), (190, 300), (90, 290), (82, 340), (90, 400), (100, 430), (60, 470), (0, 455)],
        [(0, 990), (30, 940), (110, 890), (150, 885), (190, 900), (195, 1000), (0, 1000)],
        [(830, 0), (1000, 0), (1000, 130), (960, 105), (900, 60), (830, 45)], [(1000, 200), (1000, 275), (820, 300), (900, 235)]],
    "maestro": [[(860, 165), (920, 140), (1000, 165), (1000, 310), (950, 290), (900, 335), (830, 335), (790, 290), (870, 265), (845, 215), (820, 200)],
        [(720, 860), (800, 900), (1000, 900), (1000, 1000), (860, 1000), (770, 880)]],
    "dagger": [[(163, 596), (214, 586), (246, 616), (276, 680), (276, 698), (154, 696), (177, 680), (184, 641)],
        [(0, 567), (39, 580), (57, 641), (114, 693), (179, 693), (279, 695), (200, 738), (177, 799), (197, 848), (190, 907), (211, 937), (214, 1000), (0, 1000)],
        [(286, 971), (369, 922), (407, 873), (374, 1000), (286, 1000)]],
    "captain_britain": [[(81, 840), (107, 692), (150, 692), (179, 751), (221, 791), (214, 840), (121, 879), (69, 1000), (0, 1000), (0, 929), (36, 921), (71, 882)]],
    "spider_man_noir": [[(530, 605), (560, 590), (620, 583), (690, 592), (745, 600), (755, 640), (705, 665), (745, 730), (700, 750), (690, 780),
        (650, 782), (665, 755), (580, 753), (525, 705), (550, 688), (550, 665), (580, 652), (545, 645)]],
    "spot": [[(125, 345), (262, 350), (258, 378), (205, 390), (175, 370), (140, 358)]],
    "symbiote_spider_man": [[(49, 578), (128, 580), (146, 650), (201, 682), (208, 710), (174, 730), (149, 785), (125, 830), (59, 870), (0, 965), (0, 680), (45, 655), (45, 640), (31, 620)],
        [(278, 932), (424, 932), (437, 1000), (174, 1000)]],
    "morlun": [[(240, 287), (243, 310), (167, 355), (0, 402), (0, 360), (97, 345), (167, 320)], [(0, 285), (125, 277), (153, 287), (97, 310), (0, 317)]],
    "superior_spider_man": SUPERIOR, "superior_spider_man_hero": SUPERIOR,
    "scarlet_spider": [[(870, 300), (985, 335), (1000, 500), (1000, 630), (985, 530), (835, 405), (845, 350)],
        [(800, 768), (850, 720), (815, 700), (900, 650), (1000, 635), (1000, 910), (925, 845), (850, 790)], [(488, 985), (560, 985), (560, 1000), (488, 1000)]],
    "spider_punk": [[(0, 680), (12, 690), (12, 765), (0, 765)], [(0, 870), (15, 990), (290, 990), (290, 1000), (0, 1000)], [(70, 0), (170, 20), (240, 30), (230, 0)],
        [(425, 675), (450, 675), (445, 700), (425, 690)], [(960, 360), (1000, 345), (1000, 405), (970, 395)],
        [(920, 765), (1000, 760), (1000, 860), (960, 840)], [(690, 870), (700, 865), (790, 905), (720, 895)]]}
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


def on_plain(picture: Image.Image, spot: tuple[float, float]) -> np.ndarray:
    lab = ndimage.gaussian_filter(np.asarray(picture.convert("LAB"), dtype=np.float32), (1.5, 1.5, 0))[:, :, 1:]
    x, y = int(spot[0] * picture.width), int(spot[1] * picture.height)
    colour = np.median(lab[max(0, y - 9):y + 10, max(0, x - 9):x + 10].reshape(-1, 2), axis=0)
    backdrop = np.linalg.norm(lab - colour, axis=2) < PLAIN_CLOSE
    solid = ndimage.binary_opening(~backdrop, iterations=3)
    return ndimage.binary_closing(np.pad(solid, 8, mode="edge"), iterations=5)[8:-8, 8:-8]


def dotted(picture: Image.Image, solid: np.ndarray) -> np.ndarray:
    """What is left of the dotted backdrop within the figure."""
    size = (DOT_WIDTH, round(DOT_WIDTH * picture.height / picture.width))
    colours = cv2.resize(np.asarray(picture, dtype=np.uint8), size, interpolation=cv2.INTER_CUBIC)
    inside = cv2.resize(solid.astype(np.uint8), size, interpolation=cv2.INTER_NEAREST) > 0
    lab = cv2.cvtColor(colours.astype(np.float32) / 255, cv2.COLOR_RGB2LAB)
    fine = np.clip(lab[..., 0] - cv2.GaussianBlur(lab[..., 0], (0, 0), 6), -12, 12)
    y, x = np.mgrid[0:size[1], 0:size[0]].astype(np.float32)
    grid = np.zeros_like(fine)
    for pair in DOT_GRIDS:
        waves = []
        for fx, fy in pair:
            turn = 2 * np.pi * (fx * x + fy * y) / 128
            waves.append(np.hypot(cv2.GaussianBlur(fine * np.cos(turn), (0, 0), 9), cv2.GaussianBlur(fine * np.sin(turn), (0, 0), 9)))
        grid = np.maximum(grid, np.minimum(*waves))
    share = grid / (np.sqrt(cv2.GaussianBlur(fine * fine, (0, 0), 9)) + 1.0)
    sure = ndimage.binary_opening((share > 0.24) & (grid > 0.55), iterations=4) & inside
    soft = cv2.GaussianBlur(lab, (0, 0), 4.5)
    found = np.zeros_like(inside)
    parts, count = ndimage.label(sure)
    for number in range(1, count + 1):
        piece = parts == number
        if piece.sum() < 450:
            continue
        # From the sure middle outwards, as long as colour and a trace of the dots go on;
        # the last step only follows the colour, up to the line around the figure.
        for last in [False] * 6 + [True]:
            sample = soft[piece]
            sample = sample[np.random.default_rng(1).choice(len(sample), min(len(sample), 1500), replace=False)]
            cv2.setRNGSeed(1)
            _, _, tones = cv2.kmeans(sample, min(6, len(sample)), None, (3, 25, 0.5), 2, cv2.KMEANS_PP_CENTERS)
            ring = ndimage.binary_dilation(piece, iterations=14) & inside & ~piece
            away = np.min(np.linalg.norm(soft[ring][:, None] - tones[None], axis=2), axis=1)
            more = np.zeros_like(inside)
            more[ring] = away < 9 if last else (away < 11) & (share[ring] > 0.10)
            piece |= ndimage.binary_opening(ndimage.binary_closing(piece | more, iterations=3), iterations=3) & inside
        found |= ndimage.binary_closing(piece, iterations=9) & inside
    return cv2.resize(found.astype(np.uint8), (solid.shape[1], solid.shape[0]), interpolation=cv2.INTER_NEAREST) > 0


def head(name: str, mask: np.ndarray) -> list[float]:
    """The columns the figure fills for the most part in its upper 44 %, and its top."""
    solid = mask > 127
    rows = np.where(solid.sum(1) > solid.shape[1] * 0.05)[0]
    top, height = rows[0], rows[-1] - rows[0]
    full = np.pad(solid[top:top + int(height * 0.44)].mean(0) > 0.52, 1)
    steps = np.flatnonzero(np.diff(full.astype(int)))
    left, right = max(zip(steps[::2], steps[1::2]), key=lambda run: run[1] - run[0])
    sides = HEAD_SIDES.get(name, (left / solid.shape[1], right / solid.shape[1]))
    return [round(float(v), 3) for v in (*sides, HEAD_TOP.get(name, top / solid.shape[0]))]


def cut(name: str, picture: Image.Image, session) -> Image.Image:
    if name in PLAIN:
        solid = on_plain(picture, PLAIN[name])
    else:
        solid = np.asarray(remove(picture, session=session, only_mask=True), dtype=np.float32) / 255.0 > 0.5
        if name in CLEAN:
            solid = without_backdrop(picture, solid)
        if name not in NO_DOTS:
            solid &= ~dotted(picture, solid)
    for shapes, inside in ((BODY, 1), (GAPS, 0)):
        for shape in shapes.get(name, []):
            points = np.array(shape) * np.array([picture.width, picture.height]) / 1000.0
            solid = cv2.fillPoly(solid.astype(np.uint8), [points.round().astype(np.int32)], inside) > 0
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


def outline(mask: Image.Image) -> list:
    """The edge of the cardboard around the figure, in thousandths of the picture: the thick
    edge of the figure is built from it. It goes on past the borders, the frame cuts it."""
    far = 16
    field = np.pad(np.asarray(mask, dtype=np.float32), far, mode="edge")
    field = np.pad(field, 1, constant_values=0)
    level = 128.0 * (1.0 - RIM / SPREAD)
    result = []
    for line in measure.find_contours(field, level):
        if len(line) < 60:
            continue
        line = measure.approximate_polygon(line, 0.55)[:-1]
        points = (line[:, ::-1] - far - 0.5) / np.array([mask.width, mask.height]) * 1000.0
        x, y = points[:, 0], points[:, 1]
        # Holes run the other way round; nobody sees their edge.
        if len(points) > 3 and np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y) * SIGN > 0:
            result.append(np.round(points).astype(int).ravel().tolist())
    return result


def main() -> None:
    source = Path(sys.argv[1])
    wanted = set(sys.argv[2:])
    session = new_session("isnet-anime")
    OUT.mkdir(parents=True, exist_ok=True)
    for path in sorted(source.glob("*.png")):
        if path.stem not in WHOLE and (not wanted or path.stem in wanted):
            cut(path.stem, Image.open(path).convert("RGB"), session).save(OUT / path.name, optimize=True)
            print(path.stem, flush=True)
    edges = {path.stem: outline(Image.open(path)) for path in sorted(OUT.glob("*.png"))}
    EDGES.write_text(json.dumps(edges, separators=(",", ":")))
    heads = {path.stem: head(path.stem, np.asarray(Image.open(path))) for path in sorted(OUT.glob("*.png"))}
    HEADS.write_text("{\n%s\n}\n" % ",\n".join("\t%s: %s" % (json.dumps(name), json.dumps(heads[name])) for name in heads))


if __name__ == "__main__":
    main()
