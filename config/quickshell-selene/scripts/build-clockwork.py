#!/usr/bin/env python3
"""build-clockwork.py - the wheels and hands of the painted clock (assets/painted/clock-*.png).

Every piece is built as a height field and saved as light-independent maps, so shaders/dial-face.frag can light it with
a lamp that stays where it is while the wheel turns, in the colours of the palette in use.
  clock-relief.png  r,g: slope of the surface   b: engraving and dirt in the corners (0.5 = plain)
  clock-parts.png   r: where there is metal      g: enamel     b: jewel
  clock-shadow.png  soft shape of every piece, for its shadow
  clock-hands.png   the two hands: r cream one, g gold one, b their height
Needs numpy, scipy, pillow and rsvg-convert. Run: python3 scripts/build-clockwork.py
"""
import os, subprocess, tempfile
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as edt

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "painted")
SS, PX = 2, 3.0                      # supersampling, saved pixels for one disc pixel
TAU = 2 * np.pi; rng = np.random.default_rng(7)

def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def wrap(a, n, off=0.0): s = TAU / n; return np.mod(a - off + s / 2, s) - s / 2
def teeth(an, n): u = np.abs(wrap(an, n)) * n / TAU; return np.clip((0.25 - u) / 0.17 + 0.5, 0, 1)

class Piece:
    def __init__(s, size):
        s.n = size * SS; c = (np.arange(s.n) + 0.5 - s.n / 2) / (PX * SS); s.x, s.y = np.meshgrid(c, c)
        s.r = np.hypot(s.x, s.y); s.a = np.arctan2(s.y, s.x); s.k = 1 / (PX * SS)
        z = np.zeros((s.n, s.n)); s.h = z.copy(); s.cov = z.copy(); s.enamel = z.copy(); s.gem = z.copy(); s.ink = z.copy(); s.lit = z.copy()
    def fill(s, d): return np.clip(0.5 - d / (s.k * 1.5), 0, 1)
    def sdf(s, d): m = d < 0; return (edt(~m) - edt(m)) * s.k               # a true distance from any implicit shape
    def add(s, d, base, bevel=1.6, top=1.0, dome=0.0):
        """a plate: its edge rises over `bevel`, its surface lies at base + top"""
        d = s.sdf(d); f = s.fill(d); t = np.clip(-d / bevel, 0, 1); hh = base + top * np.sqrt(1 - (1 - t) ** 2) + dome * np.clip(-d / 10, 0, 1)
        s.h = s.h * (1 - f) + hh * f; s.cov = np.maximum(s.cov, f); s.enamel *= 1 - f; s.gem *= 1 - f; s.ink *= 1 - f; return d
    def cut(s, d, depth=0.7, soft=0.6): s.h -= depth * ss(soft, -soft, d) * s.cov
    def raise_(s, d, hgt=0.5, soft=0.7): s.h += hgt * ss(soft, -soft, d)
    def line(s, d, w=0.5, depth=0.35, ink=0.55): m = ss(w * 0.5 + 0.35, max(w * 0.5 - 0.35, 0), np.abs(d)); s.h -= depth * m * s.cov; s.ink = np.maximum(s.ink, ink * m)
    def paint(s, d): f = s.fill(d); s.enamel = np.maximum(s.enamel, f); s.h -= 0.8 * ss(0.5, -0.9, d); return f
    def wire(s, d, w=0.7, hgt=0.7): m = ss(w * 0.5 + 0.3, max(0, w * 0.5 - 0.3), np.abs(d)); s.lit = np.maximum(s.lit, m * s.enamel * 0.55); s.enamel *= 1 - m; s.h += hgt * m
    def inlay(s, d, hgt=0.6): m = ss(0.3, -0.3, d); s.lit = np.maximum(s.lit, m); s.enamel *= 1 - m; s.h += hgt * ss(0.5, -0.9, d)
    def at(s, r, a): return s.x - r * np.cos(a), s.y - r * np.sin(a)
    def screw(s, r, a, R=3.4):
        x, y = s.at(r, a); q = np.hypot(x, y); s.cut(q - R - 0.7, 0.9, 0.3); f = s.fill(q - R); s.h = s.h * (1 - f) + (f * (s.h[(q < R + 2.2) & (q > R + 1.2)].mean() - 0.2 + 0.8 * np.sqrt(np.clip(1 - (q / (R * 1.15)) ** 2, 0, 1)))); s.cov = np.maximum(s.cov, f); s.enamel *= 1 - f
        t = a * 2.7 + r; s.line(np.where(q < R - 0.3, np.abs(x * np.sin(t) - y * np.cos(t)), 9), 0.8, 0.9, 0.9)
    def jewel(s, r, a, R=4.0):
        x, y = s.at(r, a); q = np.hypot(x, y); s.raise_(np.abs(q - R - 0.9) - 0.7, 0.7, 0.4); f = s.fill(q - R); s.cov = np.maximum(s.cov, f)
        s.h = s.h * (1 - f) + f * (s.h[(q < R + 1.6) & (q > R + 0.6)].mean() - 0.6 + 2.2 * np.sqrt(np.clip(1 - (q / (R * 1.08)) ** 2, 0, 1))); s.gem = np.maximum(s.gem, f); s.enamel *= 1 - f; s.ink *= 1 - f; s.line(np.where(q < 1.3, q - 0.7, 9), 0.5, 0.6, 0.9)
    def brushed(s, amt=0.028):
        g = rng.normal(size=4096); g = np.convolve(np.r_[g, g[:9]], np.ones(3) / 3, "same")[:4096]; i = (s.r / (s.r.max()) * 4095).astype(int); n = blur(rng.normal(size=s.r.shape), 1.2); s.h += amt * (g[i] * 0.7 + n * 1.2) * s.cov * (1 - s.enamel) * (1 - s.gem)
    def out(s):
        h = blur(s.h, 0.8); gy, gx = np.gradient(h, s.k); ao = np.clip((blur(h, 14) - h) * 0.32, 0, 0.45) + 0.6 * np.clip((blur(h, 5) - h) * 0.5, 0, 0.35)
        b = np.clip(0.5 - ao - s.ink * 0.40 + np.clip((h - blur(h, 6)) * 0.22, 0, 0.3) + 0.5 * s.lit, 0, 1)
        q = lambda v: np.clip(v, 0, 1)
        A = np.dstack([q(0.5 - gx * 0.28), q(0.5 - gy * 0.28), b]); B = np.dstack([s.cov, s.enamel, s.gem])
        d = lambda v: v.reshape(v.shape[0] // SS, SS, v.shape[1] // SS, SS, -1).mean((1, 3)); return d(A), d(B)

def cresc(x, y, R, off, r2): return np.maximum(np.hypot(x, y) - R, r2 - np.hypot(x - off, y))
def star(x, y, R, k=0.62): p = (np.abs(x) / R + 1e-4) ** k + (np.abs(y) / R + 1e-4) ** k; return (p ** (1 / k) - 1) * R * 0.6
def turned(p, r, a): x, y = p.at(r, a); return x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a)

