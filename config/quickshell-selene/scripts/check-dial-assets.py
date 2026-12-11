#!/usr/bin/env python3
"""check-dial-assets.py [ui_dir] - structural checks for the launcher dial art
(build-dial-assets.py). Exits non-zero listing every failing file.

Checks per file: exists, RGBA, exact 2x canvas, sane coverage (2-60 % of pixels
with alpha > 8), a solid peak (max alpha >= 200). Rings also: hollow centre
(alpha < 40) and their rim present at the design radius in >= 6 of 8 directions.
"""
import math
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
UI = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "assets" / "ui"

# name: (2x canvas px, ring design radius at DISPLAY scale or None for glyphs)
SPEC = {
    "dial-ring-outer":  (1160, 258),
    "dial-ring-middle": (840, 206),
    "dial-ring-inner":  (500, 110),
    "glyph-sun":        (160, None),
    "glyph-moon":       (192, None),
    "glyph-moon-small": (96, None),
}


def check(name, size, radius):
    p = UI / f"{name}.png"
    if not p.exists():
        return [f"{name}: missing ({p})"]
    im = Image.open(p)
    errs = []
    if im.mode != "RGBA":
        errs.append(f"{name}: mode {im.mode}, want RGBA")
        im = im.convert("RGBA")
    if im.size != (size, size):
        errs.append(f"{name}: size {im.size}, want {size}x{size}")
    a = im.getchannel("A")
    hist = a.histogram()
    total = im.width * im.height
    cover = sum(hist[9:]) / total
    if not (0.02 <= cover <= 0.60):
        errs.append(f"{name}: coverage {cover:.1%} outside 2-60%")
    peak = max(i for i, c in enumerate(hist) if c)
    if peak < 200:
        errs.append(f"{name}: peak alpha {peak} < 200")
    if radius is not None:
        c = im.width // 2
        if a.getpixel((c, c)) >= 40:
            errs.append(f"{name}: centre not hollow (alpha {a.getpixel((c, c))})")
        r2 = radius * 2 * im.width / size  # design radius in canvas px
        hits = 0
        for k in range(8):
            ang = k * math.pi / 4 + math.pi / 8   # between the cardinal finials/medallions
            best = 0
            for dr in range(-6, 7):               # tolerate a few px of rim width/offset
                x = int(c + math.cos(ang) * (r2 + dr)); y = int(c + math.sin(ang) * (r2 + dr))
                if 0 <= x < im.width and 0 <= y < im.height:
                    best = max(best, a.getpixel((x, y)))
            hits += best > 100
        if hits < 6:
            errs.append(f"{name}: rim at r={radius} found in only {hits}/8 directions")
    return errs


errors = []
for n, (s, r) in SPEC.items():
    errors += check(n, s, r)
for e in errors:
    print("FAIL", e)
print("ok" if not errors else f"{len(errors)} problem(s)")
sys.exit(1 if errors else 0)
