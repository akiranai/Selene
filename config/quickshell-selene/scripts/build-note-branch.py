#!/usr/bin/env python3
"""build-note-branch.py [folder] - the branch of the notification journal: assets/painted/note-bough, -stem, -side.png. The painted wood of the lock
screen (lock-twig*.png) laid on a line, a finer twig wound round it, shoots in the manner of the bar's twig (build-bar-twig.py). The bough leaves the
bar's twig under the bell and bends down into the stem; the stem repeats every 880 pixels, so it can be as long as the list. Twice the size on the screen.
Channels: r tone, g when it grows (how far along: bough / 800, stem (that - y + 32) / 128, side twigs / 128), b how far from the middle of its limb, a coverage.
The blossoms are no part of the pictures: where they sit is written to note-blossoms.js, shaders/note-bloom.vert opens them."""
import importlib.util, math, os, sys
import numpy as np
H = os.path.dirname(os.path.abspath(__file__))
def load(n): q = importlib.util.spec_from_file_location(n, H + '/build-' + n + '.py'); m = importlib.util.module_from_spec(q); q.loader.exec_module(m); return m
T, D = load('bar-twig'), load('dial-twig'); K, OUT, SS, STEP = T.K, T.OUT, T.SS, 0.12
PERIOD = 880
def line(y):        # how far the stem is off its line
    a = 2 * math.pi * y / PERIOD
    return 3.4 * math.sin(2 * a + 0.6) + 2.2 * math.sin(5 * a + 2.0) + 0.9 * math.sin(13 * a + 4.0)
def round_(y, k): a = 2 * math.pi * y / PERIOD; return line(y) + (4.6 + 1.2 * math.sin(3 * a + k)) * math.sin(9 * a + k)      # the finer twig winds round it

