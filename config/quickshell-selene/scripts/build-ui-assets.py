#!/usr/bin/env python3
"""build-ui-assets.py - surface-specific baked art (assets/ui/), rendered with
artkit. NEUTRAL palette doctrine: Theme colors are runtime-mutable via Vision
palettes, so everything here is desaturated moon-crystal (white-blue) with
fixed gold filament only - accent colors stay procedural in QML, layered as
borders/halos over these images.

Outputs (2x assets; display geometry noted per builder):
  stardust-spark.png                  spark for Stardust.qml bursts
  console-guides.png / meteore-guides.png   orbit guides of a disc surface
  disc-rim.png, orb-rim/mask.png, shard-rim/mask.png   rim and mask inputs of
                     the card-life shader
Run once: python3 scripts/build-ui-assets.py
"""
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw
import artkit as ak
from palette import load_palette

SS = 4
# Default OUT = bundled assets/ui (the canonical default-palette build, committed).
# Palette-aware regen passes SELENE_ASSET_OUT=<runtime dir> so themed output lands
# in ~/.config/selene/themed-assets/ui without dirtying the repo.
_OUT_OVERRIDE = os.environ.get("SELENE_ASSET_OUT")
OUT = (Path(_OUT_OVERRIDE) / "ui") if _OUT_OVERRIDE else (Path(__file__).resolve().parent.parent / "assets" / "ui")
OUT.mkdir(parents=True, exist_ok=True)

# ── palette roles ──────────────────────────────────────────────────────────
# Per the NEUTRAL-palette doctrine above, colours are derived from the active
# palette by ROLE so they shift together when the scheme changes:
#   crystal sheen / rims     ← crystal · starlight · cyan
#   gold filament            ← gold (+ light variant)
pal = load_palette()
GOLD_SOFT   = pal.tint("gold", 5)                    # ~ (230,192,116)
CRYSTAL     = pal.crystal
CYAN        = pal.cyan
ICE         = pal.tint("starlight", 70)              # near-white icy rim / studs
ICE_SOFT    = pal.tint("starlight", 38)


# ── card-life rim/mask companions ──────────────────────────────────────────
# The card-life shader (shaders/card-life.frag) samples ONLY the alpha of a
# rim-glow texture + a shape mask on a shared padded canvas — these pairs let
# any surface shape burn/surge like the switcher's crystal cards. Pads leave
# headroom for the plume/embers (hosts pass topExt: 0).

def build_ring_rim(diam, r, ss):
    """circular rim glow on a padded square canvas (discs, orbs)."""
    W = diam * ss
    c = W / 2
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    img.alpha_composite(ak.ring_glow((W, W), (c, c), r * ss, ICE,
                                     2 * ss, [(2 * ss, 200), (6 * ss, 130), (14 * ss, 70), (26 * ss, 35)]))
    return img


def build_ring_mask(diam, r, ss):
    W = diam * ss
    c = W / 2
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(img).ellipse([c - r * ss, c - r * ss, c + r * ss, c + r * ss],
                                fill=(255, 255, 255, 255))
    return img


def build_shard_rim(pad=24):
    """pointy-top hexagon rim (WorkspaceOverview shard, 46x64 display body)."""
    W, H = (46 + 2 * pad) * SS, (64 + 2 * pad) * SS
    poly = [(23, 0), (46, 16), (46, 48), (23, 64), (0, 48), (0, 16)]
    poly = [((x + pad) * SS, (y + pad) * SS) for x, y in poly]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    img.alpha_composite(ak.glow_line((W, H), poly, ICE, 2 * SS,
                                     [(2 * SS, 200), (5 * SS, 130), (12 * SS, 65), (20 * SS, 32)]))
    d = ImageDraw.Draw(img)
    d.line(poly + [poly[0]], fill=ICE + (255,), width=2 * SS, joint="curve")
    return img


