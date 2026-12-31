#!/usr/bin/env python3
"""build-switcher-assets.py - pre-rendered art for the Alt-Tab arcanum switcher
(assets/switcher/). Supersampled rendering via artkit: crisp antialiased
crystal rims with real gaussian glow - the collection-card look that procedural
QML Shapes can't reach.

Palette-aware: every colour is the shipped literal re-expressed relative to its
anchor token via rel() - the default palette reproduces the shipped pixels
exactly, a re-themed token shifts its whole colour family proportionally.
Palette regen passes SELENE_ASSET_OUT=<runtime dir> so themed output lands
outside the repo.

Outputs (all RGBA; rims and masks on canvases padded by 0.26 * hex width):
  crystal-rim[-focused].png rim-only glow - the QML card-life shader lights these
  card-halo.png             elongated gold->astral backglow behind radiant cards
  crystal-mask[-focused].png  white hex alpha masks (inset 6px inside the rim)
                            on the SAME padded canvases as the rims - used
                            by ArcanumPreview's OpacityMask to clip previews
  sparkle.png               tiny 4-point star-glow sprite
Run once: python3 scripts/build-switcher-assets.py
"""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import artkit as ak
from palette import load_palette, DEFAULTS

SS = 4
_OUT_OVERRIDE = os.environ.get("SELENE_ASSET_OUT")
OUT = (Path(_OUT_OVERRIDE) / "switcher") if _OUT_OVERRIDE \
    else (Path(__file__).resolve().parent.parent / "assets" / "switcher")
OUT.mkdir(parents=True, exist_ok=True)

pal = load_palette()
_D = {k: tuple(int(v.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for k, v in DEFAULTS.items()}


def rel(tok, ref):
    """shipped literal `ref` anchored to token `tok`: each channel scaled by
    live/default of the token. Default palette -> exactly `ref`."""
    d, l = _D[tok], pal.rgb(tok)
    return tuple(min(255, round(ref[i] * (l[i] / d[i] if d[i] else 1.0))) for i in range(3))


def hexagon(w, h, inset=0.0):
    """elongated crystal hexagon vertices, bevels at 16% / 84%."""
    i = inset
    return [(w / 2, i), (w - i, h * 0.16 + i * 0.6), (w - i, h * 0.84 - i * 0.6),
            (w / 2, h - i), (i, h * 0.84 - i * 0.6), (i, h * 0.16 + i * 0.6)]


def build_rim(hex_w, hex_h, focused):
    """just the glow stack + sharp rim on a padded canvas, nothing inside.
    Overlaid with a breathing opacity in QML so the card's rim pulses without
    brightening the interior."""
    pad = int(hex_w * 0.26)
    size = ((hex_w + pad * 2) * SS, (hex_h + pad * 2) * SS)
    poly = ak.offset_poly(hexagon(hex_w * SS, hex_h * SS), pad * SS, pad * SS)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    if focused:
        glow_col, rim_col = rel("cyan", (150, 225, 255)), rel("starlight", (246, 251, 255))
        radii = [(4 * SS, 200), (12 * SS, 150), (28 * SS, 95), (52 * SS, 60)]
        rim_w = 5 * SS
    else:
        glow_col, rim_col = rel("crystal", (62, 158, 255)), rel("starlight", (185, 228, 255))
        radii = [(4 * SS, 185), (11 * SS, 125), (24 * SS, 80), (44 * SS, 45)]
        rim_w = 3 * SS
    img.alpha_composite(ak.glow_line(size, poly, glow_col, rim_w * 3, radii))
    ImageDraw.Draw(img).line(poly + [poly[0]], fill=rim_col + (255,), width=rim_w, joint="curve")
    return img


def build_mask(hex_w, hex_h):
    pad = int(hex_w * 0.26)
    size = ((hex_w + pad * 2) * SS, (hex_h + pad * 2) * SS)
    poly = ak.offset_poly(hexagon(hex_w * SS, hex_h * SS, inset=6 * SS),
                          pad * SS, pad * SS)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon(poly, fill=(255, 255, 255, 255))
    return img


def build_halo(pw=480, ph=820, ss=2):
    """soft elongated backglow for a radiant card — stacked blurred ellipses,
    gold heart cooling to astral violet at the fringe (the collection's bright
    cards float in their own light)."""
    W, H = pw * ss, ph * ss
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f, col, a in [(1.00, rel("astral", (90, 74, 156)), 40),
                      (0.72, rel("astral", (122, 96, 200)), 52),
                      (0.46, rel("gold", (226, 185, 106)), 46),
                      (0.24, rel("gold", (240, 210, 150)), 60)]:
        d.ellipse([W / 2 - W * 0.48 * f, H / 2 - H * 0.48 * f,
                   W / 2 + W * 0.48 * f, H / 2 + H * 0.48 * f], fill=col + (a,))
    return img.filter(ImageFilter.GaussianBlur(W * 0.10))


def build_sparkle(r=11):
    """tiny 4-point star-glow sprite for the dust inside the crystal cards -
    replaces the bare Rectangle dots. White-ice core, cool halo, thin cross rays."""
    W = r * 2 * SS
    c = W / 2
    rays = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(rays)
    ray = c * 0.88
    ray_col = rel("starlight", (210, 232, 255))
    # tapered cross rays: stacked lines, thinner & fainter outward
    for (dx, dy) in [(ray, 0), (0, ray)]:
        for f, a in [(1.0, 90), (0.62, 160), (0.3, 230)]:
            d.line([(c - dx * f, c - dy * f), (c + dx * f, c + dy * f)],
                   fill=ray_col + (a,), width=max(1, int(0.45 * SS)))
    rays = rays.filter(ImageFilter.GaussianBlur(0.4 * SS))
    core = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    core.alpha_composite(ak.point_flare((W, W), (c, c), c * 0.5, rel("starlight", (170, 205, 255)), 110))
    d = ImageDraw.Draw(core)
    cr = 1.0 * SS
    d.ellipse([c - cr, c - cr, c + cr, c + cr], fill=rel("starlight", (245, 250, 255)) + (250,))
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    for l in (rays, core):
        img.alpha_composite(l)
    return img


_rim   = build_rim(312, 750, focused=False)
_rimF  = build_rim(450, 990, focused=True)
_spark = build_sparkle()
_halo = build_halo()

ak.save(_rim,   OUT / "crystal-rim.png", SS)
ak.save(_rimF,  OUT / "crystal-rim-focused.png", SS)
ak.save(build_mask(312, 750), OUT / "crystal-mask.png", SS)
ak.save(build_mask(450, 990), OUT / "crystal-mask-focused.png", SS)
ak.save(_spark, OUT / "sparkle.png", SS)
ak.save(_halo,  OUT / "card-halo.png", 2)
