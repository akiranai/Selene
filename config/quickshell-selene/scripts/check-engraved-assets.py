#!/usr/bin/env python3
"""check-engraved-assets.py - verify the engraved ornament set (assets/ui/engraved/).

Gold pieces are TONE maps (R=G=B, alpha = coverage) that a shader tints at runtime;
star pieces (glints, moon phases) are cold colour. Prints ALL OK or the failures.
Run: python3 scripts/check-engraved-assets.py [dir]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

D = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "assets" / "ui" / "engraved"

TONE = {**{f"panel-frame-{r}": (132, 132) for r in (10, 12, 18)}, **{f"small-frame-{r}": (76, 76) for r in (10, 12)}, "cartouche": (120, 40), "divider-rule": (200, 16),
        "bar-rule": (48, 8), "toast-scale": (8, 12), "divider-medallion": (192, 56), "clock-scale": (440, 28),
        "well-30": (60, 60), "dial-44": (88, 88), "dial-60": (120, 120)}
STAR = {"glint-5": (10, 10), "glint-8": (16, 16), "glint-12": (24, 24), **{f"moon-{i}": (44, 44) for i in range(8)}}

HAIRLINE = {"divider-rule", "bar-rule", "toast-scale"}
fails = []
def bad(msg): fails.append(msg)

def load(name):
    p = D / (name + ".png")
    if not p.exists():
        bad(f"missing {p.name}"); return None
    return np.asarray(Image.open(p).convert("RGBA")).astype(int)

for name, size in TONE.items():
    a = load(name)
    if a is None: continue
    if (a.shape[1], a.shape[0]) != size: bad(f"{name}: size {(a.shape[1], a.shape[0])} != {size}")
    vis = a[..., 3] > 0
    floor = 150 if name in HAIRLINE else 200   # 1x sub-pixel hairlines peak lower
    if a[..., 3].max() < floor: bad(f"{name}: max alpha {a[..., 3].max()} < {floor}")
    if vis.any() and (np.abs(a[..., 0] - a[..., 1])[vis].max() > 1 or np.abs(a[..., 1] - a[..., 2])[vis].max() > 1):
        bad(f"{name}: not a grey tone map")

for name, size in STAR.items():
    a = load(name)
    if a is None: continue
    if (a.shape[1], a.shape[0]) != size: bad(f"{name}: size {(a.shape[1], a.shape[0])} != {size}")
    vis = a[..., 3] > 40
    if not vis.any(): bad(f"{name}: empty"); continue
    if np.abs(a[..., 0] - a[..., 2])[vis].max() < 6: bad(f"{name}: no colour (looks tone-mapped)")

# small-frame edge tiles must be uniform along their axis (stretch/round invisible)
for r in (10, 12):
    a = load(f"small-frame-{r}")
    if a is not None and a.shape[:2] == (76, 76):
        top = a[0:30, 30:46]; left = a[30:46, 0:30]
        if np.abs(top - top[:, :1]).max() > 2: bad(f"small-frame-{r}: top edge tile not uniform")
        if np.abs(left - left[:1, :]).max() > 2: bad(f"small-frame-{r}: left edge tile not uniform")

# moon phases: lit area grows new → full
def lit(i):
    m = load(f"moon-{i}")
    return 0 if m is None else int(((m[..., :3].mean(-1) > 170) & (m[..., 3] > 200)).sum())
if not (lit(0) < lit(2) < lit(4)): bad(f"moon lit areas not increasing: {lit(0)}, {lit(2)}, {lit(4)}")

print("ALL OK" if not fails else "\n".join("FAIL " + f for f in fails))
sys.exit(0 if not fails else 1)