def build_shard_mask(pad=24):
    W, H = (46 + 2 * pad) * SS, (64 + 2 * pad) * SS
    poly = [(23, 0), (46, 16), (46, 48), (23, 64), (0, 48), (0, 16)]
    poly = [((x + pad) * SS, (y + pad) * SS) for x, y in poly]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon(poly, fill=(255, 255, 255, 255))
    return img


def build_stardust_spark():
    """22x22 display - six-ray moon-crystal spark for Stardust.qml bursts
    (launch flourish, device switch, unlock). Neutral white-blue core with a
    fixed gold whisper, per the palette doctrine."""
    png = 22
    W = png * SS
    c = W / 2
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    # six rays - long pair vertical, shorter at the others
    for k in range(6):
        a = math.pi / 3 * k - math.pi / 2
        r = (9.5 if k % 3 == 0 else 6.0) * SS
        pts = [(c, c), (c + r * math.cos(a), c + r * math.sin(a))]
        img.alpha_composite(ak.glow_line((W, W), pts, ICE_SOFT, SS, [(0.6 * SS, 200), (2 * SS, 90)], closed=False))
    # bright core + faint gold halo
    img.alpha_composite(ak.point_flare((W, W), (c, c), 4.2 * SS, ICE, 235))
    img.alpha_composite(ak.point_flare((W, W), (c, c), 8.5 * SS, GOLD_SOFT, 60))
    return img


def _arc_glow(size, box, start, sweep, color, width, blur_radii):
    """elliptical-arc variant of ak.ring_glow (PIL arc angles: 0=3 o'clock, CW+,
    matching QML PathAngleArc)."""
    from PIL import ImageChops, ImageFilter
    acc = Image.new("RGBA", size, (0, 0, 0, 0))
    for r, a in blur_radii:
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.arc(box, start, start + sweep, fill=color + (a,), width=width)
        layer = layer.filter(ImageFilter.GaussianBlur(r))
        acc = ImageChops.add(acc, layer)
    return acc


def build_disc_guides(inner, arcs):
    """1040x1040 (shown 520) - the faint concentric orbit guides of a disc
    surface, with the luminous-hairline treatment. `inner` = innermost radius
    (console 78 / meteore 94); `arcs` adds the console's three 100° slider
    underlays at r=200."""
    pw = 1040
    W = pw * SS
    k = W / 520
    c = W / 2
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    faint = [(0.5 * SS, 60), (2 * SS, 26)]
    for r in [inner, 138, 200, 245]:
        img.alpha_composite(ak.ring_glow((W, W), (c, c), r * k, CRYSTAL, max(2, SS), faint))
        # cardinal micro-studs on each guide (N/E/S/W) - engraved-orrery feel
        for q in range(4):
            a = math.pi / 2 * q
            img.alpha_composite(ak.point_flare((W, W), (c + r * k * math.cos(a), c + r * k * math.sin(a)),
                                               2.2 * SS, CYAN, 70))
    if arcs:
        under = [(0.6 * SS, 110), (2.2 * SS, 55), (5 * SS, 26)]
        box = [c - 200 * k, c - 200 * k, c + 200 * k, c + 200 * k]
        for start in (220, 340, 100):
            img.alpha_composite(_arc_glow((W, W), box, start, 100, CRYSTAL, max(3, int(1.5 * SS)), under))
    return img


ak.save(build_stardust_spark(), OUT / "stardust-spark.png", SS)
ak.save(build_disc_guides(78, True), OUT / "console-guides.png", SS)
ak.save(build_disc_guides(94, False), OUT / "meteore-guides.png", SS)
# card-life rim/mask companions (alpha-only inputs for shaders/card-life.frag)
ak.save(build_ring_rim(700, 258, 2), OUT / "disc-rim.png", 2)
ak.save(build_ring_rim(168, 29, SS), OUT / "orb-rim.png", SS)
ak.save(build_ring_mask(168, 27, SS), OUT / "orb-mask.png", SS)
ak.save(build_shard_rim(), OUT / "shard-rim.png", SS)
ak.save(build_shard_mask(), OUT / "shard-mask.png", SS)
