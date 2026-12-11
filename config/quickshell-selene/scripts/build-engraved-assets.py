#!/usr/bin/env python3
"""build-engraved-assets.py - the engraved ornament set (assets/ui/engraved/).

Direction A of the 2026-12-05 ornament rework (spec: docs/dev/superpowers/specs/
2026-12-05-engraved-ornaments-design.md): hairline double rules, tick scales,
four-point star glints, moon-phase marks, mini dials - the launcher dial's language
carried to every panel, toast, popover and the bar.

Gold pieces are baked as TONE maps (RGB = grey tone, A = coverage). Tone 40 cut
shadow, 110 deep, 170 gold body, 215 highlight, 255 pale crown. The runtime shader
(shaders/engrave-tint.frag) maps tone -> Theme golds, so the set follows the accent
colour live; the files are palette-independent and always load from the bundle.
Star pieces (glint-*, moon-*) are cold colour and never tinted.

Linework drawn at SS x then LANCZOS to target, bloom at target resolution.
Run: python3 scripts/build-engraved-assets.py && python3 scripts/check-engraved-assets.py
"""
import math, os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops
from palette import load_palette

_OUT_OVERRIDE = os.environ.get("SELENE_ASSET_OUT")
OUT = str((Path(_OUT_OVERRIDE) / "ui" / "engraved") if _OUT_OVERRIDE else
          (Path(__file__).resolve().parent.parent / "assets" / "ui" / "engraved"))
os.makedirs(OUT, exist_ok=True)
pal = load_palette()
TAU = 2 * math.pi

T_SHADOW, T_DEEP, T_GOLD, T_HI, T_PALE = 40, 110, 170, 215, 255


# ── drawing surface (display units, supersampled) ───────────────────────────
class Cv:
    def __init__(self, w, h, scale=1, ss=8):
        self.scale, self.ss = scale, ss
        self.k = scale * ss
        self.img = Image.new("RGBA", (int(w * self.k), int(h * self.k)), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.w, self.h = w, h

    def P(self, x, y): return (x * self.k, y * self.k)
    def W(self, w): return max(1, int(round(w * self.k)))
    def col(self, tone, a): return (tone, tone, tone, int(a))

    def line(self, pts, w, tone, a=255):
        self.d.line([self.P(*p) for p in pts], fill=self.col(tone, a), width=self.W(w), joint="curve")
    def dot(self, x, y, r, tone, a=255):
        R = r * self.k; X, Y = self.P(x, y)
        self.d.ellipse([X - R, Y - R, X + R, Y + R], fill=self.col(tone, a))
    def poly(self, pts, tone, a=255):
        self.d.polygon([self.P(*p) for p in pts], fill=self.col(tone, a))
    def arc(self, cx, cy, r, a0, a1, w, tone, a=255):
        n = max(8, int(abs(a1 - a0) * r))
        self.line([(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)], w, tone, a)
    def ring(self, cx, cy, r, w, tone, a=255):
        self.arc(cx, cy, r, 0, TAU, w, tone, a)
    def finish(self):
        return self.img.resize((int(self.w * self.scale), int(self.h * self.scale)), Image.LANCZOS)


def engraved(cv, pts, w, a=255):
    """a rule with depth: cut shadow shoulders, gold body, pale crown."""
    cv.line(pts, w * 2.2, T_SHADOW, min(a, 200))
    cv.line(pts, w, T_GOLD, a)
    cv.line(pts, w * 0.34, T_PALE, int(a * 0.85))


def hair(cv, pts, w, a=200, tone=T_GOLD):
    cv.line(pts, w, tone, a)


def kite(cv, cx, cy, ang, l_in, l_out, half, tone, a=255):
    ux, uy = math.cos(ang), math.sin(ang)
    px, py = -uy, ux
    cv.poly([(cx - ux * l_in, cy - uy * l_in), (cx + px * half, cy + py * half),
             (cx + ux * l_out, cy + uy * l_out), (cx - px * half, cy - py * half)], tone, a)


def bloom(img, passes=((1.2, 0.55), (3.5, 0.35), (8, 0.18))):
    pm = img.convert("RGBa")
    acc = Image.new("RGBa", img.size, (0, 0, 0, 0))
    for r, g in passes:
        b = pm.filter(ImageFilter.GaussianBlur(r))  # radius in target px
        acc = ImageChops.add(acc, b.point(lambda v, g=g: min(255, int(v * g))))
    out = acc.convert("RGBA")
    out.alpha_composite(img)
    return out


def rrect_path(x0, y0, x1, y1, r, n=10):
    """closed rounded-rect polyline (display units)."""
    pts = []
    for cx, cy, a0 in ((x1 - r, y0 + r, -math.pi / 2), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, math.pi / 2), (x0 + r, y0 + r, math.pi)):
        for i in range(n + 1):
            a = a0 + (math.pi / 2) * i / n
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    pts.append(pts[0])
    return pts


