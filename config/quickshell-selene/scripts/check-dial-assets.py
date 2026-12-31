#!/usr/bin/env python3
"""check-dial-assets.py [ui_dir] - structural checks for the launcher sun glyph
(build-dial-assets.py). Exits non-zero listing every failing file.

Checks per file: exists, RGBA, exact 2x canvas, sane coverage (2-60 % of pixels
with alpha > 8), a solid peak (max alpha >= 200).
"""
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
UI = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "assets" / "ui"

# name: 2x canvas px
SPEC = {
    "glyph-sun": 160,
}


def check(name, size):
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
    return errs


errors = []
for n, s in SPEC.items():
    errors += check(n, s)
for e in errors:
    print("FAIL", e)
print("ok" if not errors else f"{len(errors)} problem(s)")
sys.exit(1 if errors else 0)
