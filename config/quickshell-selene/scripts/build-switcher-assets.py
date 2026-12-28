#!/usr/bin/env python3
"""build-switcher-assets.py - pre-rendered art for the Alt-Tab arcanum switcher
(assets/switcher/). Supersampled rendering via artkit: crisp antialiased
crystal rims with real gaussian glow, nebula interiors, star specks - the
collection-card look that procedural QML Shapes can't reach.

Palette-aware: every colour is the shipped literal re-expressed relative to its
anchor token via rel() - the default palette reproduces the shipped pixels
exactly, a re-themed token shifts its whole colour family proportionally.
Palette regen passes SELENE_ASSET_OUT=<runtime dir> so themed output lands
outside the repo (and the .ora key-art export is skipped).

Outputs (all RGBA, glow margin baked in at pad = 0.26 * hex width):
  crystal-card.png          unfocused crystal  (hex 312x750  + pad)
  crystal-card-focused.png  focused crystal    (hex 450x990  + pad, white ornate rim)
  crystal-rim[-focused].png rim-only glow companions (same canvases) - the QML
                            card-life shader lights these, overlaid on the card art
  galaxy-arms.png           round spiral arms, squashed + spun in QML (the vortex turns)
  card-halo.png             elongated gold->astral backglow behind radiant cards
  mote.png                  tiny gold dust mote (ambient drift in both scenes)
  world.png                 dusk-violet drifting planet silhouette (small distant pair)
  horizon.png               violet nebula bowl glow for the scene's bottom edge
  cloud-1/2.png             violet nebula cloud wisps + star specks (scene edges)
  crystal-mask[-focused].png  white hex alpha masks (inset 6px inside the rim)
                            on the SAME padded canvases as the card art - used
                            by ArcanumPreview's OpacityMask to clip previews
Run once: python3 scripts/build-switcher-assets.py
"""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops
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


