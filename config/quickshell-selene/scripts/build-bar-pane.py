#!/usr/bin/env python3
"""build-bar-pane.py [folder] - the blossoming twigs of the bar's three panes (assets/painted/bar-pane-left, -moon, -right.png: each grows out of the
rim of its pane; -front.png: the blossoms before the moon), drawn as those of the strip (build-bar-twig.py); shaders/bar-pane-twig.frag colours them."""
import importlib.util, math, os, sys
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); q = importlib.util.spec_from_file_location('twig', H + '/build-bar-twig.py'); T = importlib.util.module_from_spec(q); q.loader.exec_module(T)
Piece, spline = T.Piece, T.spline

# a pane is 2 * R high with round ends; its rim is the line the twigs grow out of and come back to
R, SAG = 14.0, 1.5
def sag(x): x = np.clip(np.asarray(x, float) / 44, 0, 1); return SAG * x * x * (3 - 2 * x)      # a pane is a little slimmer between its ends (shaders/bar-pane.frag)
def rim(up, down, step=0.12):
    """the rim of the left end: `up` px along the top towards the end, round it, `down` px along the bottom. Points, the way outward, the way gone"""
    a = np.arange(up, 0, -step); b = np.arange(0, math.pi * R, step) / R; c = np.arange(0, down, step)
    p = np.concatenate([np.stack([a, sag(a) - R], 1), np.stack([-np.sin(b) * R, -np.cos(b) * R], 1), np.stack([c, R - sag(c)], 1)])
    n = np.concatenate([np.stack([a * 0, a * 0 - 1], 1), np.stack([-np.sin(b), -np.cos(b)], 1), np.stack([c * 0, c * 0 + 1], 1)])
    return p, n, np.arange(len(p)) * step
def through(s, marks):
    """a soft line through (way, value)"""
    k = np.array(marks, float); return np.interp(s, *spline([(a, b) for a, b in k], 0.5).T)
def wood(piece, p, n, off, r, rough=0.10):
    """wood along a line: off = how far outside of it, r = half its thickness"""
    q = p + n * off[:, None]; w = np.cumsum(piece.n.normal(0, 1, len(q))); w -= np.linspace(w[0], w[-1], len(q)); w = 0.35 * w / (np.abs(w).max() + 1e-6)
    for i in range(0, len(q), 2): piece.dot(q[i, 0], q[i, 1] + w[i], max(0.42, r[i] * (1 + rough * math.sin(i * 0.031) * 0.6 + rough * 0.5 * math.sin(i * 0.013 + 2))))
    return q
def spur(piece, at, way, long, bend=0.0, r=0.8, buds=1):
    """a short side twig from `at`, `way` in degrees (0 right, 90 down); a bud at its tip"""
    a = math.radians(way); q = [tuple(at)]
    for m in range(4): q.append((q[-1][0] + math.cos(a) * long / 4, q[-1][1] + math.sin(a) * long / 4)); a += math.radians(bend) / 4
    c = spline(q)
    for m, (u, v) in enumerate(c): piece.dot(u, v, r + (0.56 - r) * m / len(c))
    if buds: piece.bud_at(q[-1][0], q[-1][1], a, 2.5)
    if buds > 1:
        m = int(len(c) * 0.55); b = a - math.radians(38) * (1 if bend < 0 else -1); e = (c[m][0] + math.cos(b) * 2.2, c[m][1] + math.sin(b) * 2.2)
        for k in range(12): piece.dot(c[m][0] + (e[0] - c[m][0]) * k / 11, c[m][1] + (e[1] - c[m][1]) * k / 11, 0.55)
        piece.bud_at(e[0], e[1], b, 2.0)
    return q[-1]
def twice(top, below):
    """the twig, and under it its wood alone: shaders/bar-pane-twig.frag goes over to that where the wood ends on a short pane"""
    im = Image.new('RGBA', (top.width, top.height * 2)); im.paste(top, (0, 0)); im.paste(below, (0, top.height)); return im
