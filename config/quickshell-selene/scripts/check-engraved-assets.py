#!/usr/bin/env python3
"""check-engraved-assets.py - verify the engraved ornament set (assets/ui/engraved/).

Gold pieces are TONE maps (R=G=B, alpha = coverage) that a shader tints at runtime;
star pieces (glints) are cold colour. Prints ALL OK or the failures.
Run: python3 scripts/check-engraved-assets.py [dir]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

D = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "assets" / "ui" / "engraved"

TONE = {**{f"panel-frame-{r}": (132, 132) for r in (10, 12, 18)}, "cartouche": (120, 40)}
STAR = {"glint-8": (16, 16), "glint-12": (24, 24)}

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
    if a[..., 3].max() < 200: bad(f"{name}: max alpha {a[..., 3].max()} < 200")
    if vis.any() and (np.abs(a[..., 0] - a[..., 1])[vis].max() > 1 or np.abs(a[..., 1] - a[..., 2])[vis].max() > 1):
        bad(f"{name}: not a grey tone map")

for name, size in STAR.items():
    a = load(name)
    if a is None: continue
    if (a.shape[1], a.shape[0]) != size: bad(f"{name}: size {(a.shape[1], a.shape[0])} != {size}")
    vis = a[..., 3] > 40
    if not vis.any(): bad(f"{name}: empty"); continue
    if np.abs(a[..., 0] - a[..., 2])[vis].max() < 6: bad(f"{name}: no colour (looks tone-mapped)")

print("ALL OK" if not fails else "\n".join("FAIL " + f for f in fails))
sys.exit(0 if not fails else 1)
