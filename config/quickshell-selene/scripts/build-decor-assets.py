#!/usr/bin/env python3
"""build-decor-assets.py - decor pack 2.0: regenerates the bundled 'selene'
pack (assets/decor/selene/) with artkit's supersampled rendering - luminous
rims, gaussian glows, nebula haze, engraved runes - replacing the original
flat SVG linework.

Slots & display contexts (PNGs are 2x assets; canvas = display*2, SS=4 inside):
  rune-ring.png        660   DiscDecor, shown at discSize*0.85 (~439), rotating
  disc-frame.png       867   DiscDecor frame, shown at discSize*1.12 (578) so the
                             rim lands on the 520-family radius 258 with margin
                             for outward glow/knobs/finial
  corner-filigree.png  224   PanelDecor corners, shown at 56, top-left oriented
  divider.png          640x56  DecorDivider, PreserveAspectFit in a w x 14 box
  moon-cradle.png      248   bar moon pendant ring, shown at 62, rotating

Run once: python3 scripts/build-decor-assets.py   (replaces build-decor.sh)
"""
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import artkit as ak
from palette import load_palette

SS = 4
_OUT_OVERRIDE = os.environ.get("SELENE_ASSET_OUT")
OUT = (Path(_OUT_OVERRIDE) / "decor" / "selene") if _OUT_OVERRIDE \
    else (Path(__file__).resolve().parent.parent / "assets" / "decor" / "selene")
OUT.mkdir(parents=True, exist_ok=True)

# Palette-aware roles (see build-ui-assets.py): gold filament, near-white gems,
# crystal glow, nebula-family haze - all derived from the active palette tokens.
pal = load_palette()
GOLD        = pal.gold
GOLD_BRIGHT = pal.tint("gold", 10)
GOLD_SOFT   = pal.tint("gold", 5)
IVORY       = pal.tint("starlight", 70)
CYAN        = pal.mix("crystal", "cyan", 55)
FACET_BASE  = pal.mix("crystal", "starlight", 55)
# nebula haze blobs (astral/magenta/crystal/teal family)
NEB = [pal.mix("crystal", "astral", 45), pal.magenta, pal.mix("crystal", "cyan", 50),
       pal.crystal, pal.mix("magenta", "astral", 30), pal.teal]


def annulus_mask(size, c, r_out, r_in):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    d.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], fill=255)
    d.ellipse([c - r_in, c - r_in, c + r_in, c + r_in], fill=0)
    return m


def diamond(d, x, y, r, fill, outline=None, ow=0):
    d.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)],
              fill=fill, outline=outline, width=ow)


def taper_line(img, p0, p1, color, w0, w1, a0, a1, steps=24):
    """polyline whose width and alpha fade from p0 to p1 (filament tails)."""
    d = ImageDraw.Draw(img)
    for i in range(steps):
        t0, t1 = i / steps, (i + 1) / steps
        q0 = (p0[0] + (p1[0] - p0[0]) * t0, p0[1] + (p1[1] - p0[1]) * t0)
        q1 = (p0[0] + (p1[0] - p0[0]) * t1, p0[1] + (p1[1] - p0[1]) * t1)
        w = max(1, int(w0 + (w1 - w0) * t0))
        a = int(a0 + (a1 - a0) * t0)
        d.line([q0, q1], fill=color + (a,), width=w)