def at_way(q, s, w): return q[min(len(q) - 1, int(np.searchsorted(s, w)))]

def left():
    t = Piece(300, 50, 34, 19, 31, 0.26); p, n, s = rim(74, 262); E = 74 + math.pi * R      # E: where the bottom begins
    off = through(s, [(0, 0), (16, 0.2), (34, -0.9), (52, 1.0), (70, -0.5), (86, 1.2), (100, 0.3), (E + 4, 1.3), (E + 22, -0.6), (E + 46, 1.0), (E + 74, -0.7), (E + 104, 0.9), (E + 140, -0.5), (E + 180, 0.6), (E + 225, -0.2), (E + 262, 0)])
    r = through(s, [(0, 0.42), (22, 0.70), (50, 1.25), (76, 1.8), (98, 2.25), (E + 2, 2.25), (E + 30, 1.65), (E + 80, 1.2), (E + 150, 0.88), (E + 215, 0.62), (E + 262, 0.42)])
    q = wood(t, p, n, off, r)
    # a thinner one winds round it
    w = np.clip((s - 26) / 30, 0, 1) * np.clip((E + 74 - s) / 40, 0, 1); wood(t, p, n, off + 2.9 * np.sin((s - 30) / 9.5) * w, 0.40 + 0.34 * w, 0)
    bare = t.make(); f = lambda k: at_way(q, s, k)
    spur(t, f(40), 205, 9, -40); spur(t, f(E - 13), 128, 11, -50, 0.85, 2); spur(t, (-7.5, 14.5), 82, 7, 0, 0.8, 0); spur(t, f(E + 54), 38, 17, -46, 0.85, 2); spur(t, f(E + 152), 40, 13, -44, 0.75)
    for b in [(-14.5, 5.5, 8.5, 1), (-9.5, 12.5, 12.5), (-18, 13.5, 8.6), (0.5, 15.8, 9.4), (-6, 22, 8), (9, 16.4, 6.6, 1), (-13.8, -4.6, 6.8), (52, 14.4, 6.2, 1), (58, 15.4, 8.4), (150, 14, 5.6, 1), (155.5, 14.8, 7)]: t.bloom_at(*b)
    return twice(t.make(), bare)
def right():
    t = Piece(300, 50, 266, 19, 47, 0.26); p, n, s = rim(58, 262); p, n = p * (-1, 1), n * (-1, 1); E = 58 + math.pi * R
    off = through(s, [(0, 0), (14, 0.3), (32, -0.8), (50, 0.9), (66, 0.2), (80, 1.3), (E - 6, 0.4), (E + 12, 1.2), (E + 34, -0.7), (E + 60, 0.9), (E + 92, -0.6), (E + 128, 0.8), (E + 170, -0.4), (E + 214, 0.4), (E + 262, 0)])
    r = through(s, [(0, 0.42), (20, 0.70), (44, 1.2), (66, 1.75), (E - 10, 2.2), (E + 6, 2.1), (E + 36, 1.55), (E + 90, 1.15), (E + 150, 0.86), (E + 215, 0.62), (E + 262, 0.42)])
    q = wood(t, p, n, off, r)
    w = np.clip((s - 18) / 26, 0, 1) * np.clip((E + 96 - s) / 46, 0, 1); wood(t, p, n, off + 2.8 * np.sin((s - 12) / 10.5) * w, 0.40 + 0.32 * w, 0)
    bare = t.make(); f = lambda k: at_way(q, s, k)
    spur(t, f(30), -28, 8, 40); e = spur(t, f(E - 9), 62, 12, 60, 0.85, 0); spur(t, f(E + 36), 142, 16, 44, 0.85, 2); spur(t, f(E + 134), 138, 12, 44, 0.75)
    for b in [(13.5, -7, 9.5), (17.5, -1, 7, 1), (10, 12.5, 11), (16.5, 9, 7.6, 1), (e[0], e[1] + 1, 8.2), (0, 16, 7.2), (-34, 14, 6.4, 1), (-40.5, 15.2, 8.8), (-131, 13.8, 5.4, 1), (-136.5, 14.6, 6.8)]: t.bloom_at(*b)
    return twice(t.make(), bare)