def build_crystal(hex_w, hex_h, focused):
    pad = int(hex_w * 0.26)
    size = ((hex_w + pad * 2) * SS, (hex_h + pad * 2) * SS)
    poly = ak.offset_poly(hexagon(hex_w * SS, hex_h * SS), pad * SS, pad * SS)

    img = Image.new("RGBA", size, (0, 0, 0, 0))

    # interior - deep heart, luminous points
    img.alpha_composite(ak.vertical_gradient(size, poly, [
        (0.00, rel("crystal", (40, 92, 196)) + (120,)),
        (0.22, rel("midnight", (12, 20, 62)) + (215,)),
        (0.50, rel("midnight", (9, 15, 48)) + (222,)),
        (0.78, rel("midnight", (11, 19, 58)) + (215,)),
        (1.00, rel("crystal", (38, 100, 215)) + (125,)),
    ]))
    img.alpha_composite(ak.nebula(size, poly, [
        (rel("crystal", (58, 108, 218)), 85), (rel("magenta", (122, 80, 218)), 70),
        (rel("cyan", (44, 168, 222)), 78),
        (rel("crystal", (58, 108, 218)), 60), (rel("magenta", (150, 90, 230)), 55),
        (rel("crystal", (70, 140, 240)), 66),
        (rel("teal", (46, 200, 188)), 60), (rel("teal", (50, 180, 210)), 48),
    ], seed_shift=7 if focused else 0))
    img.alpha_composite(ak.star_specks(size, poly, 46 if focused else 34,
                                       seed=11 if focused else 3, ss=SS))

    # inner facet ghost
    inner = ak.offset_poly(hexagon(hex_w * SS, hex_h * SS, inset=9 * SS),
                           pad * SS, pad * SS)
    d = ImageDraw.Draw(img)
    d.line(inner + [inner[0]], fill=rel("starlight", (150, 205, 255)) + (80,), width=SS, joint="curve")

    # ornate corner filigree — starlight curls tucked inside the top and bottom
    # points (the collection cards' engraved interior), mirrored left/right
    curl_col = rel("starlight", (170, 212, 255))
    cx = (pad + hex_w / 2) * SS
    for cy, flip in [((pad + hex_h * 0.115) * SS, 1.0), ((pad + hex_h * 0.885) * SS, -1.0)]:
        for mirror in (1.0, -1.0):
            pts = ak.curl_points(0, 0, hex_w * 0.028 * SS, hex_w * 0.16 * SS,
                                 turns=0.62, n=36, rot=0.5 if mirror > 0 else 2.64)
            curl = [(cx + px * mirror, cy + py * flip) for px, py in pts]
            img.alpha_composite(ak.glow_line(size, curl, curl_col, SS,
                                             [(2 * SS, 46)], closed=False))
            d = ImageDraw.Draw(img)
            d.line(curl, fill=curl_col + (60,), width=SS, joint="curve")

    # rim glow + sharp rim
    if focused:
        glow_col, rim_col = rel("cyan", (150, 225, 255)), rel("starlight", (246, 251, 255))
        radii = [(4 * SS, 200), (12 * SS, 150), (28 * SS, 95), (52 * SS, 60)]
        rim_w = 5 * SS
    else:
        glow_col, rim_col = rel("crystal", (62, 158, 255)), rel("starlight", (185, 228, 255))
        radii = [(4 * SS, 185), (11 * SS, 125), (24 * SS, 80), (44 * SS, 45)]
        rim_w = 3 * SS
    img.alpha_composite(ak.glow_line(size, poly, glow_col, rim_w * 3, radii))
    d = ImageDraw.Draw(img)
    d.line(poly + [poly[0]], fill=rim_col + (255,), width=rim_w, joint="curve")

    if focused:   # ornate white frame: gold filament + bevel knobs + finial
        gold = ak.offset_poly(hexagon(hex_w * SS, hex_h * SS, inset=4.5 * SS),
                              pad * SS, pad * SS)
        d.line(gold + [gold[0]], fill=pal.rgba("gold", 200), width=int(1.4 * SS), joint="curve")
        knob = rel("starlight", (244, 250, 255))
        for vx, vy in [poly[1], poly[2], poly[4], poly[5]]:   # bevel knobs
            r = 6 * SS
            d.polygon([(vx, vy - r), (vx + r, vy), (vx, vy + r), (vx - r, vy)],
                      fill=knob + (255,))
        tx, ty = poly[0]                                       # finial spire
        d.polygon([(tx, ty - 24 * SS), (tx + 7 * SS, ty - 2 * SS),
                   (tx - 7 * SS, ty - 2 * SS)], fill=knob + (235,))
        bx, by = poly[3]
        d.polygon([(bx, by + 12 * SS), (bx + 4 * SS, by + 1 * SS),
                   (bx - 4 * SS, by + 1 * SS)], fill=knob + (210,))

    # luminous flares at the points
    top, bottom = poly[0], poly[3]
    fa = 150 if focused else 110
    img.alpha_composite(ak.point_flare(size, top, 22 * SS, rel("starlight", (210, 240, 255)), fa))
    img.alpha_composite(ak.point_flare(size, bottom, 18 * SS, rel("starlight", (190, 230, 255)), fa - 25))
    return img


def build_rim(hex_w, hex_h, focused):
    """rim-only companion to build_crystal - just the glow stack + sharp rim on the
    same padded canvas, nothing inside. Overlaid with a breathing opacity in QML so
    the card's rim pulses without brightening the interior."""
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


