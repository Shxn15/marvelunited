#!/usr/bin/env python3
"""Compares the action symbols printed on every hero card scan with the card data.

Reads data/heroes/*.json, crops the action strip at the bottom of each card
image and recognises its icons by colour (move green, heroic yellow, attack red,
wild = all three on grey). Prints every card whose printed symbols differ from
its "symbols" entry. Needs Pillow. Usage: python3 tools/check_card_symbols.py
"""
import json, glob, sys, colorsys
from PIL import Image
ROOT = sys.argv[1] if len(sys.argv) > 1 else __import__("os").path.dirname(__import__("os").path.dirname(__import__("os").path.abspath(__file__)))
def classify(path):
    im = Image.open(path).convert('RGB')
    w, h = im.size
    strip = im.crop((int(w*0.2), int(h*0.82), int(w*0.82), int(h*0.95))).resize((300, 60))
    px = strip.load()
    cols = []
    for x in range(300):
        kinds = []
        for y in range(60):
            r, g, b = [c/255 for c in px[x, y]]
            hh, s, v = colorsys.rgb_to_hsv(r, g, b)
            # Pale green portions of printed wilds can fall below 45% saturation.
            if s < 0.40 or v < 0.35:
                continue
            deg = hh*360
            if 64 <= deg <= 165: kinds.append("g")
            elif 36 <= deg < 64: kinds.append("y")
            elif deg < 25 or deg > 330: kinds.append('r')
        cols.append(kinds)
    segs = []; cur = None; gap = 0
    for x, k in enumerate(cols):
        if len(k) >= 3:
            if cur is None: cur = [x, x, []]
            cur[1] = x; cur[2] += k; gap = 0
        elif cur is not None:
            gap += 1
            if gap > 14:
                segs.append(cur); cur = None; gap = 0
    if cur: segs.append(cur)
    out = []
    for a, b, k in segs:
        if a <= 2 or b >= 297 or b - a < 18 or len(k) < 80: continue  # edges: card border, not icons
        n = len(k); g = k.count('g')/n; y = k.count('y')/n; r = k.count('r')/n
        if g > 0.12 and y > 0.12 and r > 0.08: out.append('wild')
        elif g >= max(y, r): out.append('move')
        elif y > r: out.append('heroic')
        else: out.append('attack')
    return out
bad = 0; total = 0
for f in sorted(glob.glob(ROOT + '/data/heroes/*.json')):
    d = json.load(open(f))
    for e in d['deck']:
        art = e.get('art', '').replace('res://', ROOT + '/')
        total += 1
        try:
            seen = classify(art)
        except Exception as ex:
            print('ERR', e['id'], ex); continue
        want = e.get('symbols', [])
        if sorted(seen) != sorted(want):
            bad += 1
            print('DIFF', e['id'], e.get('name'), 'data', want, 'print', seen)
print('cards', total, 'diffs', bad)
sys.exit(1 if bad else 0)