def flank(way, xs, up=6.0, r=20.0, climb=15.0, cap=102):
    """the lower rim of the pane that flows round the moon (shaders/bar-pane.frag, `shape`); the moon's middle is 0, 0"""
    out = []
    for x in xs:
        lo, hi = 0.0, 40.0
        for _ in range(30):
            y = (lo + hi) / 2; d, m = y - up + float(sag(cap - x)), math.hypot(x, y) - r; g = min(1, max(0, (y + 10) / 15)); k = climb * g * g * (3 - 2 * g) + 0.01; e = max(k - abs(d - m), 0) / k
            if min(d, m) - e * e * k * 0.25 < 0: lo = y
            else: hi = y
        out.append((way * x, y))
    return out
def moon():
    t = Piece(260, 50, 130, 27, 11, 0.26); arms = []
    for way, far, seat, seed in ((-1, 108, [(-22.4, 12.9), (-18.1, 16.2), (-12.9, 18.7)], 0), (1, 100, [(22, 12.4), (16.2, 15.3), (7.6, 16.2)], 4)):
        c = spline([(x, y) for x, y in flank(way, range(far, 25, -6))] + seat); g = np.gradient(c, axis=0); g /= np.hypot(g[:, 0], g[:, 1])[:, None]; n = np.stack([-g[:, 1], g[:, 0]], 1) * -way; n *= np.sign(n[:, 1:2] + 1e-6)
        s = np.cumsum(np.hypot(*np.gradient(c, axis=0).T)); L = s[-1]; k = L / 100
        off = through(s, [(0, 0), (12 * k, 0.2), (26 * k, -0.8), (42 * k, 0.9), (57 * k, -0.5), (70 * k, 0.9), (82 * k, -0.2), (L, 0)]); r = through(s, [(0, 0.40), (20 * k, 0.62), (45 * k, 1.1), (68 * k, 1.6), (84 * k, 1.85), (L, 0.8 if way < 0 else 1.7)])
        q = wood(t, c, n, off, r); w = np.clip((s - 24 * k) / 26, 0, 1) * np.clip((L - s) / 14, 0, 1); wood(t, c, n, off + 2.5 * np.sin((s + seed) / 9.0) * w, 0.40 + 0.3 * w, 0); arms.append((q, s, k))
    bare = t.make(); l, r = [lambda z, a=a: at_way(a[0], a[1], z * a[2]) for a in arms]
    spur(t, l(42), 142, 10, 44, 0.75); spur(t, r(50), 40, 12, -46, 0.8, 2)
    for b in [(-36, 8.4, 9.4), (-29.5, 12.2, 7.6, 1), (-42.5, 6.4, 6.4, 1), (-66, 5.6, 7), (32, 9.2, 9.6), (26.5, 14, 7.4, 1), (38.5, 6.9, 6.6, 1)]: t.bloom_at(*b)
    return twice(t.make(), bare)
def front():
    t = Piece(260, 50, 130, 27, 5, 0.26)
    t.limb([(-25.8, 9.1), (-21, 13.9), (-14.8, 16.8), (-8.6, 18.5)], 1.0, 0.45); spur(t, (-16.2, 16.2), -38, 7, 40, 0.55)
    for b in [(-25.3, 6.4, 8.4, 1), (-22.9, 11, 12), (-15.8, 14.7, 9.6), (-28.2, 14.7, 7.6), (-9.2, 17.2, 6.4)]: t.bloom_at(*b)
    return t.make()
if __name__ == '__main__':
    d = sys.argv[1] if len(sys.argv) > 1 else T.P
    for n, f in (('left', left), ('moon', moon), ('right', right), ('front', front)): f().save(d + '/bar-pane-' + n + '.png')