def build_world(diam=300):
    """dusk-lit violet planet silhouette. Semi-transparent body so the nebula
    bleeds through (the old near-black ball read as a hole punched in the sky),
    with a lavender crown light along the upper limb + atmospheric halo."""
    W = diam * SS
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    c = W / 2
    r = W * 0.46
    disc = ak.circle_poly(c, c, r)
    # body - violet-navy dusk gradient, translucent enough to sit IN the sky
    img.alpha_composite(ak.vertical_gradient((W, W), disc, [
        (0.00, rel("nebula", (36, 34, 70)) + (196,)),
        (0.45, rel("nebula", (22, 21, 50)) + (210,)),
        (1.00, rel("nebula", (13, 13, 32)) + (220,)),
    ]))
    # crown light - wide lavender glow along the upper limb (PIL arc: 0°=3 o'clock
    # CW, so 150→330 sweeps lower-left over the top to upper-right)
    img.alpha_composite(ak.ring_glow((W, W), (c, c), r, rel("crystal", (125, 145, 225)), 3 * SS,
                                     [(4 * SS, 90), (10 * SS, 55), (22 * SS, 30)],
                                     arc=(150, 330)))
    # faint cool halo all round (atmosphere against the void)
    img.alpha_composite(ak.ring_glow((W, W), (c, c), r, rel("crystal", (96, 130, 210)), 2 * SS,
                                     [(6 * SS, 40), (14 * SS, 22)]))
    return img


def build_cloud(seed, pw=520, ph=320, ss=2, stars=True):
    """violet nebula cloud wisp + a few star specks - replaces the big planet
    silhouettes at the scene edges (they read as black holes over the sky).
    Deterministic per seed so the two clouds differ. stars=False → pure smoke,
    no baked specks (for the screensaver's drifting overcast haze, where specks
    sliding with the cloud read as a panning image)."""
    W, H = pw * ss, ph * ss
    rng = ak.rng(seed)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wisps = [rel("astral", (96, 70, 190)), rel("magenta", (120, 86, 215)),
             rel("magenta", (150, 110, 235)), rel("magenta", (190, 150, 250))]
    # clustered soft ellipses, denser toward the centre, edges fade to nothing
    for i in range(14):
        col = wisps[i % len(wisps)]
        cx = W * (0.5 + (rng.random() - 0.5) * 0.45)
        cy = H * (0.5 + (rng.random() - 0.5) * 0.40)
        rx = W * (0.09 + rng.random() * 0.13)
        ry = rx * (0.45 + rng.random() * 0.45)
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col + (28 + int(rng.random() * 26),))
    img = img.filter(ImageFilter.GaussianBlur(H * 0.07))
    # elliptical alpha falloff - guarantees fully transparent canvas edges (blobs
    # clipped by the canvas + blur otherwise leave a visible rectangle border)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).ellipse([W * 0.06, H * 0.06, W * 0.94, H * 0.94], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(H * 0.10))
    img.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    # star specks caught in the cloud (drawn after the blur so they stay crisp)
    if stars:
        d = ImageDraw.Draw(img)
        star = rel("starlight", (225, 238, 255))
        for i in range(10):
            sx = W * (0.18 + rng.random() * 0.64)
            sy = H * (0.18 + rng.random() * 0.64)
            r = (0.8 + rng.random() * 1.4) * ss
            a = 120 + int(rng.random() * 110)
            d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=star + (a,))
            if i % 3 == 0:
                img.alpha_composite(ak.point_flare((W, H), (sx, sy), 4 * ss, rel("starlight", (200, 225, 255)), 70))
                d = ImageDraw.Draw(img)
    return img


def build_horizon(pw=1400, ph=420, ss=2):
    """soft violet nebula bowl for the bottom of the switcher scene - the wide
    dome of light the cards float above on the collection screen. Rendered at
    ss=2 (it's all soft blur; SS=4 would just cost file size)."""
    W, H = pw * ss, ph * ss
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # stacked ellipses centred just below the bottom edge → dome that fades up
    for rx, ry, col, a in [
        (0.62, 0.95, rel("astral", (96, 70, 190)), 60),
        (0.46, 0.70, rel("magenta", (120, 86, 215)), 70),
        (0.30, 0.45, rel("magenta", (150, 110, 235)), 80),
        (0.16, 0.24, rel("magenta", (190, 150, 250)), 90),
    ]:
        cx, cy = W / 2, H * 1.05
        d.ellipse([cx - W * rx, cy - H * ry, cx + W * rx, cy + H * ry], fill=col + (a,))
    return img.filter(ImageFilter.GaussianBlur(H * 0.10))


