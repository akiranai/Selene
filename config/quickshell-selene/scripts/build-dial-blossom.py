#!/usr/bin/env python3
"""build-dial-blossom.py [folder] - a blossom that opens, modelled in space and seen from four sides, and one loose petal that turns over
(assets/painted/dial-blossom.png). 8 columns: from the bud to the open blossom; rows 0-3: four blossoms; row 4: the petal.
Channels: r tone, g petal (0: sepals, stem), b gold, a coverage. The middle of a cell is where the blossom sits on its stem."""
import math, os, sys
import numpy as np
from PIL import Image
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'painted', '')
C, SS, N = 96, 4, 8          # pixels of a cell, supersampling, steps
HALF = 1.16                  # half a cell, the length of a petal being 1
LAMP = np.array([-0.46, 0.62, 0.64]); LAMP /= np.linalg.norm(LAMP)
ease = lambda t: t * t * (3 - 2 * t)
mix = lambda a, b, t: a + (b - a) * t

class Cell:
    def __init__(s): s.n = C * SS; s.z, s.i, s.c = [], [], []
    def put(s, p, tone, petal, gold):     # points in view coordinates (x right, y up, z to the eye)
        p = p.reshape(-1, 3); k = lambda v: np.broadcast_to(np.asarray(v, np.float32), (len(p),)) if np.ndim(v) == 0 else np.asarray(v, np.float32).reshape(-1)
        x = ((p[:, 0] / HALF + 1) * 0.5 * s.n).astype(int); y = ((1 - p[:, 1] / HALF) * 0.5 * s.n).astype(int); ok = (x >= 0) & (x < s.n) & (y >= 0) & (y < s.n)
        s.z.append(p[ok, 2]); s.i.append((y * s.n + x)[ok]); s.c.append(np.stack([k(tone)[ok], k(petal)[ok], k(gold)[ok]], 1))
    def done(s):
        z, i, c = np.concatenate(s.z), np.concatenate(s.i), np.concatenate(s.c); o = np.argsort(z, kind='stable'); im = np.zeros((s.n * s.n, 4), np.float32); im[i[o], :3] = c[o]; im[i[o], 3] = 1
        im = im.reshape(s.n, s.n, 4); a = im[..., 3:]; f = lambda v: v.reshape(C, SS, C, SS, -1).mean((1, 3)); aa = f(a); return np.concatenate([f(im[..., :3] * a) / np.maximum(aa, 1e-4), aa], 2)

def surface(u, v, th, L, W, cup, notch, twist, rag):
    """a petal: u along it, v across; th(u) its angle to the axis of the blossom. Coordinates: radial, sideways, along the axis"""
    a = th(u[:, 0]); du = L / (len(a) - 1); R = np.concatenate([[0], np.cumsum(np.sin(a[:-1]) * du)]); Z = np.concatenate([[0], np.cumsum(np.cos(a[:-1]) * du)])
    w = W * np.sin(math.pi * np.clip(u, 0, 1) ** 1.45 * 0.93 + 0.035) ** 0.62 * (0.30 + 0.70 * np.clip(u / 0.45, 0, 1) ** 0.8); s = v * w / cup; lat = cup * np.sin(s); dep = cup * (1 - np.cos(s))
    n = np.stack([-np.cos(a), np.sin(a)], 1)                        # towards the axis
    ripple = rag * np.sin(v * 7 + u * 5) * u ** 2 * 0.030; dep = dep + ripple + twist * v * w * 0.5
    tip = notch * np.exp(-(v / 0.20) ** 2) * u ** 10 * 0.085                            # the little cut at its end
    r = R[:, None] + n[:, :1] * dep - np.sin(a)[:, None] * tip; z = Z[:, None] + n[:, 1:] * dep - np.cos(a)[:, None] * tip
    return np.stack([r, lat, z], 2)

def light(q, inner):
    a, b = np.gradient(q, axis=0), np.gradient(q, axis=1); n = np.cross(a, b); n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-9; n = np.where(n[..., 2:] < 0, -n, n)
    return n @ LAMP, n[..., 2]