def great():      # 80 teeth outside, 62 inside; an enamel year of moons between
    p = Piece(1024); r, a = p.r, p.a
    # three pairs of willow-shaped arms, lying lower than the ring
    arms = np.full_like(r, 1e3)
    for i in range(3):
        for sgn in (1, -1):
            t = np.clip(r / 128, 0, 1); mid = i * TAU / 3 + sgn * 0.20 * np.sin(np.pi * t ** 0.8) * (1.15 - 0.3 * t) + 0.10 * np.sin(np.pi * t)
            w = 2.0 + 2.2 * np.abs(t * 2 - 1) ** 2.2; arms = np.minimum(arms, np.where(np.cos(a - mid) > 0, r * np.abs(np.sin(a - mid)), 1e3) - w)
        x, y = turned(p, 78, i * TAU / 3 + 0.10); arms = np.minimum(arms, np.maximum(star(x, y * 1.35, 11), -1e3))
        x, y = turned(p, 44, i * TAU / 3 + 0.08); arms = np.minimum(arms, np.abs(np.hypot(x, y) - 6.0) - 1.1)
    p.add(np.maximum(arms, r - 131), 0.0, 2.2, 2.0); p.add(r - 21, 0.6, 2.2, 2.2)
    p.line(r - 17.5, 0.5); p.line(r - 9.5, 0.5)
    ring = np.maximum(r - (160 + 3.2 * (2 * teeth(a, 80) - 1)), (124 - 3.2 * (2 * teeth(a, 62) - 1)) - r)
    p.add(ring, 2.0, 1.5, 1.7); p.line(r - 154.6, 0.45); p.line(r - 128.9, 0.45)
    p.paint(np.maximum(131.5 - r, r - 152)); p.wire(r - 131.6, 0.9, 1.2); p.wire(r - 151.9, 0.9, 1.2); p.wire(r - 148.6, 0.5, 0.5)
    t = np.abs(wrap(a, 180)) * r; p.wire(np.where((r > 148.8) & (r < 151.6), t, 9), 0.5, 0.4)
    for i in range(12):
        c = i * TAU / 12; x, y = turned(p, 140, c); ph = i / 12; q = np.hypot(x, y); R = 5.0
        p.wire(q - R - 1.3, 0.6, 0.7)
        if i == 0: p.inlay(q - R, 0.9)
        elif i != 6:
            z = np.sqrt(np.clip(R * R - q * q, 0, None)); lit = -y * np.sin(ph * TAU) + z * np.cos(ph * TAU); p.inlay(np.maximum(q - R, -lit), 0.9)
        x, y = turned(p, 140, c + TAU / 24); p.inlay(star(x, y, 4.6), 0.8)
        # wind scrolls between moon and star
        for s2 in (1, -1):
            for k, (da, rr, R2) in enumerate(((0.128, 137.2, 3.0), (0.095, 142.4, 2.0))):
                for off in (0, TAU / 24):
                    c2 = c + off + s2 * da; x, y = turned(p, rr, c2); q = np.hypot(x, y); th = np.arctan2(y, x * s2); p.wire(np.where(q < R2 + 0.5, q - R2 * (0.32 + 0.68 * (th + np.pi) / TAU), 9), 0.42, 0.45) if off == 0 else None
    for i in range(24): x, y = turned(p, 157 - 0.4, (i + 0.5) * TAU / 24); 
    p.brushed(); 
    for i in range(6): p.screw(13.4, i * TAU / 6 + 0.3, 1.9)
    p.jewel(0, 0, 5.2); return p