def save(img, name):
    img.save(os.path.join(OUT, name + ".png"))
    return img


# ── 1. panel frame nine-patch (1x) ──────────────────────────────────────────
# source 132x132: margin 6 outside the panel edge (for bloom + finials),
# panel radius 14, corner regions 46 (= border), edge tile 40 with 5 notches.
PF_M, PF_R, PF_B, PF_T = 6, 14, 46, 40
def panel_frame(PF_R=PF_R):
    S = PF_B * 2 + PF_T
    cv = Cv(S, S, 1, 8)
    e0, e1 = PF_M + 0.5, S - PF_M - 0.5           # outer rule centre
    i0, i1 = PF_M + 5.5, S - PF_M - 5.5           # inner hairline
    # tick notches between the rules, on the edge tiles only
    for side in range(4):
        for j in range(5):
            t = PF_B + 4 + 8 * j
            L = 3.4 if j == 2 else 1.8
            w = 0.7 if j == 2 else 0.5
            a = 220 if j == 2 else 150
            if side == 0: hair(cv, [(t, e0 + 0.8), (t, e0 + 0.8 + L)], w, a)
            if side == 1: hair(cv, [(t, e1 - 0.8), (t, e1 - 0.8 - L)], w, a)
            if side == 2: hair(cv, [(e0 + 0.8, t), (e0 + 0.8 + L, t)], w, a)
            if side == 3: hair(cv, [(e1 - 0.8, t), (e1 - 0.8 - L, t)], w, a)
    hair(cv, rrect_path(i0, i0, i1, i1, PF_R - 5), 0.45, 150)
    engraved(cv, rrect_path(e0, e0, e1, e1, PF_R), 1.05)
    # corner furniture: diagonal kite finial outside, pearl on the inner rule,
    # and an inner L-bracket with terminal pearls (instrument-plate look)
    for (cx, cy, sx, sy) in ((e0, e0, 1, 1), (e1, e0, -1, 1), (e0, e1, 1, -1), (e1, e1, -1, -1)):
        # point on the outer rule's corner arc at 45°
        ox = cx + sx * (PF_R - PF_R / math.sqrt(2)); oy = cy + sy * (PF_R - PF_R / math.sqrt(2))
        ang = math.atan2(-sy, -sx)
        ix = cx + sx * 5 + sx * (PF_R - 5 - (PF_R - 5) / math.sqrt(2)); iy = cy + sy * 5 + sy * (PF_R - 5 - (PF_R - 5) / math.sqrt(2))
        cv.dot(ix, iy, 0.9, T_PALE)
        bx, by = cx + sx * 11, cy + sy * 11
        hair(cv, [(bx + sx * 16, by), (bx, by), (bx, by + sy * 16)], 0.5, 170)
        cv.dot(bx + sx * 16, by, 0.7, T_HI); cv.dot(bx, by + sy * 16, 0.7, T_HI)
        cv.dot(bx, by, 0.55, T_PALE)
    return save(bloom(cv.finish()), f"panel-frame-{PF_R}")