class Wood(T.Piece):
    def __init__(s, *a): super().__init__(*a); s.o, s.q = np.zeros_like(s.H), np.ones_like(s.H); s.now = 0.0; s.flowers = []; s.wood = []
    def dot(s, x, y, r):
        X, Y, R = (x + s.ox) * K, (y + s.oy) * K, r * K; x0, x1, y0, y1 = max(int(X - R - 1), 0), min(int(X + R + 2), s.w * K), max(int(Y - R - 1), 0), min(int(Y + R + 2), s.h * K)
        if x1 <= x0 or y1 <= y0: return
        yy, xx = np.ogrid[y0:y1, x0:x1]; e = np.sqrt((xx + 0.5 - X) ** 2 + (yy + 0.5 - Y) ** 2) / R; d = R * np.sqrt(np.maximum(1 - e * e, 0)); h = s.H[y0:y1, x0:x1]; m = d > h; h[m] = d[m]; s.o[y0:y1, x0:x1][m] = s.now; s.q[y0:y1, x0:x1][m] = e[m]
    # blossoms: x, y, size, view + 4 behind others + 8 stays a bud, direction, when
    def bud_at(s, x, y, a, d=2.6): s.flowers.append((x, y, d * 4.3, 8 + len(s.flowers) % 4, math.degrees(a), s.now + 3))
    def bloom_at(s, x, y, d, back=0, turn=None, lean=None, a=None):
        s.r.uniform(0, 360); lean = s.r.uniform(0.72, 1.0) if lean is None else lean; ax = s.r.uniform(0, 360)
        s.flowers.append((x, y, d * 1.10, (3 if lean < 0.76 else 2 if lean < 0.84 else int(ax) % 2) + 4 * back, -90 + (ax - 180) * 0.35 if a is None else math.degrees(a), s.now))
    def lay(s, c, name, x0, x1, thick, u, long, ends=(0, 0)):
        """the painting `name` between x0 and x1 on the line c. thick(t): how thick, u(t): where in the painting; its lit side is up, or left where the line goes down. long: how far it grows on its way"""
        t, a, mid, wide = wood(name, x0, x1); f = np.linspace(0, len(c) - 1, 2 * len(c)); c = np.stack([np.interp(f, np.arange(len(c)), c[:, k]) for k in (0, 1)], 1); n = len(c)
        X, Y, h, w = (c[:, 0] + s.ox) * K, (c[:, 1] + s.oy) * K, s.h * K, s.w * K; e = np.arange(n); j, k = np.minimum(e + 6, n - 1), np.maximum(e - 6, 0); dx, dy = X[j] - X[k], Y[j] - Y[k]; ln = np.hypot(dx, dy) + 1e-6; nx, ny = dy / ln, -dx / ln
        who, off = np.full((h, w), -1, np.int32), np.zeros((h, w), np.float32)        # for every pixel near the line: which point of it, how far off (to its right: above, or left of it)
        for m in range(int(8.5 * K * 1.6)):
            for g in ((m / 1.6, -m / 1.6) if m else (0.0,)):
                x, y = (X + nx * -g).astype(int), (Y + ny * -g).astype(int); ok = (x >= 0) & (x < w) & (y >= 0) & (y < h); x, y, v = x[ok], y[ok], e[ok]; free = who[y, x] < 0; who[y[free], x[free]] = v[free]; off[y[free], x[free]] = g / K
        py, px = np.nonzero(who >= 0); i = who[py, px]; d = off[py, px]; q = i / n; col = np.clip((u(q) * (a.shape[1] - 1)).astype(int), 0, a.shape[1] - 1); row = np.round(mid[col] - d * wide[col] / thick(q)).astype(int); ok = (row >= 0) & (row < a.shape[0])
        py, px, row, col, q, d = py[ok], px[ok], row[ok], col[ok], q[ok], d[ok]; o = [np.zeros((h, w), np.float32) for _ in range(4)]
        o[3][py, px] = a[row, col] * np.clip((8.5 - np.abs(d)) / 2, 0, 1) * (np.clip(q * n * 0.06 / ends[0], 0, 1) if ends[0] else 1) * (np.clip((1 - q) * n * 0.06 / ends[1], 0, 1) if ends[1] else 1)
        o[0][py, px] = np.clip(0.04 + 0.88 * t[row, col], 0, 1); o[1][py, px] = q * long; o[2][py, px] = np.clip(np.abs(d) * 2 / thick(q), 0, 1); return o
    def make(s, when):
        """when(o, y): what is written of the moment it grows, 0..1"""
        h = s.H; gy, gx = np.gradient(h); nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1); lam = (-gx * -0.42 + -gy * -0.80 + 0.45) * nz       # light from the upper left
        grain = np.asarray(T.Image.fromarray((s.n.random((h.shape[0] // 6, h.shape[1] // 46)) * 255).astype('uint8')).resize((h.shape[1], h.shape[0]), T.Image.BICUBIC), np.float32) / 255
        v = [np.clip(0.12 + 0.62 * np.clip(lam, 0, 1.2) + (grain - 0.5) * 0.22, 0.02, 0.92), s.o, s.q, (h > 0).astype(np.float32)]
        for t, o, q, a in s.wood: v = [t * a + v[0] * (1 - a), o * a + v[1] * (1 - a), q * a + v[2] * (1 - a), np.maximum(a, v[3])]
        v[1] = np.clip(when(v[1], (np.arange(h.shape[0])[:, None] + 0.5) / K - s.oy), 0, 1); f = lambda c: c.reshape(s.h * OUT, SS, s.w * OUT, SS).mean((1, 3)); aa = f(v[3]); res = [f(c * v[3]) / np.maximum(aa, 1e-4) for c in v[:3]] + [aa]
        return T.Image.fromarray((np.clip(np.stack(res, 2), 0, 1) * 255).round().astype('uint8'), 'RGBA')
_wood = {}
def wood(name, x0, x1):
    if (name, x0, x1) not in _wood: _wood[name, x0, x1] = D.painted(name, x0, x1, False)
    return _wood[name, x0, x1]
def shoot(s, x, y, a, L, r, bend=0.0):
    p = [(x, y)]; t0 = s.now
    for m in range(1, 5): a += bend / 4 + s.r.uniform(-0.10, 0.10); p.append((p[-1][0] + math.cos(a) * L / 4, p[-1][1] + math.sin(a) * L / 4))
    c = T.spline(p)
    for m, (u, v) in enumerate(c): s.now = t0 + m * STEP; s.dot(u, v, r + (0.48 - r) * (m / len(c)) ** 0.8)
    return p[-1][0], p[-1][1], a
def spray(s, x, y, a, L, much, t0):        # a side twig with what it carries
    r = s.r; s.now = t0; e = shoot(s, x, y, a, L, 1.15, r.uniform(-0.6, 0.6)); s.bud_at(*e, r.uniform(2.7, 3.3)) if r.random() > much else s.bloom_at(e[0], e[1], r.uniform(8, 11), a=e[2])
    if L > 17:
        for f, side in ((0.62, 1), (0.36, -1)):
            if r.random() < 0.72:
                m = (x + (e[0] - x) * f, y + (e[1] - y) * f); s.now = t0 + L * f; g = shoot(s, m[0], m[1], a + side * r.uniform(0.5, 0.9), L * r.uniform(0.25, 0.42), 0.8)
                s.bud_at(*g, r.uniform(2.4, 3)) if r.random() > much * 0.8 else s.bloom_at(g[0], g[1], r.uniform(6.5, 9), 1, a=g[2])

def bough(w=600, h=170):
    """0, 0 is where the stem begins, 150 under the bar; it comes from the right"""
    s = Wood(w, h, 56, 158, 31); r = s.r
    main = T.spline([(530, -160), (488, -151), (432, -140), (372, -144), (312, -133), (252, -138), (190, -128), (136, -130), (88, -120), (48, -100), (22, -72), (7, -38), (2, -14), (line(4), 4), (line(10), 10)])
    second = T.spline([(498, -155), (450, -148), (410, -137), (360, -150), (310, -129), (262, -143), (204, -124), (160, -136), (112, -121), (70, -118), (42, -90), (10, -66), (10, -34), (-4, -14), (round_(4, 1.1), 4), (round_(10, 1.1), 10)])
    long = float(np.hypot(*np.diff(main, axis=0).T).sum())
    back = s.lay(second, 'lock-twig-c.png', 260, 1000, lambda q: 2.0 + 0.9 * np.sin(q * 3.1), lambda q: 1 - q, long, (14, 9))
    front = s.lay(main, 'lock-twig.png', 60, 900, lambda q: np.interp(q, (0, 0.10, 0.55, 0.80, 1), (2.6, 4.6, 7.0, 7.2, 6.2)), lambda q: 1 - 0.96 * q, long, (10, 9))
    s.wood = [back, front]; n = len(main); at = lambda t: main[min(n - 1, int(t * n))]
    for t, a, L, m in ((0.07, 112, 13, 0.4), (0.15, 124, 16, 0.2), (0.24, 108, 12, 0.3), (0.32, 122, 17, 0.5), (0.41, 110, 13, 0.2), (0.49, 122, 18, 0.4), (0.57, 112, 13, 0.2), (0.62, 206, 17, 0.5), (0.68, 192, 27, 0.6), (0.735, 178, 34, 0.4), (0.78, 206, 24, 0.7), (0.82, 166, 36, 0.4), (0.88, 190, 28, 0.6), (0.93, 158, 30, 0.3)):
        x, y = at(t); spray(s, x, y, math.radians(a + r.uniform(-8, 8)), L, m, t * long)
    for t, dx, dy, d, b in ((0.035, 2, 3, 10, 0), (0.12, 0, 2, 11.5, 0), (0.13, 8, 5, 8, 1), (0.255, 0, 1, 9.5, 0), (0.335, 0, 3, 12.5, 0), (0.35, 9, 0, 8, 1), (0.47, 0, 2, 10, 0), (0.555, 0, 1, 11.5, 0), (0.572, 7, 6, 8, 1),
                            (0.64, 2, -2, 13, 0), (0.668, -3, 5, 18, 0), (0.692, -11, -5, 14, 1), (0.70, 9, 9, 11, 0), (0.725, -6, 1, 12.5, 0), (0.785, 0, 0, 11, 0), (0.835, -4, 0, 15, 0), (0.852, 7, 5, 9, 1), (0.862, -10, 6, 9, 0), (0.935, 0, 0, 10.5, 0), (0.975, 1, 1, 13.5, 0), (0.985, -6, 6, 9, 1)):
        x, y = at(t); s.now = t * long; s.bloom_at(x + dx, y + dy, d, b)
    s.long = long; return s, s.make(lambda o, y: o / 800)

def stem(w=124):
    m = 12; s = Wood(w, PERIOD + 2 * m, 70, m, 47); r = s.r; ys = np.arange(-m * 10, (PERIOD + m) * 10) / 10.0
    main, second = np.array([(line(y), y) for y in ys]), np.array([(round_(y, 1.1), y) for y in ys]); y_ = lambda q: ys[0] + q * (ys[-1] - ys[0]); long = PERIOD + 2 * m
    fold = lambda q: np.abs(((y_(q) / PERIOD + 0.5) % 1.0) * 2 - 1)           # there and back again: no seam where it repeats
    back = s.lay(second, 'lock-twig-c.png', 420, 1000, lambda q: 2.3 + 0.5 * np.sin(2 * math.pi * 4 * y_(q) / PERIOD), lambda q: fold(q), long)
    front = s.lay(main, 'lock-twig-b.png', 150, 960, lambda q: 5.7 + 0.5 * np.sin(2 * math.pi * 3 * y_(q) / PERIOD + 1), lambda q: 1 - fold(q), long)
    for v in (back, front): v[1] -= m
    over = np.repeat((np.cos(2 * math.pi * 9 * (np.arange((PERIOD + 2 * m) * K) / K - m) / PERIOD + 1.1) > 0)[:, None], w * K, 1)      # now before it, now behind it
    s.wood = [[*back[:3], back[3] * ~over], front, [*back[:3], back[3] * over]]
    y, side_ = 34.0, -1
    while y < PERIOD - 30:
        out = side_ < 0; a = math.radians((180 - r.uniform(24, 62)) if out else r.uniform(36, 60)); spray(s, line(y), y, a, r.uniform(20, 42) if out else r.uniform(9, 15), 0.42, y)
        if r.random() < 0.42: yy = y + r.uniform(-8, 8); s.now = yy; s.bloom_at(line(yy) + r.uniform(-3, 1), yy, r.uniform(8.5, 13))
        y += r.uniform(20, 40); side_ = 1 if side_ < 0 and r.random() < 0.40 else -1
    im = s.make(lambda o, y: (o - y + 32) / 128); return s, im.crop((0, m * OUT, im.width, (PERIOD + m) * OUT))

SIDE = (100, 64)      # one side twig: the stem is at 8, 30; what it holds has its middle at 52, 30
def side(k):
    """a twig of the stem that holds the round glass of a notification: under it and up on its other side; a fork reaches to its shoulder, where the blossom sits. k 4: one from which a day's moon hangs"""
    s = Wood(*SIDE, 8, 30, 90 + k); r = s.r; j = lambda v: r.uniform(-v, v)
    if k == 4:
        c = T.spline([(-3, -7), (7, -13), (20, -17.5), (34, -19), (48, -18.5), (60, -14), (69, -8)]); n = len(c)
        for i, (x, y) in enumerate(c): t = i / n; s.now = i * STEP; s.dot(x, y + 0.35 * math.sin(i * 0.05), (1.75 - 1.2 * t ** 0.8) * (1 + 0.10 * math.sin(i * 0.031)))
        for i in range(0, 60): s.now = 48 + i * 0.1; s.dot(44 + 0.15 * math.sin(i * 0.2), -18.6 + i * 0.1, 0.42)      # its thread
        for t, a, L in ((0.22, -70, 9), (0.48, 62, 8), (0.80, -48, 9)): x, y = c[int(t * n)]; s.now = t * n * STEP; e = shoot(s, x, y, math.radians(a), L, 0.7, 0.4); s.bud_at(*e, 2.6)
        s.now = n * STEP; s.bud_at(69, -8, 0.7, 3.0)
        for x, y, d, b in ((18, -17, 9.5, 0), (25.5, -15, 7, 1), (59, -14, 7.5, 0)): s.now = x + 6; s.bloom_at(x, y, d, b)
        return s, s.make(lambda o, y: o / 128)
    R = 19.2; round_it = [(44 + (R + j(0.5)) * math.cos(math.radians(a)), (R + j(0.5)) * math.sin(math.radians(a))) for a in ((160, 128, 95, 62, 30, 4), (156, 124, 90, 58, 34), (162, 130, 98, 66, 34, 10, -12), (158, 122, 88, 56, 26, 2))[k]]
    start = [(-3, -15 + j(1.5)), (5, -10 + j(1.5)), (15, -2 + j(1.2))]; c = T.spline(start + round_it); n = len(c); wob = np.sin(np.arange(n) * 0.045 + k) * 0.3
    knots = [(r.uniform(0.1, 0.9), r.uniform(0.2, 0.4)) for _ in range(5)]
    for i, (x, y) in enumerate(c):
        t = i / n; rad = (2.05 - 1.5 * t ** 0.75) * (1 + 0.10 * math.sin(i * 0.027 + k))
        for a, g in knots: rad *= 1 + g * math.exp(-((t - a) * n * 0.12 / 1.4) ** 2)
        s.now = i * STEP; s.dot(x, y + wob[i], max(rad, 0.5))
    m = c[int(0.13 * n)]; f = T.spline([m, (m[0] + 8, m[1] - 5 + j(1)), (27, -13.5)])                 # the fork to its shoulder
    for i, (x, y) in enumerate(f): s.now = (0.13 * n + i) * STEP; s.dot(x, y, 1.05 - 0.5 * i / len(f))
    s.now = n * STEP; s.bud_at(*c[-1], math.atan2(*(c[-1] - c[-12])[::-1]), 3.1)
    for t, a, L in (((0.42, 118, 9), (0.72, 40, 8)), ((0.36, 140, 10), (0.60, 96, 9), (0.86, 8, 7)), ((0.50, 108, 8), (0.80, 14, 8)), ((0.33, 150, 9), (0.66, 64, 9)))[k]:
        x, y = c[int(t * n)]; s.now = t * n * STEP; e = shoot(s, x, y, math.radians(a), L, 0.75, j(0.6)); s.bud_at(*e, r.uniform(2.4, 2.9))
    for t, off, d, b in (((0.20, 1, 9, 0), (0.56, 1.5, 8.5, 0)), ((0.24, 0, 10, 0), (0.29, 3.5, 7, 1)), ((0.22, 1, 8.5, 0), (0.66, 1, 9, 0), (0.71, 3, 6.5, 1)), ((0.19, 0, 9.5, 0), (0.48, 2, 8, 0)))[k]:
        x, y = c[int(t * n)]; s.now = t * n * STEP; s.bloom_at(x, y + off, d, b)
    return s, s.make(lambda o, y: o / 128)

if __name__ == '__main__':
    d = sys.argv[1] if len(sys.argv) > 1 else T.P
    B, b = bough(); S, t = stem(); E = [side(k) for k in range(5)]; b.save(d + '/note-bough.png', optimize=True); t.save(d + '/note-stem.png', optimize=True)
    all_ = T.Image.new('RGBA', (E[0][1].width * 5, E[0][1].height)); [all_.paste(p, (i * p.width, 0)) for i, (_, p) in enumerate(E)]; all_.save(d + '/note-side.png', optimize=True)
    f = lambda v: '[' + ', '.join('[%.1f, %.1f, %.1f, %d, %d, %d]' % (*q[:4], ((q[4] + 180) % 360) - 180, max(0, q[5])) for q in sorted(v, key=lambda q: -(q[3] // 4 % 2))) + ']'
    S.flowers = [(q[0] - line(q[1]), *q[1:]) for q in S.flowers]       # the stem moves with the list: seen from its line; the others from the corner of their picture
    for e in [B] + [e for e, _ in E]: e.flowers = [(q[0] + e.ox, q[1] + e.oy, *q[2:]) for q in e.flowers]
    js = '.pragma library\n// Where the blossoms of the notification journal\'s branch sit: x, y, size, view (+ 4: behind others, + 8: stays a bud), direction of its stalk, when it\n// has its turn (how far along). At most 68 of the bough and 68 of the stem (every %d pixels again), 8 of a side twig. Written by scripts/build-note-branch.py.\n' % PERIOD
    js += 'var length = %d\nvar bough = %s\nvar stem = %s\nvar sides = [\n%s\n]\n' % (B.long, f(B.flowers), f(S.flowers), ',\n'.join('    ' + f(e.flowers) for e, _ in E))
    open(os.path.join(d, 'note-blossoms.js') if len(sys.argv) > 1 else T.P + '../../note-blossoms.js', 'w').write(js); print(round(B.long), len(B.flowers), len(S.flowers), [len(e.flowers) for e, _ in E])