# ── rune-ring: double crystal rims, engraved runes, nebula haze ──────────
def build_rune_ring():
    png = 660
    W = png * SS
    c = W / 2
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    r_out = W * 0.485
    r_in = W * 0.385
    r_mid = (r_out + r_in) / 2

    # nebula haze trapped between the rims
    haze = ak.nebula((W, W), ak.circle_poly(c, c, r_out), [
        (NEB[0], 55), (NEB[1], 42), (NEB[2], 48),
        (NEB[3], 38), (NEB[4], 34), (NEB[5], 36),
    ], seed_shift=3)
    img.alpha_composite(ak.clip(haze, annulus_mask((W, W), c, r_out, r_in)))

    # rim glows (cool crystal) + sharp gold rings
    img.alpha_composite(ak.ring_glow((W, W), (c, c), r_out, CYAN, 3 * SS,
                                     [(3 * SS, 90), (10 * SS, 55), (22 * SS, 30)]))
    img.alpha_composite(ak.ring_glow((W, W), (c, c), r_in, CYAN, 2 * SS,
                                     [(3 * SS, 70), (9 * SS, 40)]))
    d = ImageDraw.Draw(img)
    for r, w, col, a in [(r_out, 2.2, GOLD_BRIGHT, 255), (r_in, 1.6, GOLD, 235),
                         (r_mid, 0.8, GOLD, 95)]:
        d.ellipse([c - r, c - r, c + r, c + r], outline=col + (a,), width=int(w * SS))

    # engraved runes - 36 stations; every third is a glyph, the rest are ticks
    rr = ak.rng(77)
    for k in range(36):
        ang = 2 * math.pi * k / 36
        ca, sa = math.cos(ang), math.sin(ang)
        if k % 3 == 0:   # angular glyph: 2-3 strokes in a small box at mid radius
            gx, gy = c + r_mid * ca, c + r_mid * sa
            g = W * 0.016
            pts = [(gx + rr.uniform(-g, g), gy + rr.uniform(-g, g)) for _ in range(4)]
            d.line(pts[:3], fill=GOLD + (rr.randint(150, 210),), width=int(1.2 * SS))
            d.line(pts[2:], fill=GOLD + (rr.randint(120, 180),), width=SS)
            d.ellipse([gx - 1.5 * SS, gy - 1.5 * SS, gx + 1.5 * SS, gy + 1.5 * SS],
                      fill=GOLD_BRIGHT + (200,))
        else:            # radial tick between the rims
            ln = W * (0.018 if k % 2 else 0.030)
            r0, r1 = r_mid - ln / 2, r_mid + ln / 2
            d.line([(c + r0 * ca, c + r0 * sa), (c + r1 * ca, c + r1 * sa)],
                   fill=GOLD + (rr.randint(110, 170),), width=SS)

    # sparse star specks in the annulus + compass flares on the outer rim
    sp = ak.star_specks((W, W), ak.circle_poly(c, c, r_out), 26, seed=9, ss=SS)
    img.alpha_composite(ak.clip(sp, annulus_mask((W, W), c, r_out, r_in)))
    for k in range(4):
        ang = math.pi / 2 * k
        img.alpha_composite(ak.point_flare(
            (W, W), (c + r_out * math.cos(ang), c + r_out * math.sin(ang)),
            9 * SS, CYAN, 120))
    return img


# ── disc-frame: ornate gold rim + bevel knobs + finial spire ─────────────
def build_disc_frame():
    png = 867                        # shown at 578 = discSize*1.12 → rim at 258
    W = png * SS
    c = W / 2
    scale = W / 578                  # display px → canvas px
    rim = 258 * scale
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # warm gold aura around the family rim
    img.alpha_composite(ak.ring_glow((W, W), (c, c), rim, GOLD, int(2.5 * scale),
                                     [(2 * scale, 120), (6 * scale, 70), (14 * scale, 38)]))
    d = ImageDraw.Draw(img)
    # echo rings inside and out, then the main rim
    for r, w, a in [(rim + 9 * scale, 0.8, 95), (rim - 9 * scale, 0.7, 70)]:
        d.ellipse([c - r, c - r, c + r, c + r], outline=GOLD + (a,), width=max(1, int(w * scale)))
    d.ellipse([c - rim, c - rim, c + rim, c + rim],
              outline=GOLD_BRIGHT + (255,), width=int(2.2 * scale))

    # bevel knobs riding the rim - cardinal = ivory gems, diagonal = gold studs
    for k in range(8):
        ang = math.pi / 4 * k - math.pi / 2          # k=0 → North (top)
        x, y = c + rim * math.cos(ang), c + rim * math.sin(ang)
        if k % 2 == 0:
            diamond(d, x, y, 10 * scale, IVORY + (255,), GOLD_BRIGHT + (255,), int(1.4 * scale))
            img.alpha_composite(ak.point_flare((W, W), (x, y), 14 * scale, CYAN, 110))
            d = ImageDraw.Draw(img)
            diamond(d, x, y, 4 * scale, GOLD_BRIGHT + (235,))
        else:
            diamond(d, x, y, 5.5 * scale, GOLD + (235,))

    # finial spire crowning North (points outward, like the switcher's focused card).
    # Canvas top is 289 display px from centre (rim 258 + 31): keep the whole spire
    # INCLUDING its flare ≤ 283 so the glow fades out instead of clipping flat.
    tx, ty = c, c - rim
    d.polygon([(tx, ty - 18 * scale), (tx + 5 * scale, ty - 4 * scale),
               (tx - 5 * scale, ty - 4 * scale)], fill=IVORY + (240,))
    d.line([(tx, ty - 18 * scale), (tx, ty - 22 * scale)],
           fill=GOLD_BRIGHT + (220,), width=max(1, int(1.2 * scale)))
    img.alpha_composite(ak.point_flare((W, W), (tx, ty - 18 * scale), 7 * scale, IVORY, 130))
    return img


