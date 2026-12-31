#!/usr/bin/env python3
"""build-engraved-assets.py - the engraved ornament set (assets/ui/engraved/).

Hairline double rules and four-point star glints - the launcher dial's language
carried to the panels.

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

T_SHADOW, T_GOLD, T_HI, T_PALE = 40, 170, 215, 255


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


def bloom(img, passes):
    pm = img.convert("RGBa")
    acc = Image.new("RGBa", img.size, (0, 0, 0, 0))
    for r, g in passes:
        b = pm.filter(ImageFilter.GaussianBlur(r))  # radius in target px
        acc = ImageChops.add(acc, b.point(lambda v, g=g: min(255, int(v * g))))
    out = acc.convert("RGBA")
    out.alpha_composite(img)
    return out


def save(img, name):
    img.save(os.path.join(OUT, name + ".png"))
    return img


# ── 1. star glint (colour, 2x) ──────────────────────────────────────────────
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


# ── 2. title cartouche (1x horizontal nine-patch 120x34, borders 44) ────────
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
    cartouche()
    glint_piece(8, "glint-8")
    print("pieces ok")