def build_mask(hex_w, hex_h):
    pad = int(hex_w * 0.26)
    size = ((hex_w + pad * 2) * SS, (hex_h + pad * 2) * SS)
    poly = ak.offset_poly(hexagon(hex_w * SS, hex_h * SS, inset=6 * SS),
                          pad * SS, pad * SS)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon(poly, fill=(255, 255, 255, 255))
    return img


def build_sky(pw=2560, ph=1440, ss=2):
    """full panorama behind the arcanum collection - deep violet abyss with a
    diagonal milky river, layered nebula wisps, a real star field and the gold
    Selene anchor flares. Replaces the flat scrim + dashed Canvas ellipses.
    Centre stays calm so the crystal cards read against it."""
    W, H = pw * ss, ph * ss
    full = [(0, 0), (W, 0), (W, H), (0, H)]
    rng = ak.rng(42)
    layers = []                                   # (name, RGBA) bottom-first → .ora
    base = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    # abyssal base, faintly violet toward the bottom (the horizon bowl sits there)
    base.alpha_composite(ak.vertical_gradient((W, H), full, [
        (0.0, rel("void", (4, 5, 16)) + (255,)), (0.45, rel("void", (7, 8, 26)) + (255,)),
        (0.80, rel("nebula", (14, 12, 40)) + (255,)), (1.0, rel("nebula", (18, 14, 48)) + (255,)),
    ]))
    layers.append(("abyss base", base))
    # diagonal milky river - hand-placed soft ellipses along the band, heavy blur
    band = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    river = [rel("astral", (96, 70, 190)), rel("magenta", (130, 96, 225)),
             rel("crystal", (88, 110, 220)), rel("magenta", (165, 120, 245))]
    for i in range(16):
        f = i / 15.0
        cx = W * (0.05 + 0.95 * f) + (rng.random() - 0.5) * W * 0.05
        cy = H * (0.85 - 0.70 * f) + (rng.random() - 0.5) * H * 0.07
        rx = W * (0.06 + rng.random() * 0.06)
        ry = rx * (0.36 + rng.random() * 0.3)
        bd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry],
                   fill=river[i % len(river)] + (16 + int(rng.random() * 14),))
    band = band.filter(ImageFilter.GaussianBlur(H * 0.045))
    layers.append(("milky river", band))
    # swirling galaxy disc at the bottom centre - the collection scene's vortex:
    # stacked squashed ellipse haze + two opposed log-spiral arms on the disc plane
    gal = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gal)
    gcx, gcy = W * 0.5, H * 0.96
    grx = W * 0.24
    for f, col, a in [(1.00, rel("astral", (96, 70, 190)), 46),
                      (0.66, rel("magenta", (150, 110, 235)), 64),
                      (0.36, rel("gold", (210, 176, 120)), 66),
                      (0.16, rel("starlight", (232, 238, 255)), 92)]:
        gd.ellipse([gcx - grx * f, gcy - grx * 0.34 * f,
                    gcx + grx * f, gcy + grx * 0.34 * f], fill=col + (a,))
    gal = gal.filter(ImageFilter.GaussianBlur(H * 0.02))
    # (the spiral arms live in galaxy-arms.png and ROTATE in QML — only the haze is baked)
    layers.append(("galaxy disc", gal))
    # free nebula wisps for variety, very low alpha
    layers.append(("nebula wisps", ak.nebula((W, H), full, [
        (pal.nebula, 26), (rel("astral", (104, 80, 190)), 18), (rel("crystal", (58, 108, 218)), 12),
    ], seed_shift=3)))
    # faint teal aurora streaks in the upper sky (before the stars, so they ride on top)
    aur = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ad = ImageDraw.Draw(aur)
    for (x0, y0, x1, y1, wdt, col, a) in [
        (0.08, 0.30, 0.46, 0.06, 0.022, rel("teal", (70, 200, 190)), 76),
        (0.55, 0.24, 0.94, 0.04, 0.017, rel("aurora", (127, 220, 176)), 62),
        (0.30, 0.18, 0.66, 0.02, 0.012, rel("teal", (86, 210, 200)), 46)]:
        ad.line([(W * x0, H * y0), (W * x1, H * y1)], fill=col + (a,), width=int(H * wdt))
    layers.append(("aurora streaks", aur.filter(ImageFilter.GaussianBlur(H * 0.022))))
    # star field: dust, mid, heroes (heroes get flares)
    layers.append(("star dust", ak.star_specks((W, H), full, 150, seed=13, ss=ss)))
    layers.append(("star mid", ak.star_specks((W, H), full, 55, seed=27, ss=ss)))
    heroes = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(heroes)
    hero = rel("starlight", (228, 240, 255))
    for i in range(14):
        sx, sy = W * rng.random(), H * rng.random()
        r = (1.3 + rng.random() * 1.6) * ss
        d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=hero + (235,))
        heroes.alpha_composite(ak.point_flare((W, H), (sx, sy), 9 * ss, rel("starlight", (205, 228, 255)), 80))
        d = ImageDraw.Draw(heroes)
    layers.append(("hero stars", heroes))
    # small dark planets adrift in the field (they occlude the stars behind them)
    plan = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for fx, fy, pr in [(0.13, 0.30, 0.026), (0.86, 0.18, 0.017), (0.68, 0.09, 0.011)]:
        px, py, r = fx * W, fy * H, pr * W
        disc = ak.circle_poly(px, py, r)
        plan.alpha_composite(ak.vertical_gradient((W, H), disc, [
            (0.0, rel("nebula", (32, 29, 64)) + (222,)),
            (1.0, rel("void", (9, 9, 24)) + (238,))]))
        plan.alpha_composite(ak.ring_glow((W, H), (px, py), r, rel("crystal", (110, 130, 215)),
                                          int(1.5 * ss), [(2 * ss, 70), (6 * ss, 35)], arc=(150, 330)))
    layers.append(("far planets", plan))
    # gold Selene anchors among the cold violets
    gold = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for (fx, fy, fr, fa) in [(0.16, 0.24, 90, 30), (0.80, 0.56, 110, 26), (0.50, 0.12, 70, 22)]:
        gold.alpha_composite(ak.point_flare((W, H), (fx * W, fy * H), fr * ss, rel("gold", (230, 192, 116)), fa))
    layers.append(("gold anchors", gold))
    # calm the centre where the cards live (soft dark veil, edges untouched)
    veil = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(veil).ellipse([W * 0.22, H * 0.20, W * 0.78, H * 0.86],
                                 fill=rel("void", (3, 4, 12)) + (60,))
    layers.append(("centre veil", veil.filter(ImageFilter.GaussianBlur(H * 0.10))))
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for _, l in layers:
        img.alpha_composite(l)
    return img, layers


