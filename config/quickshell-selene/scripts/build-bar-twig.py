#!/usr/bin/env python3
"""build-bar-twig.py [folder] - the blossoming twigs of the bar (assets/painted/bar-twig-mid, -end, -front.png), drawn from curves and the
blossom of the lock screen; shaders/bar-twig.frag colours them. Channels: r tone, g petal, b gold, a coverage. Twice the size on the screen.
The line of the bar is the row of pixels from y = 0 to 1 in every piece: there each branch ends, one pixel thin, and passes into the line."""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageFilter
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'painted', '')
SS, OUT = 4, 2                       # supersampling, pixels of the picture for one of the screen
K = SS * OUT
bloom = Image.open(P + 'lock-blossom.png').convert('RGBA')

def spline(pts, step=0.12):
    p = [np.array(q, float) for q in pts]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.hypot(*(p[i + 1] - p[i])) / step))
        for k in range(n):
            t = k / n; a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)

class Piece:
    def __init__(s, w, h, ox, oy, seed, clear=0.0):
        s.w, s.h, s.ox, s.oy, s.clear = w, h, ox, oy, clear; s.H = np.zeros((h * K, w * K), np.float32); s.r = random.Random(seed); s.n = np.random.default_rng(seed); s.blooms = []; s.buds = []; s.fade = np.ones(w * K, np.float32)
    def dot(s, x, y, r):
        X, Y, R = (x + s.ox) * K, (y + s.oy) * K, r * K; x0, x1, y0, y1 = int(X - R - 1), int(X + R + 2), int(Y - R - 1), int(Y + R + 2)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, s.w * K), min(y1, s.h * K)
        if x1 <= x0 or y1 <= y0: return
        yy, xx = np.mgrid[y0:y1, x0:x1]; d = R * R - (xx + 0.5 - X) ** 2 - (yy + 0.5 - Y) ** 2; np.maximum(s.H[y0:y1, x0:x1], np.sqrt(np.maximum(d, 0)), out=s.H[y0:y1, x0:x1])
    def limb(s, pts, r0, r1, rough=0.12, shoots=0, long=(9, 20), down=0.5, land=None):
        c = spline(pts); n = len(c); wob = np.cumsum(s.n.normal(0, 1, n)); wob -= np.linspace(wob[0], wob[-1], n); wob = wob / (np.abs(wob).max() + 1e-6)
        knots = [(s.r.random(), s.r.uniform(0.15, 0.45)) for _ in range(int(n * 0.12 / 26))]
        on = np.zeros(n)                                                                    # land = from where it glides down, where it lies on the line, where it ends
        if land:
            q = np.clip((c[:, 0] - land[0]) / (land[1] - land[0]), 0, 1); on = q * q * (3 - 2 * q); c[:, 1] = c[:, 1] * (1 - on) + 0.5 * on; wob = wob * (1 - on)
        for i, (x, y) in enumerate(c):
            t = i / n; r = r0 + (r1 - r0) * t ** 0.8; r *= 1 + rough * math.sin(i * 0.031) * 0.6 + rough * 0.5 * math.sin(i * 0.013 + 2)
            for k, g in knots: r *= 1 + g * math.exp(-((t - k) * n * 0.12 / 1.5) ** 2)
            s.dot(x, y + 0.7 * wob[i], max(r, 0.5) * (1 - on[i]) + 0.5 * on[i])
        if land:
            for x in np.arange(c[-1][0], land[2], math.copysign(0.12, land[2])): s.dot(x, 0.5, 0.5)
            X = (np.arange(s.w * K) + 0.5) / K - s.ox; q = np.clip((X - land[3]) / (land[2] - land[3]), 0, 1); s.fade *= 1 - q * q * (3 - 2 * q)
        ends = []
        for j in range(shoots):
            t = (j + s.r.uniform(0.25, 0.75)) / shoots; i = min(n - 2, int(t * n)); x, y = c[i]; y += 0.7 * wob[i]; dx, dy = c[min(n - 1, i + 6)] - c[i]; a = math.atan2(dy, dx) + (1 if s.r.random() < down else -1) * (1 if dx >= 0 else -1) * math.radians(s.r.uniform(28, 62)); L = s.r.uniform(*long) * (1 - 0.35 * t); bend = s.r.uniform(-0.25, 0.25)
            q = [(x, y)]
            for m in range(1, 4): a += bend * 0.5; q.append((q[-1][0] + math.cos(a) * L / 3, q[-1][1] + math.sin(a) * L / 3))
            cc = spline(q); rr = max(0.62, (r0 + (r1 - r0) * t) * 0.42)
            for m, (u, v) in enumerate(cc): s.dot(u, v, rr + (0.46 - rr) * m / len(cc))
            ends.append((q[-1][0], q[-1][1], a))
        return ends
    def bloom_at(s, x, y, d, back=0, turn=None, lean=None): s.blooms.append((x, y, d, back, s.r.uniform(0, 360) if turn is None else turn, s.r.uniform(0.72, 1.0) if lean is None else lean, s.r.uniform(0, 360)))
    def bud_at(s, x, y, a, d=2.6): s.buds.append((x, y, a, d))
    def make(s):
        H = s.H; gy, gx = np.gradient(H); nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1); lam = (-gx * -0.42 + -gy * -0.80 + 0.45) * nz       # light from the upper left
        grain = np.asarray(Image.fromarray((s.n.random((H.shape[0] // 6, H.shape[1] // 46)) * 255).astype('uint8')).resize((H.shape[1], H.shape[0]), Image.BICUBIC), np.float32) / 255
        tone = 0.12 + 0.62 * np.clip(lam, 0, 1.2) + (grain - 0.5) * 0.22
        if s.clear: near = Image.fromarray(np.clip(H * 8, 0, 255).astype('uint8')).filter(ImageFilter.MaxFilter(2 * K + 1)); tone = tone + s.clear * np.clip(1.25 - np.asarray(near, np.float32) / 8 / K, 0, 1)      # a thin twig is lighter, else one sees only the buds at its end
        tone = np.clip(tone, 0.02, 0.92); a = (H > 0) * s.fade; petal = np.zeros_like(a); gold = np.zeros_like(a)
        L = lambda v: Image.fromarray((np.clip(v, 0, 1) * 255).astype('uint8'))
        T, G, B, A = L(tone), L(petal), L(gold), L(a)
        for x, y, ang, d in s.buds:         # a bud: a closed drop with a little sepal
            S = int(d * 2.4 * K); im = np.zeros((S, S)); yy, xx = np.mgrid[0:S, 0:S]; u = (xx - S / 2) / (d * K * 0.62); v = (yy - S / 2) / (d * K * 0.42); q = u * u + (v * (1 + 0.35 * u)) ** 2; m = np.clip((1 - q) * d * K * 0.3, 0, 1); t = 0.66 + 0.26 * np.clip(1 - q, 0, 1)
            mi = L(m).rotate(-math.degrees(ang), Image.BICUBIC); ti = L(t).rotate(-math.degrees(ang), Image.BICUBIC); at = (int((x + math.cos(ang) * d * 0.45 + s.ox) * K - S / 2), int((y + math.sin(ang) * d * 0.45 + s.oy) * K - S / 2))
            T.paste(ti, at, mi); G.paste(255, (*at, at[0] + S, at[1] + S), mi); A.paste(255, (*at, at[0] + S, at[1] + S), mi)
        for x, y, d, back, turn, lean, ax in sorted(s.blooms, key=lambda q: -q[3]):
            D = int(d * K); b = bloom.resize((D, D), Image.LANCZOS).rotate(turn, Image.BICUBIC); w = int(D * 1.5); c = Image.new('RGBA', (w, w)); c.paste(b, ((w - D) // 2, (w - D) // 2))
            c = c.rotate(ax, Image.BICUBIC).resize((w, max(2, int(w * lean))), Image.LANCZOS); c2 = Image.new('RGBA', (w, w)); c2.paste(c, (0, (w - c.size[1]) // 2)); c = c2.rotate(-ax, Image.BICUBIC)
            t = np.asarray(c.split()[0], np.float32) / 255; m = c.split()[3]; t = np.clip(0.10 + 0.86 * t, 0, 1) * (1 - 0.34 * back)
            at = (int((x + s.ox) * K - w / 2), int((y + s.oy) * K - w / 2)); sh = Image.new('L', T.size, 0); sh.paste(150, (at[0] + K // 2, at[1] + K), m); sh = sh.filter(ImageFilter.GaussianBlur(K * 0.55)); T = Image.composite(Image.new('L', T.size, 10), T, sh)
            box = (*at, at[0] + w, at[1] + w); T.paste(L(t), at, m); G.paste(255, box, m); B.paste(0, box, m); A.paste(255, box, m)
            for k in range(6):       # stamens
                an = math.radians(turn + k * 72 + 36); rr = 0 if k == 5 else d * 0.15; gx_, gy_ = x + math.cos(an) * rr, y + math.sin(an) * rr * (0.6 + 0.4 * lean); q = (0.085 if k == 5 else 0.045) * d * K; e = int(q * 2 + 4); yy, xx = np.mgrid[0:e, 0:e]; mm = L(np.clip(q - np.hypot(xx - e / 2, yy - e / 2) + 0.5, 0, 1) * (1 - 0.4 * back)); B.paste(255, (int((gx_ + s.ox) * K - e / 2), int((gy_ + s.oy) * K - e / 2)), mm)
        im = [np.asarray(c, np.float32) for c in (T, G, B, A)]; al = im[3] / 255; f = lambda v: v.reshape(s.h * OUT, SS, s.w * OUT, SS).mean((1, 3)); aa = f(al); res = [f(c * al) / np.maximum(aa, 1e-4) for c in im[:3]] + [aa * 255]
        return Image.fromarray(np.stack([np.clip(c, 0, 255) for c in res], 2).astype('uint8'), 'RGBA')

def middle():
    s = Piece(700, 70, 350, 30, 11)
    for e in s.limb([(-8, 14), (-34, 9), (-70, 0.5), (-108, 3.4), (-150, 1), (-196, -2.6), (-250, 1.6), (-300, -0.6), (-336, -2.4)], 3.1, 0.62, shoots=10, down=1, land=(-256, -312, -349, -318)): s.bud_at(*e, 3.0) if s.r.random() < 0.75 else s.bloom_at(e[0], e[1], s.r.uniform(6, 8.5))
    for e in s.limb([(8, 13), (34, 7), (66, 1), (112, 4), (160, -1.4), (214, 2.2), (262, -1.2), (300, -2.8)], 2.8, 0.62, shoots=9, down=1, land=(232, 292, 349, 298)): s.bud_at(*e, 3.0) if s.r.random() < 0.75 else s.bloom_at(e[0], e[1], s.r.uniform(6, 8.5))
    s.limb([(-26, 9), (-31, 18), (-28, 27), (-33, 33)], 1.1, 0.4)
    for b in [(-47, 9, 12, 1), (-36, 5, 14), (-31, 14, 11.5, 1), (-34, 24, 9.5), (-60, 1, 10.5), (-69, 4.5, 8, 1), (-104, 1, 9.5), (-152, 1.5, 11), (-161, 5, 7.5, 1), (-238, 0.6, 8.5), (-300, 0, 6.5),
              (24, 12, 14.5), (34.5, 5, 11.5, 1), (19, 20.5, 9.5, 1), (62, 5, 8.5), (118, 1, 11), (128, 4.5, 7.5, 1), (202, 2, 9), (262, 0.5, 7)]: s.bloom_at(*b)
    return s.make()
def end():
    s = Piece(380, 60, 0, 26, 23)
    for e in s.limb([(-12, 7), (22, -1), (62, 0.6), (104, -3.6), (150, -1), (198, -4), (250, -1.4), (306, -3.6), (366, -4.6)], 3.5, 0.62, shoots=12, down=1, land=(262, 340, 379, 350)): s.bud_at(*e, 3.0) if s.r.random() < 0.72 else s.bloom_at(e[0], e[1], s.r.uniform(6, 8.5))
    s.limb([(12, 2), (17, 10), (15, 18), (21, 26)], 1.2, 0.4)
    for b in [(-1, 1, 12, 1), (4, 10, 16), (15, 4, 12.5), (20, 23.5, 9.5), (13, 17, 8, 1), (60, 2, 9), (118, 1, 9.5), (128, -1.5, 7, 1), (192, 1.5, 8.5), (252, -1, 8), (330, -1, 6.5)]: s.bloom_at(*b)
    return s.make()
def front():
    s = Piece(76, 56, 38, 28, 5)
    s.limb([(-34, -12), (-22, -3), (-12, 7), (-1, 11), (9, 17)], 1.3, 0.5); s.limb([(-12, 7), (-13, 14), (-9, 20)], 0.8, 0.45)
    for b in [(-25, -7, 10, 1), (-17, 1, 16), (-6, 10.5, 13.5), (-20.5, 9.5, 9.5, 1), (-9, 19.5, 9), (4, 14.5, 8.5), (12, 18.5, 6.5)]: s.bloom_at(*b)
    return s.make()
if __name__ == '__main__':
    d = sys.argv[1] if len(sys.argv) > 1 else P; middle().save(d + '/bar-twig-mid.png'); end().save(d + '/bar-twig-end.png'); front().save(d + '/bar-twig-front.png')