# ── 2. small frame nine-patch (toasts, popovers, cards) ─────────────────────
SF_M, SF_R, SF_B, SF_T = 5, 12, 30, 16
def small_frame(SF_R=SF_R):
    S = SF_B * 2 + SF_T
    cv = Cv(S, S, 1, 8)
    e0, e1 = SF_M + 0.5, S - SF_M - 0.5
    i0, i1 = SF_M + 3.5, S - SF_M - 3.5
    hair(cv, rrect_path(i0, i0, i1, i1, SF_R - 3), 0.4, 110)
    engraved(cv, rrect_path(e0, e0, e1, e1, SF_R), 0.9)
    for (cx, cy, sx, sy) in ((e0, e0, 1, 1), (e1, e0, -1, 1), (e0, e1, 1, -1), (e1, e1, -1, -1)):
        ox = cx + sx * (SF_R - SF_R / math.sqrt(2)); oy = cy + sy * (SF_R - SF_R / math.sqrt(2))
        cv.dot(ox - sx * 0.2, oy - sy * 0.2, 0.75, T_PALE)
    return save(bloom(cv.finish(), ((1.0, 0.5), (3, 0.3), (7, 0.14))), f"small-frame-{SF_R}")


# ── 3. star glint (colour, 2x) ──────────────────────────────────────────────
def glint_piece(size, name, minor=True):
    S = size
    im = Image.new("RGBA", (S * 16, S * 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = S * 8
    core = pal.tint("starlight", 70)
    def spikes(L, hw_k, rot, a):
        for i in range(4):
            th = rot + i * math.pi / 2
            ux, uy = math.cos(th), math.sin(th)
            Ld = L * (1.0 if i % 2 == 0 else 0.78)
            hw = L * hw_k
            d.polygon([(c - uy * hw, c + ux * hw), (c + uy * hw, c - ux * hw), (c + ux * Ld, c + uy * Ld)], fill=core + (a,))
    spikes(S * 7.2, 0.085, -math.pi / 2, 255)
    if minor: spikes(S * 2.6, 0.12, -math.pi / 4, 200)
    d.ellipse([c - S * 1.1, c - S * 1.1, c + S * 1.1, c + S * 1.1], fill=(255, 255, 255, 255))
    im = im.resize((S * 2, S * 2), Image.LANCZOS)
    # cold halo
    halo = Image.new("RGBA", im.size, pal.starlight + (0,))
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).ellipse([S - S * 0.35, S - S * 0.35, S + S * 0.35, S + S * 0.35], fill=150)
    halo.putalpha(m.filter(ImageFilter.GaussianBlur(S * 0.22)))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0)); out.alpha_composite(halo); out.alpha_composite(bloom(im, ((1.5, 0.6), (4, 0.3))))
    return save(out, name)


# ── 4. moon phase discs (colour, 2x), 8 phases ──────────────────────────────
def moon_phase(phase_i, size=22):
    """phase_i 0..7: new, waxing crescent, first quarter, gibbous, full, ..."""
    S = size * 2; ss = 8
    W = S * ss
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    c = W / 2; r = W * 0.36
    lit = pal.mix("moonstone", "starlight", 30)
    dark = pal.mix("void", "midnight", 60)
    earth = pal.mix("midnight", "starlight", 12)
    d = ImageDraw.Draw(im)
    d.ellipse([c - r, c - r, c + r, c + r], fill=earth + (255,))
    # terminator: lit = right half (waxing) ∪/∖ ellipse of half-width |k|
    f = phase_i / 8.0                      # 0 new .. 0.5 full .. 1 new
    illum = (1 - math.cos(f * TAU)) / 2    # 0..1
    mask = Image.new("L", (W, W), 0); md = ImageDraw.Draw(mask)
    waxing = f <= 0.5
    if illum > 0.02:
        half_box = [c, c - r, c + r, c + r] if waxing else [c - r, c - r, c, c + r]
        md.rectangle(half_box, fill=255)
        md.pieslice([c - r, c - r, c + r, c + r], -90 if waxing else 90, 90 if waxing else 270, fill=255)
        k = abs(1 - 2 * illum) * r
        if illum < 0.5:   # crescent: subtract ellipse on lit side
            md.ellipse([c - k, c - r, c + k, c + r], fill=0)
            md.rectangle([c - r, c - r, c, c + r] if waxing else [c, c - r, c + r, c + r], fill=0)
        else:             # gibbous: add ellipse on dark side
            md.ellipse([c - k, c - r, c + k, c + r], fill=255)
        circ = Image.new("L", (W, W), 0); ImageDraw.Draw(circ).ellipse([c - r, c - r, c + r, c + r], fill=255)
        mask = ImageChops.multiply(mask, circ)
        litim = Image.new("RGBA", (W, W), lit + (255,))
        # soft terminator
        mask = mask.filter(ImageFilter.GaussianBlur(W * 0.012))
        im.paste(litim, (0, 0), mask)
    # maria (faint)
    limb = Image.new("L", (W, W), 0)
    ImageDraw.Draw(limb).ellipse([c - r, c - r, c + r, c + r], outline=90, width=int(r * 0.22))
    limb = limb.filter(ImageFilter.GaussianBlur(r * 0.12))
    circ = Image.new("L", (W, W), 0); ImageDraw.Draw(circ).ellipse([c - r, c - r, c + r, c + r], fill=255)
    shade = Image.new("RGBA", (W, W), dark + (0,)); shade.putalpha(ImageChops.multiply(limb, circ))
    im.alpha_composite(shade)
    im = im.resize((S, S), Image.LANCZOS)
    # glow by illumination
    out = bloom(im, ((2, 0.25 * illum + 0.03), (6, 0.2 * illum)))
    return save(out, f"moon-{phase_i}")