def second():     # 40 teeth, windows in the shape of the moon
    p = Piece(544); r, a = p.r, p.a; w = np.full_like(r, 1e3)
    for i in range(6): x, y = turned(p, 40, i * TAU / 6); w = np.minimum(w, cresc(x, y, 13.5, 6.0, 10.2)); x, y = turned(p, 40, i * TAU / 6); w = np.minimum(w, star(x - 5.5, y, 5.2))
    body = np.maximum(r - (80 + 3.2 * (2 * teeth(a, 40) - 1)), -(w))
    p.add(body, 1.2, 1.5, 1.7); p.line(r - 74.3, 0.45)
    p.paint(np.maximum(60 - r, r - 72)); p.wire(r - 60, 0.9, 1.1); p.wire(r - 72, 0.9, 1.1)
    for i in range(24):
        x, y = turned(p, 66, i * TAU / 24); p.inlay(star(x, y, 4.2) if i % 2 else np.hypot(x, y) - 1.5, 0.7)
        c = (i + 0.5) * TAU / 24
    wave = r - (66 + 3.2 * np.cos(a * 12)); p.wire(np.where(np.abs(r - 66) < 5, wave / np.sqrt(1 + (3.2 * 12 / 66 * np.sin(a * 12)) ** 2), 9), 0.4, 0.4)
    p.add(np.maximum(r - 20, -(r - 0)), 2.4, 2.0, 1.4); p.line(r - 16, 0.5); p.brushed()
    for i in range(3): p.screw(12, i * TAU / 3, 2.4)
    p.jewel(0, 0, 4.4); return p

def small():      # 20 teeth, a blossom cut out of it
    p = Piece(288); r, a = p.r, p.a; w = np.full_like(r, 1e3)
    for i in range(5):
        x, y = turned(p, 9.0, i * TAU / 5); u = np.clip(x / 20, 0, 1); w = np.minimum(w, np.maximum(np.maximum(np.abs(y) - 8.6 * np.sin(np.pi * u ** 0.75) ** 0.8, np.abs(x - 10) - 10), 3.0 - np.hypot(x - 20.5, y)))
    p.add(np.maximum(r - (40 + 3.2 * (2 * teeth(a, 20) - 1)), -w), 1.0, 1.5, 1.8); p.line(r - 34, 0.5); p.line(r - 31.6, 0.35)
    for i in range(5): x, y = turned(p, 28.5, (i + 0.5) * TAU / 5); p.raise_(np.hypot(x, y) - 1.2, 0.8, 0.6)
    p.brushed(); p.add(r - 7.8, 2.2, 1.6, 1.2); p.jewel(0, 0, 3.4); return p