def build_galaxy_arms(diam=1100, ss=2):
    """the galaxy vortex's spiral arms on a transparent square canvas, drawn ROUND —
    QML squashes them onto the disc plane (Scale yScale 0.34) and spins them slowly
    over the baked haze, so the vortex actually turns."""
    W = diam * ss
    c = W / 2
    grx = W * 0.46
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    for rot, bright in [(0.0, 1.0), (3.14159, 1.0), (1.57, 0.45)]:   # two main arms + a faint third
        pts = ak.curl_points(0, 0, grx * 0.10, grx * 0.95, turns=0.8, n=48, rot=rot)
        arm = [(c + px, c + py) for px, py in pts]
        col = rel("starlight", (200, 215, 255))
        img.alpha_composite(ak.glow_line((W, W), arm, col, int(2 * ss),
                                         [(3 * ss, int(70 * bright)), (9 * ss, int(40 * bright))],
                                         closed=False))
    img.alpha_composite(ak.point_flare((W, W), (c, c), grx * 0.18, rel("starlight", (232, 238, 255)), 90))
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


def build_mote(r=8, ss=2):
    """tiny gold dust mote — a warm point flare with a pin-bright heart, drifting
    through both arcanum scenes."""
    W = r * 2 * ss
    c = W / 2
    # the glow ends inside the picture and is gold to its end (it was cut at the edge: a small dark square)
    img = Image.new("RGBA", (W, W), rel("gold", (226, 185, 106)) + (0,))
    img.putalpha(ak.point_flare((W, W), (c, c), c * 0.42, (0, 0, 0), 150).getchannel("A"))
    d = ImageDraw.Draw(img)
    cr = 0.9 * ss
    d.ellipse([c - cr, c - cr, c + cr, c + cr], fill=rel("gold", (250, 226, 170)) + (240,))
    return img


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
    layers = [("cross rays", rays), ("core glow", core)]
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    for _, l in layers:
        img.alpha_composite(l)
    return img, layers