# ── corner-filigree: mirrored gold curls + gem stud (top-left oriented) ──
def build_corner_filigree():
    png = 224                        # shown at 56
    W = png * SS
    scale = W / 56
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    # diagonal flourish: filament from the corner gem sweeping to a spiral curl,
    # plus a smaller counter-curl on the other side of the diagonal
    spiral = ak.curl_points(33 * scale, 33 * scale, 10.5 * scale, 2.2 * scale,
                            turns=1.45, n=56, rot=math.radians(225))
    main = [(11 * scale, 11 * scale), (18 * scale, 17 * scale),
            (24 * scale, 24 * scale)] + spiral
    sub = ak.curl_points(20 * scale, 33 * scale, 6 * scale, 1.6 * scale,
                         turns=1.2, n=40, mirror=True, rot=math.radians(250))
    sub = [(14 * scale, 19 * scale)] + sub
    for pts, w in [(main, 1.6), (sub, 1.0)]:
        img.alpha_composite(ak.glow_line((W, W), pts, GOLD, int(w * 2 * scale),
                                         [(1.5 * scale, 70), (5 * scale, 38)], closed=False))
        ImageDraw.Draw(img).line(pts, fill=GOLD + (225,), width=max(1, int(w * scale)),
                                 joint="curve")

    # edge filaments fading away from the corner (top + left)
    taper_line(img, (10 * scale, 3 * scale), (54 * scale, 3 * scale), GOLD,
               int(1.2 * scale), 1, 200, 0)
    taper_line(img, (3 * scale, 10 * scale), (3 * scale, 54 * scale), GOLD,
               int(1.2 * scale), 1, 200, 0)

    # gem stud at the corner apex
    d = ImageDraw.Draw(img)
    diamond(d, 7 * scale, 7 * scale, 4 * scale, IVORY + (245,), GOLD_BRIGHT + (255,),
            max(1, int(scale)))
    img.alpha_composite(ak.point_flare((W, W), (7 * scale, 7 * scale), 6 * scale, CYAN, 120))
    return img