# ── 5. engraved well ring (gold tone, 2x) — moon/workspace bezel, mini dial ─
def well_ring(size, name, ticks=0, cardinal=False):
    cv = Cv(size, size, 2, 6)
    c = size / 2
    R = size / 2 - 2.5
    if ticks:
        for i in range(ticks):
            a = -math.pi / 2 + TAU * i / ticks
            big = cardinal and i % (ticks // 4) == 0
            mid = i % (ticks // 8 if ticks >= 8 else 1) == 0
            L = 3.0 if big else (1.9 if mid else 1.1)
            hair(cv, [(c + (R - 1.6) * math.cos(a), c + (R - 1.6) * math.sin(a)),
                      (c + (R - 1.6 - L) * math.cos(a), c + (R - 1.6 - L) * math.sin(a))], 0.5 if not big else 0.7, 200 if big or mid else 140)
        cv.ring(c, c, R - 1.6 - 3.6, 0.35, T_GOLD, 120)
    engraved(cv, [(c + R * math.cos(TAU * i / 160), c + R * math.sin(TAU * i / 160)) for i in range(161)], 0.85)
    if cardinal:
        for i in range(4):
            a = -math.pi / 2 + TAU * i / 4
            kite(cv, c + (R + 0.6) * math.cos(a), c + (R + 0.6) * math.sin(a), a, 0.6, 2.8, 1.0, T_HI)
    return save(bloom(cv.finish(), ((1.0, 0.5), (3, 0.28))), name)


# ── 6. divider rule (1x, horizontal nine-patch 200x16, borders 70) ─────────
def divider_rule():
    W, H = 200, 16
    cv = Cv(W, H, 1, 8)
    y = H / 2 - 0.5            # pixel centre: a crisp 1-px hairline, not two half rows
    # fade-in caps drawn as many short segments with rising alpha
    n = 70
    for i in range(n):
        a = 220 * (i / n) ** 1.6
        hair(cv, [(i, y), (i + 1.05, y)], 0.8, a, T_HI)
        hair(cv, [(W - i - 1.05, y), (W - i, y)], 0.8, a, T_HI)
    hair(cv, [(70, y), (130, y)], 0.8, 220, T_HI)
    for x in range(72, 130, 6):
        L = 2.4 if (x - 72) % 18 == 0 else 1.2
        hair(cv, [(x, y + 0.9), (x, y + 0.9 + L)], 0.45, 150)
    return save(bloom(cv.finish(), ((1.0, 0.4), (3, 0.22))), "divider-rule")


def divider_medallion():
    """centre jewel: engraved ring + three pearls each side; the moon phase sits in the well."""
    W, H = 96, 28
    cv = Cv(W, H, 2, 6)
    c, y = W / 2, H / 2
    for s in (-1, 1):
        for k, (dx, r) in enumerate(((15.5, 1.15), (20.5, 0.8), (24.5, 0.55))):
            cv.dot(c + s * dx, y, r, T_HI if k == 0 else T_GOLD, 255 - 50 * k)
        kite(cv, c + s * 12.2, y, 0 if s > 0 else math.pi, 0.4, 2.6, 0.9, T_HI)
    engraved(cv, [(c + 10 * math.cos(TAU * i / 120), y + 10 * math.sin(TAU * i / 120)) for i in range(121)], 0.8)
    cv.ring(c, y, 7.4, 0.35, T_GOLD, 130)
    return save(bloom(cv.finish(), ((1.0, 0.5), (3, 0.28))), "divider-medallion")


# ── 7. title cartouche (1x horizontal nine-patch 120x34, borders 44) ────────
def cartouche():
    W, H = 120, 40
    cv = Cv(W, H, 1, 8)
    y0, y1, ym = 5.5, H - 5.5, H / 2
    # outline: pointed ends with a step (lozenge), double rule top/bottom
    L = [(4, ym), (14, y0), (W - 14, y0), (W - 4, ym), (W - 14, y1), (14, y1), (4, ym)]
    Li = [(9.5, ym), (16.5, y0 + 3), (W - 16.5, y0 + 3), (W - 9.5, ym), (W - 16.5, y1 - 3), (16.5, y1 - 3), (9.5, ym)]
    hair(cv, Li, 0.4, 120)
    engraved(cv, L, 0.85)
    for s, x in ((1, 4), (-1, W - 4)):
        kite(cv, x, ym, math.pi if s > 0 else 0, 0.5, 3.4, 1.2, T_HI)
        cv.dot(x + s * 18, y0 + 3, 0.6, T_HI); cv.dot(x + s * 18, y1 - 3, 0.6, T_HI)
    return save(bloom(cv.finish(), ((1.0, 0.5), (3, 0.25))), "cartouche")


# ── 8. bar rule tile (1x, 48x8) & clock scale (2x, 220x14 per side) ─────────
def bar_rule():
    W, H = 48, 8
    cv = Cv(W, H, 1, 8)
    y = H - 0.5                # pixel centre of the bottom row
    hair(cv, [(0, y), (W, y)], 0.75, 200, T_HI)
    for j, x in enumerate(range(0, W, 12)):
        L = 2.6 if j == 0 else 1.3
        hair(cv, [(x + 0.5, y - 0.4), (x + 0.5, y - 0.4 - L)], 0.45, 150 if j else 190)
    return save(cv.finish(), "bar-rule")


def clock_scale():
    W, H = 220, 14
    cv = Cv(W, H, 2, 6)
    y = H - 1
    for i in range(0, 110):
        x = W - 2 - i * 2
        f = 1 - i / 110
        L = (5.5 if i % 10 == 0 else (3.2 if i % 5 == 0 else 1.6)) * (0.55 + 0.45 * f)
        hair(cv, [(x, y - 0.3), (x, y - 0.3 - L)], 0.42 if i % 5 else 0.6, 230 * f ** 0.8)
    for i in range(int(W)):
        hair(cv, [(i, y), (i + 1.05, y)], 0.7, 230 * (i / W) ** 1.4, T_HI)
    return save(bloom(cv.finish(), ((1.0, 0.4),)), "clock-scale")


# ── 9. toast hour scale (1x vertical tile 8x12) ─────────────────────────────
def toast_scale():
    W, H = 8, 12
    cv = Cv(W, H, 1, 8)
    hair(cv, [(1.0, 0.5), (4.0, 0.5)], 1.0, 175)      # 1 px tall on a pixel row: crisp
    hair(cv, [(1.0, 6.5), (2.6, 6.5)], 0.7, 120)
    return save(cv.finish(), "toast-scale")


if __name__ == "__main__":
    for r in (10, 12, 18): panel_frame(r)          # match the host panel's corner radius
    for r in (10, 12): small_frame(r)
    cartouche(); divider_rule(); divider_medallion()
    bar_rule(); clock_scale(); toast_scale()
    glint_piece(12, "glint-12"); glint_piece(8, "glint-8"); glint_piece(5, "glint-5", minor=False)
    for i in range(8): moon_phase(i)
    well_ring(30, "well-30"); well_ring(44, "dial-44", ticks=48, cardinal=True)
    well_ring(60, "dial-60", ticks=48, cardinal=True)
    print("pieces ok")