_card  = build_crystal(312, 750, focused=False)
_cardF = build_crystal(450, 990, focused=True)
_rim   = build_rim(312, 750, focused=False)
_rimF  = build_rim(450, 990, focused=True)
_world = build_world()
_horiz = build_horizon()
_cl1   = build_cloud(seed=5)
_cl2   = build_cloud(seed=11)
_cls1  = build_cloud(seed=5,  stars=False)   # star-free drifting haze (screensaver overcast)
_cls2  = build_cloud(seed=11, stars=False)
_sky, _sky_layers = build_sky()
_spark, _spark_layers = build_sparkle()
_arms = build_galaxy_arms()
_halo = build_halo()
_mote = build_mote()

ak.save(_card,  OUT / "crystal-card.png", SS)
ak.save(_cardF, OUT / "crystal-card-focused.png", SS)
ak.save(_rim,   OUT / "crystal-rim.png", SS)
ak.save(_rimF,  OUT / "crystal-rim-focused.png", SS)
ak.save(_world, OUT / "world.png", SS)
ak.save(_horiz, OUT / "horizon.png", 2)
ak.save(_cl1,   OUT / "cloud-1.png", 2)
ak.save(_cl2,   OUT / "cloud-2.png", 2)
ak.save(_cls1,  OUT / "cloud-soft-1.png", 2)
ak.save(_cls2,  OUT / "cloud-soft-2.png", 2)
ak.save(build_mask(312, 750), OUT / "crystal-mask.png", SS)
ak.save(build_mask(450, 990), OUT / "crystal-mask-focused.png", SS)
ak.save(_sky,   OUT / "switcher-sky.png", 2)
ak.save(_spark, OUT / "sparkle.png", SS)
ak.save(_arms,  OUT / "galaxy-arms.png", 2)
ak.save(_halo,  OUT / "card-halo.png", 2)
ak.save(_mote,  OUT / "mote.png", 2)

# layered .ora companions (key art) → selene/art/ora - open in Krita/GIMP.
# Multi-layer where the builder is compositional; single-layer otherwise.
# Skipped for themed regen (SELENE_ASSET_OUT) - the repo art sources must not
# be rewritten with palette-tinted colours on every palette commit.
if not _OUT_OVERRIDE:
    ORA = Path(__file__).resolve().parents[3] / "art" / "ora"
    ORA.mkdir(parents=True, exist_ok=True)
    ak.save_ora(ORA / "switcher-sky.ora", _sky_layers, 2)
    ak.save_ora(ORA / "sparkle.ora", _spark_layers, SS)
    ak.save_ora(ORA / "switcher-horizon.ora", [("horizon", _horiz)], 2)
    ak.save_ora(ORA / "switcher-cloud-1.ora", [("cloud", _cl1)], 2)
    ak.save_ora(ORA / "switcher-cloud-2.ora", [("cloud", _cl2)], 2)
    ak.save_ora(ORA / "switcher-world.ora", [("world", _world)], SS)
    ak.save_ora(ORA / "galaxy-arms.ora", [("arms", _arms)], 2)
    ak.save_ora(ORA / "card-halo.ora", [("halo", _halo)], 2)
    ak.save_ora(ORA / "crystal-card.ora", [("crystal", _card)], SS)
    ak.save_ora(ORA / "crystal-card-focused.ora", [("crystal", _cardF)], SS)