# ── divider: tapering filaments meeting at a tiny faceted gem ────────────
def build_divider():
    png_w, png_h = 640, 56
    W, H = png_w * SS, png_h * SS
    scale = H / 14                   # shown in a w x 14 strip
    cx, cy = W / 2, H / 2
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    for sgn in (-1, 1):
        x0 = cx + sgn * 9 * scale
        x1 = cx + sgn * (W / 2 / scale - 4) * scale
        taper_line(img, (x0, cy), (x1, cy), GOLD, int(1.3 * scale), 1, 220, 0)
        # faint glow under the filament near the gem
        img.alpha_composite(ak.glow_line((W, H), [(x0, cy), (x0 + sgn * 60 * scale, cy)],
                                         GOLD, int(2 * scale), [(2 * scale, 60)], closed=False))
        d = ImageDraw.Draw(img)
        diamond(d, cx + sgn * 22 * scale, cy, 1.6 * scale, GOLD + (200,))

    # centre gem - small upright facet diamond
    r = 5.5 * scale
    outline = [(cx, cy - r), (cx + r * 0.78, cy), (cx, cy + r), (cx - r * 0.78, cy)]
    table = [(cx + (p[0] - cx) * 0.42, cy + (p[1] - cy) * 0.42) for p in outline]
    img.alpha_composite(ak.facet_gem((W, H), outline, table, light_deg=225,
                                     base=FACET_BASE, seed=5, ss=max(1, SS // 2)))
    img.alpha_composite(ak.point_flare((W, H), (cx, cy), 7 * scale, IVORY, 120))
    return img


# ── moon-cradle: crescent arcs hugging the bar pendant ───────────────────
def build_moon_cradle():
    png = 248                        # shown at 62, ring hugs radius ~27
    W = png * SS
    c = W / 2
    scale = W / 62
    r = 27 * scale
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    for a0, a1 in [(30, 150), (210, 330)]:
        img.alpha_composite(ak.ring_glow((W, W), (c, c), r, GOLD, int(1.5 * scale),
                                         [(1.5 * scale, 90), (5 * scale, 45)], arc=(a0, a1)))
        d = ImageDraw.Draw(img)
        d.arc([c - r, c - r, c + r, c + r], a0, a1,
              fill=GOLD + (220,), width=max(1, int(1.1 * scale)))
        for ang in (a0, a1):
            x = c + r * math.cos(math.radians(ang))
            y = c + r * math.sin(math.radians(ang))
            diamond(d, x, y, 1.8 * scale, GOLD_BRIGHT + (235,))
    img.alpha_composite(ak.point_flare((W, W), (c, c - r), 4 * scale, IVORY, 110))
    return img


ak.save(build_rune_ring(), OUT / "rune-ring.png", SS)
def build_sky():
    """1920x1080 painted nebula skyscape for the optional `sky` decor slot -
    SpaceBackdrop switches the shader to overlay mode so the procedural
    clouds/twinkle/meteors live ON this image. Built at SS=2 (the canvas is
    huge and the content is soft; 4x supersampling buys nothing here)."""
    ss = 2
    W, H = 1920 * ss, 1080 * ss
    full = [(0, 0), (W, 0), (W, H), (0, H)]
    layers = []                              # (name, RGBA) bottom-first → .ora
    base = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    # deep-space base - stays ABYSSAL: the procedural shader adds clouds and
    # twinkle on top, so the image must read barely brighter than the void
    base.alpha_composite(ak.vertical_gradient((W, H), full, [
        (0.0, pal.shade("void", 42) + (255,)), (0.55, pal.shade("void", 8) + (255,)),
        (0.82, pal.mix("void", "midnight", 40) + (255,)), (1.0, pal.void + (255,)),
    ]))
    layers.append(("abyss base", base))
    # whisper nebula wisps - one diagonal river, very low alpha
    layers.append(("nebula wisps", ak.nebula((W, H), full, [
        (pal.nebula, 34), (pal.astral, 22), (pal.mix("crystal", "astral", 45), 16),
    ], seed_shift=7)))
    # sparse star field + a few heroes (the shader twinkles its own on top)
    layers.append(("star dust", ak.star_specks((W, H), full, 80, seed=11, ss=ss)))
    layers.append(("star mid", ak.star_specks((W, H), full, 28, seed=29, ss=ss)))
    # warm anchor flares (gold) - the Selene signature among the cold blues
    gold = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for (fx, fy, fr, fa) in [(0.18, 0.30, 80, 34), (0.74, 0.62, 100, 28), (0.55, 0.18, 60, 24)]:
        gold.alpha_composite(ak.point_flare((W, H), (fx * W, fy * H), fr * ss, GOLD_SOFT, fa))
    layers.append(("gold anchors", gold))
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for _, l in layers:
        img.alpha_composite(l)
    return img, ss, layers


ak.save(build_disc_frame(), OUT / "disc-frame.png", SS)
ak.save(build_corner_filigree(), OUT / "corner-filigree.png", SS)
ak.save(build_divider(), OUT / "divider.png", SS)
ak.save(build_moon_cradle(), OUT / "moon-cradle.png", SS)
_sky, _sky_ss, _sky_layers = build_sky()
ak.save(_sky, OUT / "sky.png", _sky_ss)
# .ora key-art export - skipped for themed regen (SELENE_ASSET_OUT): the repo
# art source must not be rewritten with palette-tinted colours on every commit.
if not _OUT_OVERRIDE:
    ORA = Path(__file__).resolve().parents[3] / "art" / "ora"
    ORA.mkdir(parents=True, exist_ok=True)
    ak.save_ora(ORA / "decor-sky.ora", _sky_layers, _sky_ss)