def crown():      # 30 teeth, sits round the middle
    p = Piece(416); r, a = p.r, p.a
    p.add(np.maximum(r - (60 + 3.2 * (2 * teeth(a, 30) - 1)), 43.5 - r), 3.0, 1.5, 1.8); p.line(r - 54.8, 0.5); p.line(r - 47.6, 0.5)
    for i in range(60): x, y = turned(p, 51.2, i * TAU / 60); p.raise_(np.hypot(x, y) - 1.25, 0.9, 0.6)
    p.brushed(); return p

def balance():    # the balance: a smooth rim with little weights
    p = Piece(320); r, a = p.r, p.a
    arm = np.maximum(np.abs(p.y) - (1.7 + 2.6 * (np.abs(p.x) / 38) ** 3), np.abs(p.x) - 39); p.add(np.minimum(arm, r - 6.5), 0.6, 1.4, 1.5); d = np.abs(r - 39.5) - 2.4; p.add(d, 1.0, 1.6, 1.8); p.line(r - 39.5, 0.4)
    for i in range(16):
        c = (i + 0.5) * TAU / 16; x, y = turned(p, 43.2, c); p.add(np.maximum(np.abs(x) - 2.6, np.abs(y) - 1.5), 1.4, 1.0, 1.6)
    p.brushed(0.03); p.jewel(0, 0, 3.0); return p

def cock():       # the bridge that carries the balance; its jewel lies 40 left of the tile's middle, its foot points to +x
    p = Piece(480); x, y = p.x + 40, p.y; r = np.hypot(x, y); t = np.clip(x / 74, 0, 1)
    arm = np.maximum(np.abs(y - 5 * np.sin(TAU * t)) - (2.6 + 2.0 * (2 * t - 1) ** 2), np.maximum(-x, x - 74)); foot = np.minimum(np.hypot(x - 74, y) - 9.5, np.minimum(np.hypot(x - 83, y - 10.5) - 7.6, np.hypot(x - 83, y + 10.5) - 7.6)); foot = np.minimum(foot, np.maximum(np.hypot(x - 83, y) - 9, 0) + np.minimum(np.hypot(x - 83, y) - 9, 0))
    d = np.minimum(np.minimum(arm, foot), r - 10.5); d = np.minimum(d, cresc(-(x - 21), y - 3.6, 9.0, 5.0, 6.8)); p.add(d, 3.0, 2.0, 2.2); ds = p.sdf(d); p.line(np.where(x > 62, ds + 2.2, 9), 0.45)
    x4, y4 = x - 73.5, y; p.line(np.where(np.hypot(x4, y4) < 7, star(x4, y4, 5.6), 9), 0.4, 0.4, 0.6); p.brushed(0.02)
    ox = lambda cx, cy: (np.hypot(cx - 40, cy), np.arctan2(cy, cx - 40))
    for s in (1, -1): p.screw(*ox(83.5, 11 * s), 3.4)
    p.h += 1.5 * p.cov; p.jewel(*ox(0, 0), 4.6); return p

LAY = {"great": (great, 0, 0), "second": (second, 1024, 0), "crown": (crown, 1024, 544), "small": (small, 1440, 544), "balance": (balance, 1024, 960), "cock": (cock, 0, 1024)}