def blossom(op, row, seed):
    """op 0 the bud .. 1 open"""
    r = np.random.default_rng(seed); c = Cell(); e = ease(op); tilt = math.radians(mix(80, (16, 30, 47, 62)[row], ease(min(1, op * 1.12)))); size = mix(0.50, 1.0, op ** 0.72)
    A = np.array([0, math.sin(tilt), math.cos(tilt)]); X = np.array([1.0, 0, 0]); Y = np.cross(A, X); lean = (0, 9, -11, 6)[row]; cl, sl = math.cos(math.radians(lean)), math.sin(math.radians(lean)); tw = np.array([[cl, sl, 0], [-sl, cl, 0], [0, 0, 1]])
    def view(q, phi):       # radial, sideways, axis -> the eye's
        cp, sp = math.cos(phi), math.sin(phi); a = q[..., 0] * cp - q[..., 1] * sp; b = q[..., 0] * sp + q[..., 1] * cp; return (a[..., None] * X + b[..., None] * Y + q[..., 2:] * A) @ tw * size
    g = 420; U, V = np.meshgrid(np.linspace(0, 1, g), np.linspace(-1, 1, g), indexing='ij'); turn = r.uniform(0, 1.2)
    for k in range(5):
        j = r.uniform(-1, 1, 4); t0 = math.radians(mix(17, 62, e) + 5 * j[0] * e); t1 = math.radians(mix(-34, 98, e) + 9 * j[1] * e)
        q = surface(U, V, lambda u: t0 + (t1 - t0) * np.clip(u, 0, 1) ** 0.85, mix(0.74, 0.98, e) * (1 + 0.05 * j[2]), mix(0.44, 0.47, e) * (1 + 0.05 * j[3]), mix(0.23, 0.78, e), 1.0 if (k + row) % 3 else 0.35, mix(0.34, 0.20, e), 1.0); q[..., 0] += 0.035
        w = view(q, turn + k * 2 * math.pi / 5 + 0.05 * j[0]); d, f = light(w, True)
        vein = 0.5 + 0.5 * np.cos(V * 21 * (0.55 + 0.45 * U)); tone = 0.36 + 0.40 * np.clip(d, 0, 1) + 0.13 * (1 - f) ** 1.5; tone *= mix(1.0, 0.955, vein * np.clip(1 - U, 0, 1)); tone *= 0.62 + 0.38 * np.clip(U / 0.55, 0, 1) ** 0.75          # deeper towards the heart
        tone += 0.10 * np.clip((np.abs(V) - 0.90) / 0.10, 0, 1) + 0.10 * np.clip((U - 0.94) / 0.06, 0, 1); tone *= 1 - 0.16 * (1 - e) * (1 - U); c.put(w, np.clip(tone, 0.02, 1), 1, 0)
    # the calyx: five small leaves and the cup they stand on, the stem
    g = 90; U, V = np.meshgrid(np.linspace(0, 1, g), np.linspace(-1, 1, g), indexing='ij')
    for k in range(5):
        a0 = math.radians(mix(34, 100, e)); a1 = math.radians(mix(-6, 128, e)); q = surface(U, V, lambda u: a0 + (a1 - a0) * u, 0.36, 0.13, 0.16, 0, 0, 0); q[..., 0] += 0.055; q[..., 2] -= 0.05
        w = view(q, turn + (k + 0.5) * 2 * math.pi / 5); d, f = light(w, False); c.put(w, 0.20 + 0.42 * np.clip(d, 0, 1), 0.18, 0)
    t = np.linspace(0, 1, 60); ph = np.linspace(0, 2 * math.pi, 90); T, F = np.meshgrid(t, ph, indexing='ij'); rr = 0.105 * np.sin(math.pi * (0.12 + 0.72 * T)) ** 0.7
    q = np.stack([rr * np.cos(F), rr * np.sin(F), -0.24 * T], 2); w = view(q, 0); d, f = light(w, False); c.put(w, 0.16 + 0.42 * np.clip(d, 0, 1), 0.10, 0)
    if e > 0.35:                 # the threads and their gold
        o = (e - 0.35) / 0.65
        for k in range(17):
            fi = 2.399 * k + turn; an = math.radians(r.uniform(6, 47) * o); L = r.uniform(0.30, 0.47) * mix(0.55, 1, o); s = np.linspace(0, 1, 70); bend = r.uniform(0, 0.10)
            line = np.stack([np.sin(an) * L * s + bend * s * s * np.sin(an), 0 * s, np.cos(an) * L * s + 0.03], 1); w = view(line, fi)
            for ox in (-0.007, 0, 0.007): c.put(w + np.array([ox, 0, 0]), 0.86, 1, 0.10)
            yy, xx = np.mgrid[-1:1:22j, -1:1:22j]; m = xx * xx + yy * yy <= 1; R = 0.047; p = w[-1] + np.stack([xx[m] * R, yy[m] * R, np.sqrt(1 - xx[m] ** 2 - yy[m] ** 2) * R], 1); c.put(p, 0.62 + 0.34 * np.clip(-0.4 * xx[m] + 0.5 * yy[m] + 0.5, 0, 1), 1, 1)
    return c.done()

def petal(k):
    c = Cell(); g = 460; U, V = np.meshgrid(np.linspace(0, 1, g), np.linspace(-1, 1, g), indexing='ij'); q = surface(U, V, lambda u: math.radians(66) + math.radians(52) * u, 1.25, 0.60, 0.72, 1.0, 0.10, 1.0)
    q = np.stack([q[..., 1], q[..., 0] - 0.60, q[..., 2] - 0.18], 2); a = math.pi * k / N; ca, sa = math.cos(a), math.sin(a); w = q @ np.array([[ca, 0, -sa], [0, 1, 0], [sa, 0, ca]]); d, f = light(w, True)
    tone = 0.42 + 0.42 * np.clip(d, 0, 1) + 0.12 * (1 - f) ** 1.5; tone *= 0.70 + 0.30 * np.clip(U / 0.55, 0, 1); tone += 0.10 * np.clip((np.abs(V) - 0.9) / 0.1, 0, 1); c.put(w, np.clip(tone, 0, 1), 1, 0); return c.done()

if __name__ == '__main__':
    out = np.zeros((5 * C, N * C, 4), np.float32)
    for y in range(4):
        for x in range(N): out[y * C:(y + 1) * C, x * C:(x + 1) * C] = blossom(x / (N - 1), y, 40 + y)
    for x in range(N): out[4 * C:, x * C:(x + 1) * C] = petal(x)
    Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8'), 'RGBA').save(os.path.join(sys.argv[1] if len(sys.argv) > 1 else P, 'dial-blossom.png'), optimize=True)
