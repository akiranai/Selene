#!/usr/bin/env python3
"""find-sky-moon.py <image> — where is the moon in a sky picture?

Prints "x,y,r": the centre of the largest bright round blob (x, y as fractions of the
image's width/height, r as a fraction of its height), or nothing when there is none.
The circle is fitted to the blob's edge, ignoring edge points on the picture's border,
so a giant moon cut off by the frame still gets its true centre (possibly off-image).
Used by Settings when a sky is picked; the aurora's crown rises from this moon.
"""
import sys
from collections import deque
try:
    import numpy as np
    from PIL import Image
except ImportError:      # optional deps (python-numpy, python-pillow): no anchor, no crown
    sys.exit(0)

def main(path):
    im = Image.open(path).convert('L')
    W0, H0 = im.size
    s = 400 / max(W0, H0)
    im = im.resize((max(1, round(W0 * s)), max(1, round(H0 * s))))
    a = np.asarray(im, dtype=np.float64)
    H, W = a.shape
    # bright = near the picture's brightest light (the moon), not its halo
    thr = max(140.0, np.percentile(a, 50) + 60.0, (np.percentile(a, 50) + np.percentile(a, 99)) / 2)
    m = a >= thr
    # open (erode, then dilate) so thin bright bridges — a horizon line touching the moon —
    # don't join the moon's blob
    def erode(x):
        y = x.copy(); y[1:, :] &= x[:-1, :]; y[:-1, :] &= x[1:, :]; y[:, 1:] &= x[:, :-1]; y[:, :-1] &= x[:, 1:]; return y
    def dilate(x):
        y = x.copy(); y[1:, :] |= x[:-1, :]; y[:-1, :] |= x[1:, :]; y[:, 1:] |= x[:, :-1]; y[:, :-1] |= x[:, 1:]; return y
    for _ in range(3): m = erode(m)
    for _ in range(3): m = dilate(m)
    lab = np.zeros(a.shape, dtype=np.int32)
    best, best_n, n = 0, 0, 0
    for y0, x0 in zip(*np.nonzero(m)):
        if lab[y0, x0]: continue
        n += 1; lab[y0, x0] = n; q = deque([(y0, x0)]); c = 0
        while q:
            y, x = q.popleft(); c += 1
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < H and 0 <= xx < W and m[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n; q.append((yy, xx))
        if c > best_n: best, best_n = n, c
    if best_n < 0.002 * W * H: return
    b = lab == best
    # fill holes (birds, craters, dark seas): anything not reachable from the border is moon
    out = np.zeros_like(b); q = deque()
    for y in range(H):
        for x in (0, W - 1):
            if not b[y, x] and not out[y, x]: out[y, x] = True; q.append((y, x))
    for x in range(W):
        for y in (0, H - 1):
            if not b[y, x] and not out[y, x]: out[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= yy < H and 0 <= xx < W and not b[yy, xx] and not out[yy, xx]:
                out[yy, xx] = True; q.append((yy, xx))
    b = ~out
    edge = b & ~erode(b)
    edge[:2, :] = edge[-2:, :] = False; edge[:, :2] = edge[:, -2:] = False   # the frame is not the moon's limb
    # a moon's limb is a sharp step; glare on the sea or a halo merging into the blob is soft —
    # fit only the sharp part of the edge
    gy, gx = np.gradient(a)
    g = np.hypot(gx, gy)
    gmax = np.maximum.reduce([np.roll(g, (dy, dx), (0, 1)) for dy in (-1, 0, 1) for dx in (-1, 0, 1)])
    if edge.any(): edge &= gmax >= 0.5 * np.percentile(gmax[edge], 90)
    ys, xs = np.nonzero(edge)
    if len(xs) < 12: return
    # robust circle: the circle most edge points agree with (RANSAC over point triples —
    # a flat glare line or a cloud clinging to the moon is outvoted by the curved limb), then a
    # least-squares (Kasa) refit on its inliers
    X, Y = xs.astype(float), ys.astype(float)
    def kasa(px, py):
        A = np.column_stack([2 * px, 2 * py, np.ones(len(px))])
        cx, cy, k = np.linalg.lstsq(A, px ** 2 + py ** 2, rcond=None)[0]
        return cx, cy, np.sqrt(max(k + cx * cx + cy * cy, 0))
    rng = np.random.default_rng(7)
    tol = max(1.0, 0.006 * max(W, H))
    best_in, best_c = 0, None
    for _ in range(600):
        idx = rng.choice(len(X), 3, replace=False)
        try: cx, cy, r = kasa(X[idx], Y[idx])
        except np.linalg.LinAlgError: continue
        if not (r > 0.02 * H and r < 3 * H): continue
        n_in = (np.abs(np.hypot(X - cx, Y - cy) - r) < tol).sum()
        if n_in > best_in: best_in, best_c = n_in, (cx, cy, r)
    if best_c is None or best_in < 12: return
    cx, cy, r = best_c
    keep = np.abs(np.hypot(X - cx, Y - cy) - r) < tol
    cx, cy, r = kasa(X[keep], Y[keep])
    d = np.abs(np.hypot(X - cx, Y - cy) - r)
    if keep.mean() < 0.4: return                             # most of the edge isn't round
    resid = d[keep].mean() / r
    if resid > 0.08: return                                  # not round: a cloud, not a moon
    print(f"{(cx + 0.5) / W:.3f},{(cy + 0.5) / H:.3f},{r / H:.3f}")

if __name__ == '__main__':
    if len(sys.argv) != 2: sys.exit("usage: find-sky-moon.py <image>")
    main(sys.argv[1])
