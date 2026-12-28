#!/usr/bin/env python3
"""build-dial-assets.py - the launcher's "clock dial" opening (assets/ui/).

Three hollow engraved rings that counter-rotate and click into alignment, plus
the sun / moon glyphs that ride the outer orbit. Every layer is a square 2x
asset centred on its own ring/glyph centre; all radii below are DISPLAY px.

  dial-ring-outer.png   1160 (580 display)  24-hour ring. Main rim at r=258,
                        hairline at r=249, guilloche weave between them, hour
                        ticks inward (6 h spear / 3 h pin / 1 h tick), beaded
                        outer border, four diamond finials at the cardinals.
  dial-ring-middle.png   840 (420 display)  constellation band: starlight ring
                        at r=206 with a degree scale, six wandering star-chains
                        and gold micro-runes between them.
  dial-ring-inner.png    500 (250 display)  fine ring at r=110 carrying eight
                        moon-phase medallions (new -> full -> new, clockwise).
  glyph-sun.png          160 (80 display)   engraved sun, disc r=14, rays r=24.
  glyph-moon.png         192 (96 display)   the great moon: cold crescent r=16
                        with maria, earthshine and a companion star.
  glyph-moon-small.png    96 (48 display)   companion moon, r=8, fainter.

Rotation-safe: the rings spin independently, so nothing carries a baked light
direction - every bevel is symmetric about its own radial axis and every glow
is a bloom of the linework itself. Technique: crisp linework at SS=4 (ImageDraw
has no antialiasing), LANCZOS down to the 2x canvas, then bloom at canvas
resolution (premultiplied gaussian stack) so the glow costs almost nothing.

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
STAR      = pal.starlight
ICE       = pal.tint("starlight", 68)                # near-white star cores
MOON      = pal.moonstone
MOON_COLD = pal.mix("moonstone", "starlight", 38)    # lit lunar surface
MARE      = pal.mix(pal.mix("starlight", "crystal", 35), "midnight", 42)  # maria
SHADOW    = pal.mix("void", "midnight", 50)          # medallion wells
EARTH     = pal.mix("midnight", "starlight", 26)     # earthshine on the dark limb
COOL_GOLD = pal.mix("gold", "starlight", 45)         # gold seen by moonlight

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

    def XY(self, x, y):
        return (self.c + self.k * x, self.c + self.k * y)

    def w(self, w):
        return max(1, int(round(w * self.k)))

    def ring(self, r, w, col, a=255):
        ww = self.w(w)
        R = r * self.k + ww / 2
        self.d.ellipse([self.c - R, self.c - R, self.c + R, self.c + R], outline=col + (a,), width=ww)

    def arc(self, r, w, col, a, a0, a1):
        ww = self.w(w)
        R = r * self.k + ww / 2
        self.d.arc([self.c - R, self.c - R, self.c + R, self.c + R],
                   math.degrees(a0), math.degrees(a1), fill=col + (a,), width=ww)

    def seg(self, p0, p1, w, col, a=255):
        self.d.line([p0, p1], fill=col + (a,), width=self.w(w))

    def path(self, pts, w, col, a=255):
        self.d.line(pts, fill=col + (a,), width=self.w(w), joint="curve")

    def dot(self, p, r, col, a=255):
        R = r * self.k
        self.d.ellipse([p[0] - R, p[1] - R, p[0] + R, p[1] + R], fill=col + (a,))

    def circ(self, p, r, w, col, a=255):
        ww = self.w(w)
        R = r * self.k + ww / 2
        self.d.ellipse([p[0] - R, p[1] - R, p[0] + R, p[1] + R], outline=col + (a,), width=ww)

    def poly(self, pts, col, a=255):
        self.d.polygon(pts, fill=col + (a,))

    def blend(self, layer):
        self.img.alpha_composite(layer)
        self.d = ImageDraw.Draw(self.img)

    def finish(self):
        return self.img.resize((self.px, self.px), Image.LANCZOS)


def engraved_ring(cv, r, w, hi=None, body=None, a=255):
    """a rim with depth: dark shoulders either side of a bright crown."""
    cv.ring(r, w * 2.1, DEEP_DARK if body is None else body, min(a, 215))
    cv.ring(r, w, GOLD_HI if hi is None else hi, a)


def kite(cv, ang, r_in, r_mid, r_out, half, col, a=255, t=0.0):
    cv.poly([cv.P(r_in, ang, t), cv.P(r_mid, ang, t + half),
             cv.P(r_out, ang, t), cv.P(r_mid, ang, t - half)], col, a)


def glint(cv, p, ang, length, col, a=255, minor=0.0):
    """four tapered diffraction spikes aligned to the local radial frame."""
    for i in range(4):
        th = ang + i * math.pi / 2
        ux, uy = math.cos(th), math.sin(th)
        hw = length * 0.11 * cv.k
        L = length * cv.k * (1.0 if i % 2 == 0 else 0.72)
        cv.d.polygon([(p[0] - uy * hw, p[1] + ux * hw), (p[0] + uy * hw, p[1] - ux * hw),
                      (p[0] + ux * L, p[1] + uy * L)], fill=col + (a,))
    if minor:
        for i in range(4):
            th = ang + math.pi / 4 + i * math.pi / 2
            ux, uy = math.cos(th), math.sin(th)
            hw = minor * 0.13 * cv.k
            L = minor * cv.k
            cv.d.polygon([(p[0] - uy * hw, p[1] + ux * hw), (p[0] + uy * hw, p[1] - ux * hw),
                          (p[0] + ux * L, p[1] + uy * L)], fill=col + (a,))
    cv.dot(p, length * 0.24, col, a)


def qbez(p0, p1, p2, n=20):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])
            for t in (i / n for i in range(n + 1))]


# ── bloom: glow grown from the linework itself, at canvas resolution ──────
def _gain(img, g):
    return img.point(lambda v: min(255, int(v * g)))


def bloom(img, passes, tint=None):
    """premultiplied gaussian stack under the crisp art. passes: [(radius, gain)].
    tint: optional (r,g,b) to pull the glow toward (keeps a cold or warm cast)."""
    src = img
    if tint is not None:
        flat = Image.new("RGBA", img.size, tint + (0,))
        flat.putalpha(img.getchannel("A"))
        src = Image.blend(img, flat, 0.55)
    pm = src.convert("RGBa")
    acc = Image.new("RGBa", img.size, (0, 0, 0, 0))
    for radius, gain in passes:
        acc = ImageChops.add(acc, _gain(pm.filter(ImageFilter.GaussianBlur(radius)), gain))
    out = acc.convert("RGBA")
    out.alpha_composite(img)
    return out


def soft_ring(px, r, width, col, blur, alpha):
    """a blurred ring drawn straight at canvas resolution (r in display px)."""
    im = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    c = px / 2
    R = r * 2 + width
    ImageDraw.Draw(im).ellipse([c - R, c - R, c + R, c + R], outline=col + (alpha,), width=int(width * 2))
    return im.filter(ImageFilter.GaussianBlur(blur))


def edge_fade(img, r, blur):
    """feather alpha to zero just outside display radius r (canvas-edge safety)."""
    m = Image.new("L", img.size, 0)
    c = img.width / 2
    ImageDraw.Draw(m).ellipse([c - r * 2, c - r * 2, c + r * 2, c + r * 2], fill=255)
    return ak.clip(img, m.filter(ImageFilter.GaussianBlur(blur)))


def under(base, *glows):
    out = Image.new("RGBA", base.size, (0, 0, 0, 0))
    for g in glows:
        out.alpha_composite(g)
    out.alpha_composite(base)
    return out


# ── outer: the 24-hour ring ───────────────────────────────────────────────
RIM, HAIR = 258.0, 249.0


def build_outer():
    cv = Canvas(1160)
    rr = ak.rng(2407)
    hour = lambda h: -math.pi / 2 + TAU * h / 24

    # band body between hairline and rim: a faint gilt wash for the weave to sit in
    cv.ring((RIM + HAIR) / 2, RIM - HAIR, DEEP, 13)

    # guilloche: two counter-phased waves, 96 lobes (4 per hour), pearls in the eyes
    mid, amp, lobes = (RIM + HAIR) / 2, 2.7, 96
    for phase, col, a in ((0.0, GOLD, 215), (math.pi, GOLD, 215)):
        pts = []
        n = lobes * 14
        for i in range(n + 1):
            th = TAU * i / n
            pts.append(cv.P(mid + amp * math.sin(lobes / 2 * th + phase), th - math.pi / 2))
        cv.path(pts, 0.55, col, a)
    for i in range(lobes):
        th = -math.pi / 2 + TAU * (i + 0.5) / lobes
        cv.dot(cv.P(mid, th), 0.62, GOLD_PALE if i % 4 in (1, 2) else GOLD, 235)

    # outer border: hairline, pearl beading, faint echo
    cv.ring(RIM + 3.4, 0.5, GOLD, 170)
    for i in range(288):
        th = TAU * i / 288
        cv.dot(cv.P(RIM + 5.6, th), 0.5 if i % 12 else 0.85, GOLD_HI if i % 12 == 0 else GOLD, 225 if i % 12 == 0 else 165)
    cv.ring(RIM + 7.8, 0.4, DEEP, 120)

    # the rims
    engraved_ring(cv, RIM, 2.3)
    cv.ring(RIM, 0.55, GOLD_PALE, 255)             # crown highlight down the middle
    engraved_ring(cv, HAIR, 0.9, hi=GOLD)

    # minute track inside the hairline: quarter-hour notches + a broken guide arc
    for i in range(96):
        if i % 4:
            th = hour(i / 4)
            cv.seg(cv.P(HAIR - 0.6, th), cv.P(HAIR - (3.4 if i % 2 == 0 else 2.2), th), 0.5, GOLD, 150 if i % 2 == 0 else 110)
    gap = math.radians(1.5)
    for h in range(24):
        cv.arc(HAIR - 5.4, 0.42, GOLD, 120, hour(h) + gap, hour(h + 1) - gap)

    # hour ticks pointing inward
    for h in range(24):
        th = hour(h)
        if h % 6 == 0:                              # spear + lozenge + flanking pins
            kite(cv, th, 229.5, 244.5, HAIR + 0.5, 3.0, DEEP_DARK, 230)
            kite(cv, th, 231.0, 244.5, HAIR, 2.1, GOLD_HI)
            kite(cv, th, 233.5, 244.2, HAIR - 1.2, 0.7, GOLD_PALE)
            kite(cv, th, 222.0, 225.6, 229.2, 2.2, GOLD_HI)
            kite(cv, th, 223.6, 225.6, 227.6, 0.95, SHADOW, 255)
            cv.dot(cv.P(219.0, th), 0.8, GOLD_PALE, 240)
            for s in (-1, 1):
                cv.seg(cv.P(HAIR - 0.5, th, s * 5.2), cv.P(HAIR - 7.5, th, s * 4.6), 0.6, GOLD, 200)
                cv.dot(cv.P(HAIR - 9.0, th, s * 4.5), 0.75, GOLD_HI, 230)
        elif h % 3 == 0:                            # pin with a ringed head
            kite(cv, th, 236.5, 245.5, HAIR, 1.5, GOLD_HI)
            cv.circ(cv.P(233.6, th), 1.55, 0.6, GOLD_HI, 240)
            cv.dot(cv.P(233.6, th), 0.6, GOLD_PALE, 255)
        else:                                       # plain engraved tick + pearl
            cv.seg(cv.P(HAIR - 0.4, th), cv.P(241.2, th), 1.0, GOLD_HI, 245)
            cv.dot(cv.P(238.6, th), 0.7, GOLD, 215)

    # hour pips OUTSIDE the rim: small outward tufts so the border reads as a scale
    for h in range(24):
        th = hour(h)
        if h % 6 == 0:
            continue
        if h % 3 == 0:                              # diagonal studs riding the rim
            kite(cv, th, RIM - 4.6, RIM, RIM + 4.6, 3.9, DEEP_DARK, 235)
            kite(cv, th, RIM - 3.6, RIM, RIM + 3.6, 3.0, GOLD_HI)
            kite(cv, th, RIM - 1.5, RIM, RIM + 1.5, 1.25, ICE)
            kite(cv, th, RIM + 8.4, RIM + 10.4, RIM + 14.0, 1.3, GOLD_HI, 240)
            for s in (-1, 1):
                cv.dot(cv.P(RIM + 5.6, th, s * 3.6), 0.85, GOLD_HI, 235)
        else:
            cv.seg(cv.P(RIM + 8.2, th), cv.P(RIM + 10.6, th), 0.6, GOLD, 200)
            cv.dot(cv.P(RIM + 12.0, th), 0.6, GOLD, 190)

    # cardinal finials: a faceted lance outward, leaf sprays lying along the rim
    for q in range(4):
        th = hour(q * 6)
        for s in (-1, 1):
            # engraved leaf lying along the rim: outline, vein, a breath of gilt inside
            top = qbez(cv.P(RIM + 10.2, th, s * 5.5), cv.P(RIM + 10.0, th, s * 18.0), cv.P(RIM + 2.6, th, s * 32.0))
            bot = qbez(cv.P(RIM + 2.6, th, s * 32.0), cv.P(RIM + 5.0, th, s * 18.0), cv.P(RIM + 4.6, th, s * 5.5))
            cv.poly(top + bot, DEEP, 70)
            cv.path(bot, 0.5, GOLD, 235)
            cv.path(qbez(cv.P(RIM + 7.3, th, s * 6.5), cv.P(RIM + 7.6, th, s * 17.0), cv.P(RIM + 3.4, th, s * 28.5)),
                    0.42, GOLD, 200)
            cv.path(top, 0.8, GOLD_HI, 250)
            # a tendril springing from the lance shoulder, arriving tangent into its curl
            curl = []                                # log spiral in the finial's own frame
            for i in range(49):                     # (mirrored by s, so both sides match)
                u = i / 48
                rho = 0.45 * (2.5 / 0.45) ** u
                phi = math.pi / 2 - 1.3 * TAU * (1 - u)
                curl.append(cv.P(RIM + 13.4 + rho * math.sin(phi), th, s * (18.0 + rho * math.cos(phi))))
            tx, ty = curl[-1][0] - curl[-3][0], curl[-1][1] - curl[-3][1]
            tl = math.hypot(tx, ty) or 1.0
            ctrl = (curl[-1][0] + tx / tl * 6.5 * cv.k, curl[-1][1] + ty / tl * 6.5 * cv.k)
            cv.path(curl + qbez(curl[-1], ctrl, cv.P(RIM + 11.5, th, s * 4.4))[1:], 0.62, GOLD_HI, 245)
            cv.dot(curl[0], 0.7, GOLD_PALE, 250)
            cv.dot(cv.P(RIM + 3.0, th, s * 34.5), 0.9, GOLD_PALE, 245)
            cv.dot(cv.P(RIM + 3.2, th, s * 38.0), 0.55, GOLD, 200)
        # lance: dark shoulder, gold body, ice facets, gold heart
        kite(cv, th, RIM - 9.5, RIM + 7.0, RIM + 27.4, 8.4, DEEP_DARK, 240)
        kite(cv, th, RIM - 8.2, RIM + 7.0, RIM + 26.0, 7.2, GOLD_HI)
        kite(cv, th, RIM - 5.6, RIM + 7.0, RIM + 22.2, 5.2, ICE)
        cv.poly([cv.P(RIM - 5.6, th), cv.P(RIM + 7.0, th, 5.2), cv.P(RIM + 7.0, th, -5.2)], STAR, 255)
        cv.seg(cv.P(RIM - 5.6, th), cv.P(RIM + 22.2, th), 0.4, COOL_GOLD, 255)
        cv.seg(cv.P(RIM + 7.0, th, -5.2), cv.P(RIM + 7.0, th, 5.2), 0.4, COOL_GOLD, 255)
        kite(cv, th, RIM + 3.4, RIM + 7.0, RIM + 10.6, 2.3, GOLD)
        kite(cv, th, RIM + 5.2, RIM + 7.0, RIM + 8.8, 1.0, GOLD_PALE)
        cv.seg(cv.P(RIM + 26.0, th), cv.P(RIM + 29.2, th), 0.55, GOLD_PALE, 250)

    # starlight glints scattered on the rim (seeded, avoiding the finials)
    for _ in range(11):
        h = rr.randrange(24) + rr.choice((0.5, 0.25, 0.75))
        if abs((h % 6) - 3) > 2.4:
            continue
        glint(cv, cv.P(RIM + rr.uniform(-0.4, 0.4), hour(h)), hour(h), rr.uniform(3.4, 5.6), ICE, 250)

    img = cv.finish()
    img = bloom(img, [(1.6, 0.42), (5.0, 0.30), (13.0, 0.30)])
    aura = soft_ring(1160, RIM, 2.0, GOLD, 9.0, 105)
    flares = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for q in range(4):
        x, y = (v / SS for v in cv.P(RIM + 10.0, hour(q * 6)))
        flares.alpha_composite(ak.point_flare(img.size, (x, y), 30, STAR, 95))
    return edge_fade(under(img, aura, flares), 288.4, 1.2)


# ── middle: the constellation band ────────────────────────────────────────
def rune(cv, r, ang, rr, h=6.8):
    """an original micro-mark: a radial stem dressed with two seeded ornaments
    (crescent hook, chevron, bar, spur, ring foot, dot). Not a real script."""
    def L(x, y):                                    # local: x tangent, y outward
        return cv.P(r + y, ang, x)
    w, col = 0.72, GOLD_HI
    stem_top, stem_bot = h / 2, -h / 2
    picks = rr.sample(["hook", "chevron", "bar", "spur", "foot", "dot", "twin"], 2)
    if "foot" in picks:
        stem_bot += 1.7
        cv.circ(L(0, -h / 2 + 0.85), 0.62, 0.5, col, 235)
    if "chevron" in picks:
        cv.path([L(-1.7, stem_top - 1.7), L(0, stem_top), L(1.7, stem_top - 1.7)], w, col, 240)
    cv.seg(L(0, stem_bot), L(0, stem_top), w, col, 245)
    if "hook" in picks:
        s = rr.choice((-1, 1))
        a0 = rr.uniform(-0.3, 0.3)
        cv.path([L(s * (1.9 - 1.9 * math.cos(t)), a0 + 1.9 * math.sin(t))
                 for t in (math.radians(-80 + 160 * i / 14) for i in range(15))], w * 0.9, col, 230)
    if "bar" in picks:
        y = rr.choice((-0.9, 0.0, 0.9))
        cv.seg(L(-1.5, y), L(1.5, y), w * 0.9, col, 230)
    if "spur" in picks:
        s = rr.choice((-1, 1)); y = rr.choice((-1.2, 0.2))
        cv.seg(L(0, y), L(s * 1.8, y + 1.8), w * 0.9, col, 230)
    if "twin" in picks:
        s = rr.choice((-1, 1))
        cv.seg(L(s * 1.5, -h / 2 + 1.0), L(s * 1.5, h / 2 - 1.6), w * 0.8, col, 200)
    if "dot" in picks:
        s = rr.choice((-1, 1))
        cv.dot(L(s * 1.7, rr.choice((-1.6, 1.6))), 0.5, GOLD_PALE, 245)


def build_middle():
    cv = Canvas(840)
    rr = ak.rng(613)
    R = 206.0
    BAND_IN, BAND_MID = 184.5, 194.5

    # dust: the faintest stars, laid first so everything else overwrites them
    for _ in range(90):
        th = rr.uniform(0, TAU)
        cv.dot(cv.P(rr.uniform(187.0, 201.5), th), rr.choice((0.32, 0.4, 0.5)), STAR, rr.randint(80, 150))

    # the ring: starlight crown, gold companion hairline carrying a degree scale
    cv.ring(R, 2.0, pal.mix("starlight", "midnight", 55), 150)
    cv.ring(R, 0.9, ICE, 250)
    cv.ring(R - 2.9, 0.45, GOLD, 190)
    for i in range(180):
        th = TAU * i / 180
        ln = 3.3 if i % 15 == 0 else (2.2 if i % 5 == 0 else 1.2)
        cv.seg(cv.P(R - 3.1, th), cv.P(R - 3.1 - ln, th), 0.45,
               GOLD_HI if i % 5 == 0 else COOL_GOLD, 220 if i % 5 == 0 else 135)
    # inner boundary: a dotted cord with a pearl every 10 degrees
    for i in range(216):
        th = TAU * i / 216
        big = i % 6 == 0
        cv.dot(cv.P(BAND_IN, th), 0.62 if big else 0.36, GOLD_HI if big else COOL_GOLD, 220 if big else 150)

    # six constellations with rune cartouches between them
    for seg in range(6):
        base = TAU * seg / 6 - math.pi / 2
        # cartouche: three runes between two tiny lozenges
        for j in (-1, 0, 1):
            rune(cv, BAND_MID, base + j * math.radians(4.6), rr)
        for s in (-1, 1):
            th = base + s * math.radians(8.6)
            kite(cv, th, BAND_MID - 1.9, BAND_MID, BAND_MID + 1.9, 1.15, GOLD_HI, 240)
            cv.seg(cv.P(BAND_MID - 4.4, th), cv.P(BAND_MID - 2.9, th), 0.4, GOLD, 170)
            cv.seg(cv.P(BAND_MID + 2.9, th), cv.P(BAND_MID + 4.4, th), 0.4, GOLD, 170)

        # the star-chain: a wandering walk across the band
        a0, a1 = base + math.radians(12.5), base + math.radians(47.5)
        n = rr.randint(5, 7)
        stars = []
        prev = rr.uniform(-4.5, 4.5)
        for i in range(n):
            th = a0 + (a1 - a0) * (i + rr.uniform(-0.22, 0.22) * (0 < i < n - 1)) / (n - 1)
            off = max(-6.0, min(6.0, -prev * 0.55 + rr.uniform(-4.2, 4.2)))
            prev = off
            stars.append([BAND_MID + off, th, rr.choice((0.75, 0.9, 0.9, 1.15))])
        lead = rr.randrange(1, n - 1)
        stars[lead][2] = 1.9
        links = [(i, i + 1) for i in range(n - 1)]
        for i in rr.sample(range(1, n - 1), 2):     # spurs off the main chain
            r0, th0, _ = stars[i]
            rb = max(187.5, min(201.0, r0 + (-1 if r0 > BAND_MID else 1) * rr.uniform(5.0, 7.5)))
            stars.append([rb, th0 + math.radians(rr.uniform(-1.6, 1.6)), 0.7])
            links.append((i, len(stars) - 1))
        if n >= 6 and rr.random() < 0.7:            # close one small figure
            links.append((0, 2))
        for i, j in links:                          # fine joins that stop short of the stars
            p0, p1 = cv.P(stars[i][0], stars[i][1]), cv.P(stars[j][0], stars[j][1])
            dx, dy = p1[0] - p0[0], p1[1] - p0[1]
            ln = math.hypot(dx, dy)
            g0, g1 = (stars[i][2] + 1.5) * cv.k, (stars[j][2] + 1.5) * cv.k
            if ln > g0 + g1 + cv.k:
                cv.seg((p0[0] + dx * g0 / ln, p0[1] + dy * g0 / ln),
                       (p1[0] - dx * g1 / ln, p1[1] - dy * g1 / ln), 0.5, STAR, 185)
        for idx, (r0, th, mag) in enumerate(stars):
            p = cv.P(r0, th)
            if idx == lead:                         # the alpha star: ringed, with spikes
                cv.circ(p, 3.5, 0.45, GOLD_HI, 215)
                glint(cv, p, th, 5.0, ICE, 255, minor=2.2)
            elif mag > 1.0:
                glint(cv, p, th, 2.9, ICE, 250)
            else:
                cv.dot(p, mag, ICE, 245)

    img = cv.finish()
    img = bloom(img, [(1.2, 0.50), (3.0, 0.42), (6.0, 0.28)], tint=STAR)
    # the band sits 4 px from the canvas edge: feather the glow out before it clips
    return edge_fade(under(img, soft_ring(840, R, 1.2, STAR, 2.6, 110)), 208.0, 1.5)


# ── inner: eight moon-phase medallions ────────────────────────────────────
def build_inner():
    cv = Canvas(500)
    R, MR = 110.0, 7.0                               # ring radius, moon radius

    # ring: gold crown, cool hairlines either side, a pearl cord inside
    cv.ring(R + 3.3, 0.4, COOL_GOLD, 150)
    for i in range(144):
        th = TAU * i / 144
        cv.dot(cv.P(R - 3.6, th), 0.34, COOL_GOLD, 165)
    engraved_ring(cv, R, 1.25)

    for k in range(8):
        # between medallions: lozenge at the midpoint, graded pearls toward it
        th = TAU * (k + 0.5) / 8 - math.pi / 2
        kite(cv, th, R - 3.3, R, R + 3.3, 2.6, DEEP_DARK, 235)
        kite(cv, th, R - 2.6, R, R + 2.6, 2.0, GOLD_HI)
        kite(cv, th, R - 1.0, R, R + 1.0, 0.8, ICE)
        for s in (-1, 1):
            for j, (dd, rad) in enumerate(((5.2, 0.8), (8.4, 0.6), (11.2, 0.45))):
                cv.dot(cv.P(R + 3.3, th, s * dd), rad, GOLD_HI, 235 - j * 30)

    for k in range(8):
        th = TAU * k / 8 - math.pi / 2
        m = cv.P(R, th)

        def L(x, y, _th=th):                        # local: x tangent (clockwise), y outward
            return cv.P(R + y, _th, x)

        # bezel: well, beaded gallery, two rims; petals top and bottom tie it to the ring
        kite(cv, th, R + 10.4, R + 11.9, R + 13.6, 1.6, GOLD_HI, 245)
        kite(cv, th, R - 14.2, R - 12.0, R - 10.4, 1.4, GOLD, 235)
        for s in (-1, 1):
            kite(cv, th, R - 1.6, R, R + 1.6, 1.9, GOLD_HI, 245, t=s * 13.1)
        cv.dot(m, 11.3, DEEP_DARK, 235)
        cv.dot(m, 10.6, GOLD_HI, 255)
        cv.dot(m, 9.5, SHADOW, 235)
        for i in range(20):
            a = TAU * i / 20
            cv.dot((m[0] + 8.8 * cv.k * math.cos(a), m[1] + 8.8 * cv.k * math.sin(a)), 0.36, GOLD, 215)
        cv.circ(m, 7.8, 0.42, GOLD, 215)

        # the moon: engraved dark limb (hatched), lit part in moonstone
        cv.dot(m, MR, EARTH, 215)
        hatch = Image.new("RGBA", cv.img.size, (0, 0, 0, 0))
        hd = ImageDraw.Draw(hatch)
        for i in range(-5, 6):                      # radial-frame hatching: rotation-safe
            x = i * 1.35
            hgt = math.sqrt(max(0.0, MR * MR - x * x))
            if hgt > 0.6:
                hd.line([L(x, -hgt), L(x, hgt)], fill=COOL_GOLD + (70,), width=cv.w(0.3))
        cv.blend(hatch)
        c = math.cos(TAU * k / 8)                    # 1 new .. -1 full
        s = 1 if k <= 4 else -1                      # waxing leads clockwise, waning trails
        if k != 0:
            n = 40
            limb = [L(s * MR * math.cos(t), MR * math.sin(t))
                    for t in (-math.pi / 2 + math.pi * i / n for i in range(n + 1))]
            term = [L(s * c * MR * math.cos(t), MR * math.sin(t))
                    for t in (math.pi / 2 - math.pi * i / n for i in range(n + 1))]
            cv.poly(limb + term, MOON_COLD, 255)
            cv.path(limb, 0.5, ICE, 255)            # bright limb
            lit = ak.poly_mask(cv.img.size, limb + term)
            maria = Image.new("RGBA", cv.img.size, (0, 0, 0, 0))
            md = ImageDraw.Draw(maria)
            for (mx, my, mrad) in ((1.6, 1.8, 1.7), (-1.9, 0.4, 1.3), (0.6, -2.4, 1.5), (3.3, -0.6, 0.9), (-3.2, -2.2, 0.8)):
                p = L(mx, my)
                md.ellipse([p[0] - mrad * cv.k, p[1] - mrad * cv.k, p[0] + mrad * cv.k, p[1] + mrad * cv.k],
                           fill=MARE + (120,))
            cv.blend(ak.clip(maria, lit))
        else:
            cv.circ(m, 2.2, 0.35, COOL_GOLD, 150)   # new moon: a ghost ring and a seed
            cv.dot(m, 0.6, COOL_GOLD, 200)
        cv.circ(m, MR, 0.42, STAR if k else COOL_GOLD, 235 if k else 190)

    img = cv.finish()
    img = bloom(img, [(1.3, 0.50), (3.4, 0.50), (7.5, 0.40)])
    return edge_fade(under(img, soft_ring(500, R, 1.2, GOLD, 4.0, 110)), 123.6, 1.0)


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


def build_moon(px, R, strength=1.0, star=True, seed=41):
    """crescent of display radius R on a px canvas. strength scales the glow."""
    cv = Canvas(px)
    W, k, c = cv.W, cv.k, cv.c
    rr = ak.rng(seed)
    half = px / 4                                    # display half-extent
    tilt = math.radians(-38)                         # horns open to the upper right
    ux, uy = math.cos(tilt), math.sin(tilt)
    cut_r, cut_d = R * 0.86, R * 0.43                # the bite that makes the crescent

    # cold halo
    halo_r = min(half * 0.80, R * 2.5)
    cv.blend(ak.radial_gradient((W, W), (c, c), halo_r * k, [
        (0.0, STAR + (int(80 * strength),)), (0.42, STAR + (int(56 * strength),)),
        (0.62, STAR + (int(26 * strength),)), (0.84, STAR + (int(8 * strength),)), (1.0, STAR + (0,))]))

    # earthshine: the dark limb, barely there, closed by a hairline
    cv.dot((c, c), R, EARTH, int(96 * min(1.0, strength + 0.15)))
    cv.ring(R - 0.25, 0.5, STAR, int(150 * strength))

    # crescent mask = disc minus a soft-edged bite (soft terminator, hard limb)
    disc = Image.new("L", (W, W), 0)
    ImageDraw.Draw(disc).ellipse([c - R * k, c - R * k, c + R * k, c + R * k], fill=255)
    bite = Image.new("L", (W, W), 0)
    bx, by = c + ux * cut_d * k, c + uy * cut_d * k
    ImageDraw.Draw(bite).ellipse([bx - cut_r * k, by - cut_r * k, bx + cut_r * k, by + cut_r * k], fill=255)
    bite = bite.filter(ImageFilter.GaussianBlur(R * k * 0.035))
    mask = ImageChops.subtract(disc, bite)

    # lit surface: brightest at the limb, cooling toward the terminator
    lx, ly = c - ux * R * 0.55 * k, c - uy * R * 0.55 * k
    surf = ak.radial_gradient((W, W), (lx, ly), R * 1.5 * k, [
        (0.0, pal.tint("moonstone", 55) + (255,)), (0.45, MOON + (255,)),
        (0.75, MOON_COLD + (255,)), (1.0, pal.mix(MOON_COLD, "starlight", 45) + (255,))])
    # maria + craters, blurred into the surface
    tex = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    td = ImageDraw.Draw(tex)
    for _ in range(11):
        a = tilt + math.pi + rr.uniform(-1.25, 1.25)
        d = R * rr.uniform(0.42, 0.9)
        x, y = c + math.cos(a) * d * k, c + math.sin(a) * d * k
        rx, ry = R * rr.uniform(0.09, 0.24) * k, R * rr.uniform(0.07, 0.17) * k
        td.ellipse([x - rx, y - ry, x + rx, y + ry], fill=MARE + (rr.randint(70, 135),))
    tex = tex.filter(ImageFilter.GaussianBlur(R * k * 0.035))
    td = ImageDraw.Draw(tex)
    for _ in range(7):                              # small craters: dark floor, lit lip
        a = tilt + math.pi + rr.uniform(-1.2, 1.2)
        d = R * rr.uniform(0.5, 0.92)
        x, y = c + math.cos(a) * d * k, c + math.sin(a) * d * k
        cr = R * rr.uniform(0.022, 0.05) * k
        td.ellipse([x - cr, y - cr, x + cr, y + cr], fill=MARE + (110,),
                   outline=pal.tint("moonstone", 60) + (170,), width=max(1, int(cr * 0.3)))
    surf.alpha_composite(tex)
    cv.blend(ak.clip(surf, mask))
    # the limb: a crisp bright edge on the lit side only
    span = math.degrees(math.acos(max(-1.0, min(1.0, (R * R + cut_d * cut_d - cut_r * cut_r) / (2 * R * cut_d)))))
    mid = math.degrees(tilt)
    edge = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ew = max(2, int(R * k * 0.035))
    ImageDraw.Draw(edge).arc([c - R * k, c - R * k, c + R * k, c + R * k], mid + span + 4, mid - span - 4 + 360,
                             fill=pal.tint("starlight", 82) + (255,), width=ew)
    cv.blend(edge)

    if star:                                         # the companion star held in the horns
        p = (c + ux * R * 0.50 * k, c + uy * R * 0.50 * k)
        glint(cv, p, 0.0, R * 0.30, ICE, 255, minor=R * 0.12)

    img = cv.finish()
    return bloom(img, [(1.4, 0.40 * strength), (4.5, 0.42 * strength), (10.0, 0.30 * strength)], tint=STAR)


if __name__ == "__main__":
    for name, im in (
        ("dial-ring-outer", build_outer()),
        ("dial-ring-middle", build_middle()),
        ("dial-ring-inner", build_inner()),
        ("glyph-sun", build_sun()),
        ("glyph-moon", build_moon(192, 16.0)),
        ("glyph-moon-small", build_moon(96, 8.0, strength=0.72, star=False, seed=58)),
    ):
        path = OUT / f"{name}.png"
        im.save(path, optimize=True)
        print(f"{path.name}: {path.stat().st_size // 1024} KB")