def hands():
    # x: disc pixels from the middle along the hand; y across. 6 saved pixels for one disc pixel, 1024 x 512 (two rows)
    def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="512" viewBox="0 -21.333 170.667 42.667"><g fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>'
    def weave(x0, x1, amp, n, w):          # two strands that pass over and under each other
        X = np.linspace(x0, x1, 240); u = (X - x0) / (x1 - x0); e = np.sin(np.pi * u) ** 0.35; o = ""; S = [amp * e * np.sin(np.pi * n * u), -amp * e * np.sin(np.pi * n * u)]
        path = lambda Y, m: "M" + " L".join(f"{a:.2f},{b:.2f}" for a, b in zip(X[m], Y[m]))
        for Y in S: o += f'<path d="{path(Y, slice(None))}" stroke-width="{w}"/>'
        for k in range(1, n):
            c = k / n; m = np.abs(u - c) < 0.36 / n; Y = S[k % 2]; o += f'<path d="{path(Y, m)}" stroke="#000" stroke-width="{w + 1.5}" stroke-linecap="butt"/><path d="{path(Y, np.abs(u - c) < 0.44 / n)}" stroke-width="{w}" stroke-linecap="butt"/>'
        return o
    cream = weave(47, 104, 4.3, 4, 2.3) + '''
      <path d="M103,0 L108.5,-3 L112,0 L108.5,3Z" fill="#fff" stroke="none"/>
      <path d="M128,-12.5 A13.2,13.2 0 1 0 128,12.5 A10.4,10.4 0 1 1 128,-12.5Z" fill="#fff" stroke="none"/>
      <path d="M119,0 L133,-9.4 L164,0 L133,9.4Z M126,0 L134.6,5.6 L152,0 L134.6,-5.6Z" fill="#fff" fill-rule="evenodd" stroke="none"/>
      <path d="M133,-8 C136,-3 136,3 133,8 M126,0 L160,0" stroke-width="1.5"/><path d="M138,0 L141.6,-2.6 L145.6,0 L141.6,2.6Z" fill="#fff" stroke="none"/>
      <circle cx="131" cy="-12.6" r="1.5" fill="#fff" stroke="none"/><circle cx="131" cy="12.6" r="1.5" fill="#fff" stroke="none"/>'''
    gold = weave(47, 82, 2.5, 3, 1.35) + '''
      <circle cx="88" cy="0" r="5" stroke-width="1.7"/><circle cx="88" cy="0" r="1.5" fill="#fff" stroke="none"/>
      <path d="M93,0 L104,-6.2 L124,0 L104,6.2Z M98.2,0 L105,3.4 L115,0 L105,-3.4Z" fill="#fff" fill-rule="evenodd" stroke="none"/><path d="M100,0 L122,0" stroke-width="1"/>
      <path d="M96,-8 C97.6,-6 100,-5.6 104,-5.8 M96,8 C97.6,6 100,5.6 104,5.8" stroke-width="1.1"/>'''
    r = []
    with tempfile.TemporaryDirectory() as t:
        for i, b in enumerate((cream, gold)):
            open(f"{t}/{i}.svg", "w").write(svg(b)); subprocess.run(["rsvg-convert", "-b", "black", "-o", f"{t}/{i}.png", f"{t}/{i}.svg"], check=True); r.append(np.asarray(Image.open(f"{t}/{i}.png").convert("L"), float) / 255)
    def gloss(m): d = edt(m > 0.5) / 12.0; return np.sqrt(1 - (1 - np.clip(d / 1.1, 0, 1)) ** 2)
    h = [gloss(m) for m in r]; half = lambda v: v.reshape(256, 2, 1024, 2).mean((1, 3))
    top = [np.dstack([half(m), half(g), half(m) * 0]) for m, g in zip(r, h)]; return np.vstack(top)      # upper row: cream, lower row: gold; r shape, g height

if __name__ == "__main__":
    A = np.full((2048, 2048, 3), 0.5); B = np.zeros((2048, 2048, 3)); A[..., 2] = 0.5
    for n, (f, x, y) in LAY.items(): a, b = f().out(); s = a.shape[0]; A[y:y + s, x:x + s] = a; B[y:y + s, x:x + s] = b; print(n, s, "at", x, y)
    S = np.zeros((2048, 2048))
    for n, (f, x, y) in LAY.items():
        s = {"great": 1024, "second": 544, "crown": 416, "small": 288, "balance": 320, "cock": 480}[n]; S[y:y + s, x:x + s] = blur(B[y:y + s, x:x + s, 0], 7.5)
    sv = lambda v, n: Image.fromarray((np.clip(v, 0, 1) * 255 + 0.5).astype("uint8")).save(os.path.join(OUT, n), optimize=True)
    sv(A[:1536], "clock-relief.png"); sv(B[:1536], "clock-parts.png"); sv(S[:1536].reshape(384, 4, 512, 4).mean((1, 3)), "clock-shadow.png"); sv(hands(), "clock-hands.png")
