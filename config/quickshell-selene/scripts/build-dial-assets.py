#!/usr/bin/env python3
"""build-dial-assets.py - the engraved sun glyph of the launcher (assets/ui/).

  glyph-sun.png   160 (80 display)   engraved sun, disc r=14, rays r=24.

A square 2x asset; all radii below are DISPLAY px. Technique: crisp linework at
SS=4 (ImageDraw has no antialiasing), LANCZOS down to the 2x canvas, then bloom
at canvas resolution (premultiplied gaussian stack) so the glow costs almost
nothing.

Run: python3 scripts/build-dial-assets.py && python3 scripts/check-dial-assets.py
"""
import math
import os
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter
import artkit as ak
from palette import load_palette

SS = 4
_OUT_OVERRIDE = os.environ.get("SELENE_ASSET_OUT")
OUT = (Path(_OUT_OVERRIDE) / "ui") if _OUT_OVERRIDE else (Path(__file__).resolve().parent.parent / "assets" / "ui")
OUT.mkdir(parents=True, exist_ok=True)

# ── palette roles ──────────────────────────────────────────────────────────
pal = load_palette()
GOLD      = pal.gold
GOLD_HI   = pal.tint("gold", 14)
GOLD_PALE = pal.tint("gold", 46)                     # hot highlights / sun core
DEEP      = pal.deepgold                             # engraving shadow line
DEEP_DARK = pal.shade("deepgold", 38)                # cut shadow inside gold

TAU = 2 * math.pi


# ── canvas: display-unit polar drawing on a supersampled image ────────────
class Canvas:
    """px = 2x asset pixels. Everything is addressed in display px from the
    centre; k converts to supersampled px. NOTE ImageDraw REPLACES pixels
    (no blending) - draw bottom-up, use blend() for true translucency."""

    def __init__(self, px):
        self.px = px
        self.W = px * SS
        self.k = 2 * SS
        self.c = self.W / 2
        self.img = Image.new("RGBA", (self.W, self.W), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def P(self, r, ang, t=0.0):
        """point at radius r, angle ang, shifted t along the tangent (clockwise)."""
        ca, sa = math.cos(ang), math.sin(ang)
        return (self.c + self.k * (r * ca - t * sa), self.c + self.k * (r * sa + t * ca))

    def w(self, w):
        return max(1, int(round(w * self.k)))

    def ring(self, r, w, col, a=255):
        ww = self.w(w)
        R = r * self.k + ww / 2
        self.d.ellipse([self.c - R, self.c - R, self.c + R, self.c + R], outline=col + (a,), width=ww)

    def path(self, pts, w, col, a=255):
        self.d.line(pts, fill=col + (a,), width=self.w(w), joint="curve")

    def dot(self, p, r, col, a=255):
        R = r * self.k
        self.d.ellipse([p[0] - R, p[1] - R, p[0] + R, p[1] + R], fill=col + (a,))

    def poly(self, pts, col, a=255):
        self.d.polygon(pts, fill=col + (a,))

    def blend(self, layer):
        self.img.alpha_composite(layer)
        self.d = ImageDraw.Draw(self.img)

    def finish(self):
        return self.img.resize((self.px, self.px), Image.LANCZOS)


def kite(cv, ang, r_in, r_mid, r_out, half, col, a=255, t=0.0):
    cv.poly([cv.P(r_in, ang, t), cv.P(r_mid, ang, t + half),
             cv.P(r_out, ang, t), cv.P(r_mid, ang, t - half)], col, a)


def qbez(p0, p1, p2, n=20):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])
            for t in (i / n for i in range(n + 1))]


# ── bloom: glow grown from the linework itself, at canvas resolution ──────
def _gain(img, g):
    return img.point(lambda v: min(255, int(v * g)))


def bloom(img, passes):
    """premultiplied gaussian stack under the crisp art. passes: [(radius, gain)]."""
    pm = img.convert("RGBa")
    acc = Image.new("RGBa", img.size, (0, 0, 0, 0))
    for radius, gain in passes:
        acc = ImageChops.add(acc, _gain(pm.filter(ImageFilter.GaussianBlur(radius)), gain))
    out = acc.convert("RGBA")
    out.alpha_composite(img)
    return out


# ── glyphs ────────────────────────────────────────────────────────────────
def build_sun():
    cv = Canvas(160)
    W, k, c = cv.W, cv.k, cv.c
    # warm halo, fading out well inside the canvas edge
    cv.blend(ak.radial_gradient((W, W), (c, c), 36 * k, [
        (0.0, GOLD_PALE + (150,)), (0.40, GOLD_HI + (120,)), (0.60, GOLD + (58,)),
        (0.82, DEEP + (18,)), (1.0, DEEP + (0,))]))

    # rays: eight lances and eight flames, each with a dark shoulder and a pale spine
    for i in range(16):
        th = TAU * i / 16 - math.pi / 2
        if i % 2 == 0:
            kite(cv, th, 13.0, 16.8, 25.0, 2.9, DEEP_DARK, 235)
            kite(cv, th, 13.0, 16.8, 24.2, 2.2, GOLD_HI)
            kite(cv, th, 14.0, 16.8, 21.5, 0.75, GOLD_PALE)
        else:
            pts_l, pts_r = [], []
            for j in range(13):                     # a flame: S-curved, tapering
                t = j / 12
                r = 14.5 + 6.6 * t
                sway = 1.0 * math.sin(t * math.pi * 1.5)
                hw = 1.9 * (1 - t) ** 0.85
                pts_l.append(cv.P(r, th, sway - hw)); pts_r.append(cv.P(r, th, sway + hw))
            cv.poly(pts_l + pts_r[::-1], GOLD, 250)
    for i in range(16):                             # pearls in the notches
        th = TAU * (i + 0.5) / 16 - math.pi / 2
        cv.dot(cv.P(17.3, th), 0.55, GOLD_PALE, 240)

    # disc: molten centre, engraved collar, rosette
    cv.dot((c, c), 15.0, DEEP_DARK, 240)
    cv.blend(ak.radial_gradient((W, W), (c, c), 14.3 * k, [
        (0.0, pal.tint("gold", 72) + (255,)), (0.42, GOLD_PALE + (255,)),
        (0.78, GOLD_HI + (255,)), (1.0, GOLD + (255,))]))
    cv.ring(14.0, 0.7, GOLD_PALE, 255)
    cv.ring(11.4, 0.5, DEEP_DARK, 255)
    for i in range(24):
        th = TAU * i / 24
        cv.dot(cv.P(12.75, th), 0.42, DEEP, 255)
    for i in range(8):                              # rosette petals cut into the face
        th = TAU * i / 8 - math.pi / 2
        petal = qbez(cv.P(2.2, th), cv.P(6.4, th, 2.6), cv.P(10.0, th)) + \
            qbez(cv.P(10.0, th), cv.P(6.4, th, -2.6), cv.P(2.2, th))
        cv.path(petal, 0.45, DEEP_DARK, 255)
        cv.dot(cv.P(8.2, th + TAU / 16), 0.42, DEEP, 255)
    cv.ring(2.1, 0.45, DEEP, 255)
    cv.dot((c, c), 1.0, pal.tint("gold", 85), 255)

    img = cv.finish()
    return bloom(img, [(1.5, 0.45), (4.0, 0.40)])


if __name__ == "__main__":
    path = OUT / "glyph-sun.png"
    build_sun().save(path, optimize=True)
    print(f"{path.name}: {path.stat().st_size // 1024} KB")
