#!/usr/bin/env python3
"""build-ui-assets.py - surface-specific baked art (assets/ui/), rendered with
artkit. NEUTRAL palette doctrine: Theme colors are runtime-mutable via Vision
palettes, so everything here is desaturated moon-crystal (white-blue) with
fixed gold filament only - accent colors stay procedural in QML, layered as
borders/halos over these images.

Outputs (2x assets; display geometry noted per builder):
  orb-seat.png / orb-seat-armed.png   PowerMenu action orbs (84x84 display,
                                      58px gem body under the QML accent ring)
  house-seat.png / house-seat-selected.png   launcher app tiles (76x76 display,
                                      46px rounded-square body under QML borders)
  panel-frame.png    nine-patch (1x, 144x144, border 48) for PanelFrame.qml -
                     gold filament tracing a radius-12 panel edge, filigree
                     corners with gem studs; edge strips uniform for stretching
  popover-tail.png   48x26 (1x) crystal wedge pointing up (popover pointer);
                     32x16 wedge + 8px side / 10px top glow margin, base flush
  vision-gem.png     88x88 display: upright faceted moon-crystal diamond for
                     Vision palette cards (accent halo stays procedural)
  toast-frame.png    nine-patch (1x, 96x96, border 32) - slim gold filament with
                     corner studs for notification toasts (radius-10 edge)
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
#   surface (disc/tile body) ← void/midnight/indigo ladder
#   crystal sheen / rims     ← crystal · starlight · cyan
#   gold filament            ← gold (+ light/echo variants)
#   nebula interior          ← astral · magenta · crystal
pal = load_palette()
GOLD        = pal.gold                               # filament
GOLD_SOFT   = pal.tint("gold", 5)                    # ~ (230,192,116)
GOLD_HI     = pal.tint("gold", 10)                   # ~ (240,206,132)
GOLD_PALE   = pal.tint("gold", 42)                   # ~ (240,225,190) tip flare
CRYSTAL     = pal.crystal
CYAN        = pal.cyan
STARLIGHT   = pal.starlight
ICE         = pal.tint("starlight", 70)              # near-white icy rim / studs
ICE_SOFT    = pal.tint("starlight", 38)
GLOW_BLUE   = pal.tint("cyan", 38)                   # ~ (190,230,255) rim glow
SHEEN       = pal.mix("crystal", "starlight", 55)    # hex ghost / soft crystal line
RIM_IDLE    = pal.crystal                            # idle rim (low alpha)
RIM_IDLE_HI = pal.tint("crystal", 28)
FACET_BASE  = pal.mix("crystal", "starlight", 35)    # vision gem body
DEEP_BLUE   = pal.mix("indigo", "crystal", 52)       # osd inner bloom / deep accents
# surface ladder (deep → lit) for disc/tile gradients
SURF_DEEP   = pal.mix("void", "indigo", 72)          # deepest heart
SURF_BODY   = pal.shade("indigo", 12)                # mid body
SURF_LIT    = pal.mix("indigo", "crystal", 38)       # luminous limb / lit edge
SURF_HI     = pal.mix("indigo", "crystal", 60)       # brightest step
# nebula interior blobs (astral/magenta/crystal family)
NEB1 = pal.mix("crystal", "astral", 45)
NEB2 = pal.mix("cyan", "crystal", 30)
NEB3 = pal.magenta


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


def build_toast_rim(pad=40, ss=2):
    """rounded-rect rim (notification toast, 350x92 r10 display body)."""
    W, H = (350 + 2 * pad) * ss, (92 + 2 * pad) * ss
    box = [pad * ss, pad * ss, (pad + 350) * ss, (pad + 92) * ss]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    img.alpha_composite(rounded_glow((W, H), box, 10 * ss, ICE, 2 * ss,
                                     [(2 * ss, 200), (5 * ss, 130), (12 * ss, 65), (20 * ss, 32)]))
    ImageDraw.Draw(img).rounded_rectangle(box, radius=10 * ss, outline=ICE + (255,), width=2 * ss)
    return img


def build_toast_mask(pad=40, ss=2):
    W, H = (350 + 2 * pad) * ss, (92 + 2 * pad) * ss
    box = [pad * ss, pad * ss, (pad + 350) * ss, (pad + 92) * ss]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle(box, radius=10 * ss, fill=(255, 255, 255, 255))
    return img


def build_orb_seat(armed):
    png = 168                        # shown at 84; gem body r=29 display
    W = png * SS
    c = W / 2
    scale = W / 84
    r = 29 * scale
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    body = ak.circle_poly(c, c, r)

    # interior: deep heart, faintly luminous limb
    img.alpha_composite(ak.clip(ak.radial_gradient((W, W), (c, c), r, [
        (0.0, SURF_DEEP + (230,)),
        (0.62, pal.shade("indigo", 18) + (228,)),
        (0.88, SURF_LIT + (215,)),
        (1.0, SURF_HI + (190,)),
    ]), ak.poly_mask((W, W), body)))
    img.alpha_composite(ak.nebula((W, W), body, [
        (NEB1, 60), (NEB2, 48), (NEB3, 40),
    ], seed_shift=11 if armed else 2))
    img.alpha_composite(ak.star_specks((W, W), body, 4, seed=21 if armed else 6, ss=SS))

    # inner facet table - a soft hexagon ghost inside the gem
    hexa = [(c + r * 0.58 * math.cos(math.pi / 3 * k - math.pi / 2),
             c + r * 0.58 * math.sin(math.pi / 3 * k - math.pi / 2)) for k in range(6)]
    d = ImageDraw.Draw(img)
    d.line(hexa + [hexa[0]], fill=SHEEN + (70,), width=SS, joint="curve")

    # rim - subtle on idle (the QML accent ring sits right on top), bright when armed
    if armed:
        img.alpha_composite(ak.ring_glow((W, W), (c, c), r, GLOW_BLUE, int(1.5 * scale),
                                         [(1.5 * scale, 170), (5 * scale, 100), (12 * scale, 55)]))
        d = ImageDraw.Draw(img)
        d.ellipse([c - r, c - r, c + r, c + r], outline=ICE + (230,),
                  width=max(1, int(1.0 * scale)))
        img.alpha_composite(ak.point_flare((W, W), (c, c - r), 6 * scale, ICE, 140))
    else:
        img.alpha_composite(ak.ring_glow((W, W), (c, c), r, RIM_IDLE, int(1.2 * scale),
                                         [(2 * scale, 70), (6 * scale, 38)]))
        d = ImageDraw.Draw(img)
        d.ellipse([c - r, c - r, c + r, c + r], outline=RIM_IDLE_HI + (110,),
                  width=max(1, int(0.7 * scale)))

    # crown light: small specular arc upper-left inside the rim
    d.arc([c - r * 0.82, c - r * 0.82, c + r * 0.82, c + r * 0.82], 195, 250,
          fill=ICE_SOFT + (120 if armed else 80,), width=max(1, int(0.9 * scale)))
    return img


def rounded_glow(size, box, rad, color, width, blur_radii):
    """blur-stack glow for a rounded-rectangle outline (artkit ring_glow kin)."""
    from PIL import ImageFilter, ImageChops
    acc = Image.new("RGBA", size, (0, 0, 0, 0))
    for r, alpha in blur_radii:
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).rounded_rectangle(box, radius=rad,
                                                outline=color + (alpha,), width=width)
        acc = ImageChops.add(acc, layer.filter(ImageFilter.GaussianBlur(r)))
    return acc


def build_house_seat(selected):
    png = 152                        # shown at 76; tile body 46x46, radius 9
    W = png * SS
    scale = W / 76
    m = 15 * scale                   # glow margin
    box = [m, m, W - m, W - m]
    rad = 9 * scale
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    # interior: vertical crystal gradient + wisps, clipped to the rounded tile
    tile_mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(tile_mask).rounded_rectangle(box, radius=rad, fill=255)
    body_poly = [(m, m), (W - m, m), (W - m, W - m), (m, W - m)]
    img.alpha_composite(ak.clip(ak.vertical_gradient((W, W), body_poly, [
        (0.0, SURF_HI + (215,)),
        (0.30, pal.shade("indigo", 6) + (222,)),
        (0.72, pal.shade("indigo", 16) + (222,)),
        (1.0, SURF_LIT + (210,)),
    ]), tile_mask))
    img.alpha_composite(ak.clip(ak.nebula((W, W), body_poly, [
        (NEB1, 55), (NEB2, 42), (NEB3, 36),
    ], seed_shift=9 if selected else 4), tile_mask))
    img.alpha_composite(ak.clip(
        ak.star_specks((W, W), body_poly, 3, seed=14 if selected else 8, ss=SS), tile_mask))

    # rim: icy whisper idle, bright white when selected (gold stays procedural)
    if selected:
        img.alpha_composite(rounded_glow((W, W), box, rad, GLOW_BLUE,
                                         int(1.4 * scale),
                                         [(1.5 * scale, 160), (5 * scale, 95), (11 * scale, 50)]))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle(box, radius=rad, outline=ICE + (215,),
                            width=max(1, int(0.9 * scale)))
        img.alpha_composite(ak.point_flare((W, W), (W / 2, m), 5 * scale, ICE, 130))
    else:
        img.alpha_composite(rounded_glow((W, W), box, rad, RIM_IDLE,
                                         int(1.1 * scale),
                                         [(2 * scale, 60), (6 * scale, 32)]))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle(box, radius=rad, outline=RIM_IDLE_HI + (95,),
                            width=max(1, int(0.6 * scale)))
    return img


def build_panel_frame():
    png = 144                        # 1x nine-patch (BorderImage draws 1:1)
    W = png * SS
    inset = 2.5 * SS
    rad = 12 * SS
    box = [inset, inset, W - inset, W - inset]
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    # gold filament tracing the panel edge + soft glow + inner echo
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    from PIL import ImageFilter, ImageChops
    for r, a in [(1.2 * SS, 80), (4 * SS, 40)]:
        layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        ImageDraw.Draw(layer).rounded_rectangle(box, radius=rad,
                                                outline=GOLD + (a,), width=2 * SS)
        glow = ImageChops.add(glow, layer.filter(ImageFilter.GaussianBlur(r)))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box, radius=rad, outline=GOLD_HI + (230,), width=int(1.1 * SS))
    echo = [inset + 5 * SS] * 2 + [W - inset - 5 * SS] * 2
    d.rounded_rectangle(echo, radius=rad * 0.7, outline=GOLD + (75,), width=SS)

    # filigree corners: small spiral curl + gem stud (all four, rotated copies)
    corner = Image.new("RGBA", (48 * SS, 48 * SS), (0, 0, 0, 0))
    curl = ak.curl_points(26 * SS, 26 * SS, 8.5 * SS, 1.8 * SS,
                          turns=1.35, n=48, rot=math.radians(225))
    pts = [(9 * SS, 9 * SS), (15 * SS, 14 * SS), (19 * SS, 19 * SS)] + curl
    corner.alpha_composite(ak.glow_line((48 * SS, 48 * SS), pts, GOLD,
                                        int(2.4 * SS), [(1.2 * SS, 60), (4 * SS, 30)],
                                        closed=False))
    ImageDraw.Draw(corner).line(pts, fill=GOLD_SOFT + (220,), width=int(1.2 * SS),
                                joint="curve")
    dc = ImageDraw.Draw(corner)
    gx = gy = 8 * SS
    dc.polygon([(gx, gy - 3.4 * SS), (gx + 3.4 * SS, gy), (gx, gy + 3.4 * SS),
                (gx - 3.4 * SS, gy)], fill=ICE + (240,),
               outline=GOLD_HI + (255,), width=SS)
    corner.alpha_composite(ak.point_flare((48 * SS, 48 * SS), (gx, gy), 5 * SS,
                                          CYAN, 100))
    for rot, (px, py) in [(0, (0, 0)), (270, (W - 48 * SS, 0)),
                          (180, (W - 48 * SS, W - 48 * SS)), (90, (0, W - 48 * SS))]:
        img.alpha_composite(corner.rotate(rot), (px, py))
    return img


def build_popover_tail():
    # 48x26 canvas for a 32x16 wedge: 8px side + 10px top glow margin so the
    # apex flare and rim glow aren't clipped at the image edge. The base stays
    # flush with the bottom so the wedge still meets the card.
    pw, ph = 48, 26                  # 1x
    px, py = 8, 10                   # glow margins (left/right, top)
    W, H = pw * SS, ph * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tri = [(W / 2, (py + 1.5) * SS), (W - (px + 4) * SS, H), ((px + 4) * SS, H)]
    d = ImageDraw.Draw(img)
    d.polygon(tri, fill=SURF_DEEP + (240,))
    img.alpha_composite(ak.glow_line((W, H), [tri[2], tri[0], tri[1]], GOLD,
                                     int(1.6 * SS), [(1 * SS, 90), (3 * SS, 45)], closed=False))
    d = ImageDraw.Draw(img)
    d.line([tri[2], tri[0], tri[1]], fill=GOLD_HI + (235,), width=int(1.1 * SS),
           joint="curve")
    img.alpha_composite(ak.point_flare((W, H), (W / 2, (py + 2) * SS), 3 * SS, ICE, 130))
    return img


def build_vision_gem():
    png = 176                        # shown at 88; gem body ~62 + glow margin
    W = png * SS
    c = W / 2
    scale = W / 88
    R = 31 * scale
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    # octagonal diamond: cardinal points at R, diagonals pulled in
    outline = []
    for k in range(8):
        ang = math.pi / 4 * k - math.pi / 2
        r = R if k % 2 == 0 else R * 0.80
        outline.append((c + r * math.cos(ang), c + r * math.sin(ang)))
    table = [(c + (p[0] - c) * 0.45, c + (p[1] - c) * 0.45) for p in outline]

    # faint nebula caught inside, then the facet work
    img.alpha_composite(ak.nebula((W, W), outline, [
        (NEB1, 70), (NEB2, 55), (NEB3, 45),
    ], seed_shift=6))
    img.alpha_composite(ak.facet_gem((W, W), outline, table, light_deg=235,
                                     base=FACET_BASE, seed=17, ss=SS))

    # rim glow + sharp rim + flares at the cardinal points
    img.alpha_composite(ak.glow_line((W, W), outline, CYAN, int(2 * scale),
                                     [(1.5 * scale, 130), (5 * scale, 75), (11 * scale, 40)]))
    d = ImageDraw.Draw(img)
    d.line(outline + [outline[0]], fill=ICE_SOFT + (235,),
           width=max(1, int(1.0 * scale)), joint="curve")
    img.alpha_composite(ak.point_flare((W, W), outline[0], 7 * scale, ICE, 150))
    img.alpha_composite(ak.point_flare((W, W), outline[4], 5 * scale, ICE_SOFT, 110))
    return img


def build_toast_frame():
    png = 96                         # 1x nine-patch, slim cousin of panel-frame
    W = png * SS
    inset = 2 * SS
    rad = 10 * SS
    box = [inset, inset, W - inset, W - inset]
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    from PIL import ImageFilter, ImageChops
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(box, radius=rad,
                                            outline=GOLD + (60,), width=2 * SS)
    glow = ImageChops.add(glow, layer.filter(ImageFilter.GaussianBlur(2.5 * SS)))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box, radius=rad, outline=GOLD_SOFT + (170,), width=SS)
    for cx, cy in [(10 * SS, 10 * SS), (W - 10 * SS, 10 * SS),
                   (W - 10 * SS, W - 10 * SS), (10 * SS, W - 10 * SS)]:
        diamond_r = 2.6 * SS
        d.polygon([(cx, cy - diamond_r), (cx + diamond_r, cy), (cx, cy + diamond_r),
                   (cx - diamond_r, cy)], fill=GOLD_HI + (220,))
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


def build_bar_pedestal():
    """640x144 (shown 320x72) - the two gold compass arcs cradling the bar moon,
    now with the jewelry glow treatment + tiny flares at the arc tips."""
    pw, ph = 640, 144                  # png = display*2
    W, H = pw * SS, ph * SS
    k = W / 320                        # display px → canvas px
    cx, cy = 160 * k, 30 * k
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def ebox(rx, ry): return [cx - rx * k, cy - ry * k, cx + rx * k, cy + ry * k]
    main = [(0.6 * SS, 150), (2.2 * SS, 70), (6 * SS, 32)]
    echo = [(0.6 * SS, 90), (2.5 * SS, 40)]
    for start, sweep in [(16, 52), (112, 52)]:
        img.alpha_composite(_arc_glow((W, H), ebox(140, 27), start, sweep, GOLD, max(2, SS), main))
        # flares at the arc tips
        for ang in (start, start + sweep):
            a = math.radians(ang)
            img.alpha_composite(ak.point_flare((W, H), (cx + 140 * k * math.cos(a), cy + 27 * k * math.sin(a)),
                                               3.5 * SS, GOLD_PALE, 110))
    for start, sweep in [(22, 40), (118, 40)]:
        img.alpha_composite(_arc_glow((W, H), ebox(110, 20), start, sweep, GOLD, max(2, SS), echo))
    return img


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


def build_osd_ring():
    """104x104 (shown 52) - the OSD medallion's base gauge ring with a soft
    inner bloom; the accent progress sweep stays procedural on top."""
    pw = 104
    W = pw * SS
    c = W / 2
    k = W / 52
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    img.alpha_composite(ak.ring_glow((W, W), (c, c), 24 * k, CRYSTAL, max(2, SS),
                                     [(0.5 * SS, 90), (1.8 * SS, 45), (4 * SS, 22)]))
    img.alpha_composite(ak.point_flare((W, W), (c, c), 20 * k, DEEP_BLUE, 26))
    return img


def build_astrolabe_ticks():
    """1032x1032 (shown 516) - the rotating 72-tick clock ring as one baked
    image (replaces 72 per-frame Rectangle transforms); majors every 30°."""
    pw = 1032
    W = pw * SS
    k = W / 516
    c = W / 2
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    from PIL import ImageChops, ImageFilter
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(72):
        major = i % 6 == 0
        a = math.radians(i * 5 - 90)
        r0 = 258 * k
        r1 = (258 - (7 if major else 3)) * k
        col = GOLD + ((150 if major else 80),)
        d.line([(c + r0 * math.cos(a), c + r0 * math.sin(a)),
                (c + r1 * math.cos(a), c + r1 * math.sin(a))], fill=col, width=max(2, SS))
    img = ImageChops.add(img, layer)
    img = ImageChops.add(img, layer.filter(ImageFilter.GaussianBlur(1.2 * SS)).point(lambda p: p * 0.5))
    return img


ak.save(build_orb_seat(False), OUT / "orb-seat.png", SS)
ak.save(build_orb_seat(True), OUT / "orb-seat-armed.png", SS)
ak.save(build_house_seat(False), OUT / "house-seat.png", SS)
ak.save(build_house_seat(True), OUT / "house-seat-selected.png", SS)
ak.save(build_panel_frame(), OUT / "panel-frame.png", SS)
ak.save(build_popover_tail(), OUT / "popover-tail.png", SS)
ak.save(build_vision_gem(), OUT / "vision-gem.png", SS)
ak.save(build_toast_frame(), OUT / "toast-frame.png", SS)
ak.save(build_stardust_spark(), OUT / "stardust-spark.png", SS)
ak.save(build_bar_pedestal(), OUT / "bar-pedestal.png", SS)
ak.save(build_disc_guides(78, True), OUT / "console-guides.png", SS)
ak.save(build_disc_guides(94, False), OUT / "meteore-guides.png", SS)
ak.save(build_osd_ring(), OUT / "osd-ring.png", SS)
ak.save(build_astrolabe_ticks(), OUT / "astrolabe-ticks.png", SS)
# card-life rim/mask companions (alpha-only inputs for shaders/card-life.frag)
ak.save(build_ring_rim(700, 258, 2), OUT / "disc-rim.png", 2)
ak.save(build_ring_mask(700, 252, 2), OUT / "disc-mask.png", 2)
ak.save(build_ring_rim(168, 29, SS), OUT / "orb-rim.png", SS)
ak.save(build_ring_mask(168, 27, SS), OUT / "orb-mask.png", SS)
ak.save(build_shard_rim(), OUT / "shard-rim.png", SS)
ak.save(build_shard_mask(), OUT / "shard-mask.png", SS)
ak.save(build_toast_rim(), OUT / "toast-rim.png", 2)
ak.save(build_toast_mask(), OUT / "toast-mask.png", 2)
