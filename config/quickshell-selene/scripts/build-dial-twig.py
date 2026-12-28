#!/usr/bin/env python3
"""build-dial-twig.py [folder] - the twigs that are the control lines (volume, brightness, microphone), laid out straight: assets/painted/dial-twig.png;
shaders/dial-twig.vert lays them round the clock. The stems are the painted wood of the lock screen (lock-twig*.png), put on a line of their own and
made thinner towards the end; the side twigs are drawn to match. The first part, before nothing per cent, leads in from behind the rim of the clock.
Channels: r tone, g when it grows, b how far from the middle of its limb (a limb is thin at first), a coverage.
Also writes down where the blossoms sit (twig-blossoms.js, read by overlays/TwigLine.qml)."""
import math, os, random, sys
import numpy as np
from PIL import Image
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'painted', '')
L = 200 * math.radians(100)                 # the length of the line
W, H, X0, Y0 = 432, 60, 74, 36              # units of a strip; where the line begins in it (y: outside is up)
OUT, SS = 3, 4; K = OUT * SS                # pixels of the picture for one unit, supersampling
blur = lambda v, n: np.convolve(np.pad(v, n, 'edge'), np.ones(2 * n + 1) / (2 * n + 1), 'valid')
def spline(pts, step=0.08):
    p = [np.array(q, float) for q in pts]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.hypot(*(p[i + 1] - p[i])) / step)); t = np.arange(n)[:, None] / n; a, b, c, d = p[i - 1:i + 3]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out)

def painted(name, x0, x1, turned):
    """the wood of a painting: tone and coverage four times as large, the middle and the thickness of its stem for every column"""
    im = Image.open(P + name).convert('RGBA').crop((x0, 0, x1, 132)); v = np.asarray(im, np.float32) / 255; q = 4; size = (im.width * q, im.height * q)
    big = lambda c: np.clip(np.asarray(Image.fromarray(c).resize(size, Image.LANCZOS)), 0, 1); a = big(v[..., 3]); t = big(v[..., 0] * v[..., 3]) / np.maximum(a, 1e-3)
    if turned: a, t = a[::-1], t[::-1]
    mid, thick, last = [], [], None
    for x in range(a.shape[1]):
        c = np.flatnonzero(np.diff(np.concatenate([[0], (a[:, x] > 0.45).astype(int), [0]]))); runs = [(c[k], c[k + 1]) for k in range(0, len(c), 2)]
        if runs: b = max(runs, key=lambda r: r[1] - r[0] - (0 if last is None else 1.2 * abs((r[0] + r[1]) / 2 - last))); last = (b[0] + b[1]) / 2; thick.append(b[1] - b[0])
        else: thick.append(thick[-1] if thick else 40)
        mid.append(last if last is not None else a.shape[0] / 2)
    calm = lambda v, n: np.median(np.lib.stride_tricks.sliding_window_view(np.pad(np.array(v, float), n, 'edge'), 2 * n + 1), axis=1)      # a side twig that begins here is no bend of the stem
    return t, a, blur(calm(mid, 64), 44), blur(calm(thick, 64), 90)

