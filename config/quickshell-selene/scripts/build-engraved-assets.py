#!/usr/bin/env python3
"""build-engraved-assets.py - the engraved ornament set (assets/ui/engraved/).

Direction A of the 2026-12-05 ornament rework (spec: docs/dev/superpowers/specs/
2026-12-05-engraved-ornaments-design.md): hairline double rules, tick scales,
four-point star glints - the launcher dial's language
carried to every panel.

Gold pieces are baked as TONE maps (RGB = grey tone, A = coverage). Tone 40 cut
shadow, 110 deep, 170 gold body, 215 highlight, 255 pale crown. The runtime shader
(shaders/engrave-tint.frag) maps tone -> Theme golds, so the set follows the accent
colour live; the files are palette-independent and always load from the bundle.
Star pieces (glint-*) are cold colour and never tinted.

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


# ── 2. star glint (colour, 2x) ──────────────────────────────────────────────
def glint_piece(size, name):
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
    spikes(S * 2.6, 0.12, -math.pi / 4, 200)
    d.ellipse([c - S * 1.1, c - S * 1.1, c + S * 1.1, c + S * 1.1], fill=(255, 255, 255, 255))
    im = im.resize((S * 2, S * 2), Image.LANCZOS)
    # cold halo
    halo = Image.new("RGBA", im.size, pal.starlight + (0,))
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).ellipse([S - S * 0.35, S - S * 0.35, S + S * 0.35, S + S * 0.35], fill=150)
    halo.putalpha(m.filter(ImageFilter.GaussianBlur(S * 0.22)))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0)); out.alpha_composite(halo); out.alpha_composite(bloom(im, ((1.5, 0.6), (4, 0.3))))
    return save(out, name)


# ── 3. title cartouche (1x horizontal nine-patch 120x34, borders 44) ────────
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


if __name__ == "__main__":
    for r in (10, 12, 18): panel_frame(r)          # match the host panel's corner radius
    cartouche()
    glint_piece(12, "glint-12"); glint_piece(8, "glint-8")
    print("pieces ok")