class Twig:
    def __init__(s, seed, plan):
        s.h = np.zeros((H * K, W * K), np.float32); s.o = np.zeros_like(s.h); s.q = np.ones_like(s.h); s.r = random.Random(seed); s.n = np.random.default_rng(seed); s.flowers = []; s.lamp = plan['lamp']
        # the stem: every column of the strip takes its column of the painting
        t, a, mid, thick = painted(*plan['wood'], s.lamp < 0); n = W * K; u = np.arange(n) / n; x = (np.arange(n) + 0.5) / K - X0; src = np.clip((u * (a.shape[1] - 1)).astype(int), 0, a.shape[1] - 1)
        own = mid - blur(mid, 1500); own = own[src] / np.abs(own).max(); px, py = np.array(plan['bends']).T; s.x = x
        s.y = (blur(np.interp(x, px, py), 5 * K) - own * plan['own'] * (-1 if s.lamp < 0 else 1)) * np.clip((x + 60) / 60, 0, 1) * np.clip((L + 8 - x) / 40, 0.2, 1)
        d = np.interp(x, plan['thick'][0], plan['thick'][1]); f = thick[src] / d                                                    # pixels of the painting for a unit across
        yy = (Y0 - (np.arange(H * K) + 0.5) / K)[:, None] - s.y[None]; row = np.round(mid[src][None] - yy * f[None]).astype(int); ok = (row >= 0) & (row < a.shape[0]); row = np.clip(row, 0, a.shape[0] - 1)
        s.stem = [np.where(ok, z[row, src[None]], 0) for z in (t, a)]
        if 'bark' in plan:                                                       # the streaks of another painting laid over it
            name, x0, x1, much = plan['bark']; t1, a1, m1, k1 = painted(name, x0, x1, s.lamp < 0); c1 = np.clip((u * (a1.shape[1] - 1)).astype(int), 0, a1.shape[1] - 1); r1 = np.clip(np.round(m1[c1][None] - yy * (k1[c1] / d)[None]).astype(int), 0, a1.shape[0] - 1)
            w = much * a1[r1, c1[None]] * np.clip((d[None] / 2 - np.abs(yy)) / 0.5, 0, 1); s.stem[0] = s.stem[0] * (1 - w) + t1[r1, c1[None]] * w
        s.stem[1] = s.stem[1] * np.clip((L + 7 - x) / 3, 0, 1) * np.clip((13 - np.abs(yy)) / 4, 0, 1); s.far = np.clip(np.abs(yy) / (d[None] / 2), 0, 1); s.reach = 0.80 * (u[None] + np.maximum(np.abs(yy) - d[None] / 2, 0) / W)
        for sh in plan['shoots']: s.shoot(*sh)
        for w in plan['umbels']: s.umbel(*w)
        for v in plan['sits']: s.spur(*v)
        for b in plan['buds']: s.spur(*b)
    def dot(s, x, y, r, when):
        X, Y, R = (x + X0) * K, (Y0 - y) * K, r * K; x0, x1, y0, y1 = max(0, int(X - R - 1)), min(W * K, int(X + R + 2)), max(0, int(Y - R - 1)), min(H * K, int(Y + R + 2))
        if x1 <= x0 or y1 <= y0: return
        yy, xx = np.ogrid[y0:y1, x0:x1]; e = np.sqrt((xx + 0.5 - X) ** 2 + (yy + 0.5 - Y) ** 2) / R; d = R * np.sqrt(np.maximum(1 - e * e, 0)); h = s.h[y0:y1, x0:x1]; m = d > h; h[m] = d[m]; s.o[y0:y1, x0:x1][m] = when; s.q[y0:y1, x0:x1][m] = e[m]
    def limb(s, pts, r0, r1, t0, t1, rough=0.10):
        c = spline(pts); n = len(c); wob = np.cumsum(s.n.normal(0, 1, n)); wob -= np.linspace(wob[0], wob[-1], n); wob = np.convolve(wob, np.ones(40) / 40, 'same'); wob /= np.abs(wob).max() + 1e-6; knots = [(s.r.uniform(0.15, 0.9), s.r.uniform(0.15, 0.40)) for _ in range(int(n * 0.08 / 9))]
        for i in range(0, n, 2):
            t = i / n; r = (r0 + (r1 - r0) * t ** 0.72) * (1 + rough * (0.6 * math.sin(i * 0.021) + 0.5 * math.sin(i * 0.0093 + 2)))
            for k, g in knots: r *= 1 + g * rough * 5 * math.exp(-((t - k) * n * 0.08 / 1.5) ** 2)
            s.dot(c[i, 0], c[i, 1] + 0.55 * wob[i] * min(1, r0 / 3), max(r, 0.40), t0 + (t1 - t0) * t)
        return c
    def at(s, x): i = int(np.argmin(np.abs(s.x - x))); return (x, s.y[i]), 0.80 * i / len(s.x)
    def flower(s, x, y, ang, d, view, when): s.flowers.append([round(max(x, 0) / L, 4), round(y, 2), round(d * 1.14, 1) if d > 7.5 else d, view, round(math.degrees(ang))])
    def shoot(s, x, ang, length, bend, flowers):       # a longer side twig, leaning the way the twig grows; its blossoms: [how far along, side, size, view]
        (bx, by), w = s.at(x); a = math.radians(ang); q = [(bx, by)]; m = 5
        for k in range(m): a += math.radians(bend) / m + s.r.uniform(-0.13, 0.13); q.append((q[-1][0] + math.cos(a) * length / m, q[-1][1] + math.sin(a) * length / m))
        c = s.limb(q, 1.55, 0.60, w, w + 0.10, 0.10)
        for f, side, d, view in flowers:
            i = min(len(c) - 2, int(f * (len(c) - 1))); dx, dy = c[min(len(c) - 1, i + 8)] - c[max(0, i - 8)]; b = math.atan2(dy, dx) + math.radians(62) * side; ln = 0 if side == 0 else 3.4
            e = c[i] + np.array([math.cos(b), math.sin(b)]) * ln
            if ln: s.limb([c[i], (c[i] + e) / 2 + s.n.normal(0, 0.2, 2), e], 0.66, 0.45, w + 0.10 * f, w + 0.10 * f + 0.03, 0.05)
            s.flower(e[0], e[1], b, d, view, w)
    def umbel(s, x, side, spur, flowers):              # several blossoms from one place: [angle, length of the stem, size, view]
        (bx, by), w = s.at(x); a = math.radians(90 * side + s.r.uniform(-14, 14)); e = (bx + math.cos(a) * (spur + 1.5), by + math.sin(a) * (spur + 1.5)); s.limb([(bx, by), ((bx + e[0]) / 2, (by + e[1]) / 2), e], 1.5, 1.1, w, w + 0.03, 0.12)
        for ang, ln, d, view in flowers:
            b = math.radians(ang); m = (e[0] + math.cos(b) * ln * 0.55 + s.r.uniform(-0.5, 0.5), e[1] + math.sin(b) * ln * 0.55); q = (e[0] + math.cos(b) * ln, e[1] + math.sin(b) * ln); s.limb([e, m, q], 0.64, 0.45, w + 0.03, w + 0.07, 0.05); s.flower(q[0], q[1], b, d, view, w)
    def spur(s, x, ang, ln, d, view=2):                  # one on a tiny stem; a small one stays half closed
        (bx, by), w = s.at(x); b = math.radians(ang); ln += 1.2; q = (bx + math.cos(b) * ln, by + math.sin(b) * ln); s.limb([(bx, by), ((bx + q[0]) / 2, (by + q[1]) / 2), q], 0.80, 0.46, w, w + 0.04, 0.05); s.flower(q[0], q[1], b, d, view, w)
    def make(s):
        noise = lambda a, b: np.asarray(Image.fromarray((s.n.random((H * K // a, W * K // b)) * 255).astype('uint8')).resize((W * K, H * K), Image.BICUBIC), np.float32) / 255 - 0.5
        h = s.h; gy, gx = np.gradient(h); q = 1 / np.sqrt(gx * gx + gy * gy + 1); lit = np.clip((-gx * -0.30 + -gy * -0.80 * s.lamp + 0.50) * q, 0, 1); tone = np.clip(0.06 + 0.92 * lit ** 1.25 + 0.16 * noise(6, 40), 0, 1); a = (s.h > 0).astype(np.float32)
        t, b = s.stem; ab = b + a * (1 - b); put = lambda up, low: (up * b + low * a * (1 - b)) / np.maximum(ab, 1e-4); f = lambda v: v.reshape(H * OUT, SS, W * OUT, SS).mean((1, 3)); aa = f(ab); g = lambda v: f(v * ab) / np.maximum(aa, 1e-4)
        return np.stack([g(put(t, tone)), g(put(s.reach, s.o)), g(put(s.far, s.q)), aa], 2)
# what stands where. wood: which painting, from where to where; bark: another one whose streaks are laid over it, and how strongly; own: how much of its own bends it keeps; bends: what is added to them; thick: at which places how thick;
# lamp: the side the light falls on (1 outside, -1 inside, where the moon is). Inside the line there is little room (names, numbers), outside about
# 28 units up to the enamel band
PLANS = [
 dict(wood=('lock-twig.png', 44, 1050), own=5.0, bends=[(0, 0), (349, 0)], lamp=1, thick=((-74, 0, 120, 250, 356), (9.6, 8.0, 6.2, 4.0, 1.7)),
      shoots=[(34, 50, 21, -24, [(1.0, 0, 13.5, 0), (0.62, 1, 10, 2), (0.45, -1, 8.5, 3)]), (128, 46, 25, -30, [(1.0, 0, 13, 1), (0.70, 1, 11.5, 2), (0.38, 1, 9, 3)]), (226, 44, 22, -26, [(1.0, 0, 12.5, 0), (0.6, 1, 9.5, 3)]), (306, 42, 16, -20, [(1.0, 0, 10.5, 2)])],
      umbels=[(10, 1, 2.6, [(118, 7.5, 12.5, 1), (66, 6, 10, 3)]), (84, 1, 2.6, [(124, 7, 11.5, 2), (80, 9.5, 14.5, 0), (40, 6.5, 10, 3)]), (182, 1, 2.6, [(116, 8, 13.5, 1), (66, 7, 10.5, 2)]), (268, 1, 2.4, [(112, 7, 12, 0), (60, 6, 9.5, 3)]), (336, 1, 2, [(98, 6, 10, 1)])],
      sits=[(3, -75, 2.2, 8.5, 2), (23, 95, 2.4, 9.5, 1), (62, 100, 2.0, 10.5, 0), (72, -80, 2.4, 8, 3), (108, 85, 1.4, 11, 1), (118, -95, 2.6, 8.5, 2), (164, 80, 2.2, 9.5, 0), (198, -80, 2.2, 8, 3), (208, 95, 2.0, 10, 1), (250, 85, 1.8, 9, 2), (290, 95, 1.6, 9, 0), (324, 85, 1.6, 8, 3)],
      buds=[(48, -64, 5.0, 6), (152, 70, 6.0, 6.5), (242, -58, 4.5, 5.5), (284, 70, 5.5, 6), (318, -60, 4.2, 5)]),
 dict(wood=('lock-twig-c.png', 52, 1050), bark=('lock-twig.png', 60, 700, 0.72), own=2.0, bends=[(-30, 0), (24, 2.6), (62, -1.2), (104, -3.8), (150, 0.4), (186, 3.6), (232, 1.4), (270, -3.2), (312, -0.6), (340, 1.6)], lamp=-1, thick=((-74, 0, 120, 250, 356), (9.8, 8.2, 6.2, 4.2, 1.8)),
      shoots=[(22, 50, 23, -26, [(1.0, 0, 13, 1), (0.6, 1, 11, 2), (0.36, 1, 8.5, 3)]), (106, 52, 20, -28, [(1.0, 0, 13.5, 0), (0.55, -1, 9, 3)]), (190, 46, 26, -30, [(1.0, 0, 12.5, 2), (0.72, 1, 11.5, 1), (0.42, 1, 9, 3)]), (292, 46, 18, -22, [(1.0, 0, 11.5, 0), (0.55, 1, 9, 2)])],
      umbels=[(2, 1, 2.4, [(104, 6.5, 11.5, 0), (150, 6, 9, 3)]), (66, 1, 2.8, [(120, 8, 13, 1), (72, 7.5, 10.5, 2)]), (148, 1, 2.6, [(126, 7, 11, 2), (84, 9, 14, 0), (44, 6, 9.5, 3)]), (242, 1, 2.6, [(114, 8, 13, 1), (62, 6.5, 10, 2)]), (328, 1, 2, [(108, 6, 10, 1), (58, 5, 8, 3)])],
      sits=[(12, -80, 2.4, 8.5, 2), (36, 90, 2.0, 10, 0), (52, -95, 2.2, 8, 3), (84, 85, 1.8, 10.5, 1), (96, -80, 2.4, 8.5, 2), (124, 95, 1.8, 10, 0), (166, 85, 1.8, 10, 1), (178, -90, 2.4, 8, 3), (222, 90, 1.8, 9.5, 0), (262, 85, 1.8, 9, 2), (278, -85, 2.0, 7.5, 3), (312, 90, 1.6, 8.5, 1)],
      buds=[(74, -62, 4.8, 5.5), (92, 72, 6.0, 6.5), (172, 68, 5.8, 6), (226, -60, 4.6, 5.5), (270, 72, 5.4, 6)]),
 dict(wood=('lock-twig.png', 100, 1050), own=3.2, bends=[(-30, 0), (18, -2.4), (48, 2.2), (96, 3.0), (138, -1.6), (176, -3.2), (238, 1.8), (284, 3.0), (318, -1.0), (345, 0.6)], lamp=-1, thick=((-74, 0, 120, 250, 356), (9.8, 8.2, 6.2, 4.2, 1.8)),
      shoots=[(46, 50, 24, -28, [(1.0, 0, 13.5, 0), (0.64, 1, 11, 1), (0.38, 1, 9, 3)]), (142, 46, 22, -24, [(1.0, 0, 12.5, 1), (0.6, 1, 10, 2)]), (236, 48, 24, -30, [(1.0, 0, 13, 0), (0.62, 1, 10.5, 2), (0.4, -1, 8.5, 3)]), (314, 42, 15, -18, [(1.0, 0, 10.5, 1)])],
      umbels=[(16, 1, 2.6, [(116, 7.5, 12.5, 1), (64, 6.5, 10, 2)]), (104, 1, 2.8, [(122, 7.5, 12, 2), (78, 9, 14, 0), (38, 6.5, 9.5, 3)]), (200, 1, 2.6, [(118, 8, 13, 1), (68, 7, 10.5, 3)]), (282, 1, 2.4, [(108, 7, 11.5, 0), (58, 6, 9, 2)]), (340, 1, 2, [(92, 6, 9.5, 1)])],
      sits=[(4, 95, 2.2, 9.5, 0), (28, -80, 2.4, 8.5, 2), (34, 90, 1.8, 10, 1), (64, 85, 1.8, 10.5, 0), (82, -90, 2.4, 8, 3), (126, 90, 1.8, 10.5, 1), (134, -80, 2.2, 8, 2), (164, 85, 1.8, 10, 0), (184, -85, 2.2, 8, 3), (222, 90, 1.8, 10, 1), (262, 85, 1.8, 9, 2), (298, 90, 1.6, 9, 0), (326, -80, 1.8, 7, 3)],
      buds=[(72, -60, 4.8, 5.5), (92, 72, 5.8, 6), (174, 72, 5.8, 6), (254, -62, 4.6, 5.5), (272, 70, 5.4, 6), (304, -58, 4.2, 5)]),
]
if __name__ == '__main__':
    d = sys.argv[1] if len(sys.argv) > 1 else P; T = [Twig(70 + i, p) for i, p in enumerate(PLANS)]
    Image.fromarray((np.clip(np.concatenate([t.make() for t in T]), 0, 1) * 255).round().astype('uint8'), 'RGBA').save(d + '/dial-twig.png', optimize=True)
    for t in T: t.flowers.sort(key=lambda f: f[0])
    js = '.pragma library\n// Where the blossoms of the control lines sit: how far along, how far off the line, how large, which view, direction of the stem (at most 40\n// a twig, shaders/dial-bloom.vert); and how far off the line the wood itself is, at 40 places from nothing to all.\n// Written by scripts/build-dial-twig.py.\nvar twigs = [\n'
    js += ',\n'.join('    [' + ', '.join('[%s, %s, %s, %d, %d]' % tuple(f) for f in t.flowers) + ']' for t in T) + '\n]\nvar wood = [\n' + ',\n'.join('    [' + ', '.join('%.2f' % np.interp(L * k / 39, t.x, t.y) for k in range(40)) + ']' for t in T) + '\n]\n'
    open(os.path.join(d, 'twig-blossoms.js') if len(sys.argv) > 1 else P + '../../twig-blossoms.js', 'w').write(js); print([len(t.flowers) for t in T])
