#!/usr/bin/env python3
"""build-cloud-banks.py FOLDER [out.png] - the clouds over the painted lake (assets/painted/cloud-banks.png and, beside it, cloud-forms.png), from grey paintings of heaped clouds on black.
shaders/moon-gate.frag lights them itself, from where the moon stands, so the picture holds no light and no colour:
  r, g  which way a stroke of the brush faces (0.5 = towards the eye)
  b     how thick the cloud is: up to 0.12 only air beside it, up to 0.35 its edge as it was painted, from there to 1 the way into its heart. Where the
        light comes through easily the way is long, where the edge is closed it is short: that is what lets a rim glow here and stay dark there
  a     tone of the brush, 0.5 .. 1 (never less: Qt multiplies the other three with it, the shader divides again)
Three rows of 2048x576, one high heap each, and one row with four smaller banks (1024x288) for the wind close to the horizon. None is shown larger than this
on a screen 1440 high. Below them the same four rows again: every bank was painted twice, the same cloud a while later. The shader lets the two take turns.
cloud-forms.png says how the one becomes the other, one dot for 8 pixels. The shader divides here as well by a, which is never less than 0.5. Upper half:
  r, g  how the first painting is bent so that its outline lies on that of the second (x, y; up to 128 pixels)      a  when this place has its turn (0: here is never any cloud)
lower half:
  r, g  which way the strokes swell (x, y)      a  between the two outlines: how far it is from the outer (0) to the inner one (1)
  b     how far a turret can swell outwards from its own middle (up to 32 pixels; x in the upper, y in the lower half)
FOLDER holds the paintings, made on this machine with ~/ai/imagegen.py --model anima-hq, --size 2048x896 (T) or 2048x768 (H, C), --seed the number:
  "masterpiece, best quality, absurdres, no humans, monochrome, greyscale, cloud focus, anime background art, oil painting, broad soft brush strokes, <HEAP>,
   on a pure black background, many rounded billows of different sizes, light grey tops, dark grey hearts, torn soft edges, thin wisps at both ends, empty black above and below"
  T: a broad high mass of heaped night clouds floating in the air, seen from the side, a wide mountain of billows, long shoulders sinking down to both sides
  H: a low wide bank of stratocumulus night clouds floating in the air, seen from the side, uneven lumpy crest rising slowly towards the left, soft ragged underside
  C: a long low bank of heaped night clouds seen from the side
  --negative "worst quality, low quality, score_1, score_2, score_3, people, text, watermark, signature, frame, border, photo, 3d render, multiple views, sun, moon, stars, ground,
   sea, horizon line, reflection, mountains, trees, water, birds, flat color, thick outline, lineart, swirl, spiral, cartoon, chibi, smoke, explosion, blue sky, daylight, streaks"
   (T also: mushroom; C: cumulonimbus, but not sea, horizon line, reflection)
The second painting of a bank (NNNNb.png) comes from the same seed with a few other words, so the large shape stays and the billows are others:
  5304b 5302b 4302b (b)  "many swelling rounded billows of different sizes, pale grey tops, dark grey hearts, ragged soft edges, thin wisps at both ends, ..." in place of "many rounded billows ..."
  5205b (g)              "many rounded billows of different sizes, light grey crests, dark hearts, torn frayed edges, ..."
  5301b 5201b 5202b (d)  "many round cauliflower billows large and small, pale tops, dark grey hollows, ragged soft edges, ..."; 5301b also "a wide mountain of swelling heaps"
"""
import glob, heapq, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from numpy.lib.stride_tricks import sliding_window_view as win
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'painted', 'cloud-banks.png')
#        painting, size, row of its foot, how far the foot thins out, where the scissors go at the left and at the right end (how far in at the foot, at the top; how high), the columns used
HIGH = [("5304", 1.00, 664, 72, (20, 420, 330), (10, 240, 170), 0, 2048), ("5302", 1.00, 752, 68, (10, 240, 170), (20, 420, 330), 0, 2048), ("5301", 0.86, 802, 100, (10, 240, 170), (10, 240, 170), 0, 2048)]
LOW = [("5201", 0.62, 466, 40, (10, 150, 60), (10, 180, 60), 210, 1860), ("5202", 0.57, 560, 60, (20, 220, 90), (10, 160, 70), 60, 1850), ("5205", 0.62, 552, 50, (20, 200, 120), (20, 200, 90), 320, 1970), ("4302", 0.62, 506, 50, (20, 180, 70), (20, 180, 70), 250, 1900)]

def size(a, w, h, how=Image.BICUBIC): return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((w, h), how), np.float64)
def line(a, s, ax):                       # one direction of a Gaussian, the edge goes on
    p = int(4 * s) + 1; n = a.shape[ax]; b = np.pad(a, [(p, p) if i == ax else (0, 0) for i in range(2)], "edge"); g = np.exp(-2 * (np.pi * s * np.fft.rfftfreq(b.shape[ax])) ** 2)
    r = np.fft.irfft(np.fft.rfft(b, axis=ax) * (g if ax else g[:, None]), b.shape[ax], axis=ax); return r[:, p:p + n] if ax else r[p:p + n]
def blur(a, s):
    k = int(s // 4)
    if k < 2: return line(line(a, s, 0), s, 1)
    h, w = a.shape; return size(line(line(size(a, max(4, w // k), max(4, h // k), Image.BOX), s / k, 0), s / k, 1), w, h)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def strokes(h, w, sx, sy, rng): n = line(line(rng.standard_normal((h, w)), sy, 0), sx, 1); return np.clip(n / (n.std() * 2.2), -1.4, 1.4)      # noise like long soft strokes, about -1 .. 1
def brightest(a, r):                      # in reach
    for q in (r // 2, r - r // 2): a = win(np.pad(a, ((q, q), (0, 0)), "edge"), 2 * q + 1, axis=0).max(-1); a = win(np.pad(a, ((0, 0), (q, q)), "edge"), 2 * q + 1, axis=1).max(-1)
    return a
def fill(v, w, scales):                   # v is known where w is 1; it flows into the rest, near values first
    out = np.zeros_like(v); have = np.zeros_like(v)
    for s in scales: b = blur(w, s) + 1e-9; g = np.clip(b / 0.08, 0, 1) * (1 - have); out += blur(v * w, s) / b * g; have += g
    return out / np.maximum(have, 1e-6)
def inside(m, far=90):                    # how far it is from here to the nearest place outside m, exact up to `far`
    H, W = m.shape; i = np.arange(W)[None]; l = i - np.maximum.accumulate(np.where(m, -10 ** 6, i), 1); r = np.minimum.accumulate(np.where(m, 10 ** 6, i)[:, ::-1], 1)[:, ::-1] - i
    g = np.minimum(np.minimum(l, r), far + 1.0) ** 2; best = g.copy()
    for d in range(1, far + 1): best[d:] = np.minimum(best[d:], g[:-d] + d * d); best[:-d] = np.minimum(best[:-d], g[d:] + d * d)
    return np.minimum(np.sqrt(best), far + 1.0)
def whole(a, neck, one=False):            # 1 for the bank itself, 0 for loose shreds beside it and for what hangs on it by a thread; looked at in blocks of 3 pixels. one: only what holds together with its thickest heap
    h, w = (n // 3 for n in a.shape); m = (a[:h * 3, :w * 3] > 0.45).reshape(h, 3, w, 3).all((1, 3)); d = inside(m, 40 if one else 12); q = d > (d.max() * 0.7 if one else 6); n = 0
    while q.sum() != n: n = q.sum(); q = (d > neck) & (brightest(q * 1.0, 2) > 0)
    q = np.pad(brightest(q * 1.0, 2 + neck).repeat(3, 0).repeat(3, 1), ((0, a.shape[0] - h * 3), (0, a.shape[1] - w * 3)), "edge"); return ss(0.2, 0.8, blur(q, 2.0))
def closed(a, floor):                     # 1 for every place the sky cannot reach from above or from the sides: dark strokes deep in the heap are cloud as well, no holes. floor: from this row on the foot, it stays as it is
    h, w = (n // 3 for n in a.shape); air = a[:h * 3, :w * 3].reshape(h, 3, w, 3).mean((1, 3)) < 0.35; air[floor // 3:] = False; sky = np.zeros_like(air); sky[0] = air[0]; sky[:, [0, -1]] = air[:, [0, -1]]; n = 0
    while sky.sum() != n: n = sky.sum(); sky = (brightest(sky * 1.0, 1) > 0) & air
    q = size(ss(1.5, 5.5, inside(~sky, 8)), w * 3, h * 3); return np.clip(np.pad(q, ((0, a.shape[0] - h * 3), (0, a.shape[1] - w * 3)), "edge"), 0, 1) * (1 - ss(floor - 24, floor, np.arange(a.shape[0])[:, None] * 1.0))
def scissors(a, T, base, foot, top, high):      # the left end of a bank, cut off along the outlines of its billows: 1 what stays. The way of least trouble from the sky down to the foot, near a line from `top` to `foot`
    n = 3; h, w = base // n, min(a.shape[1], round(top * 2.2)) // n; m, t = (size(q[:h * n, :w * n], w, h, Image.BOX) for q in (a, T * a)); t = blur(t, 0.7); e = np.hypot(*np.gradient(t)); e = np.clip(e / np.percentile(e[m > 0.5], 92), 0, 1)
    y, x = np.mgrid[0:h, 0:w]; up = np.clip((h - y) * n / high, 0, 1.6); off = np.abs(x * n - (foot + (top - foot) * up ** 1.7)); price = np.where(m > 0.4, 1 / (0.10 + e), 0.12) * (1 + (off / 60.0) ** 2)
    best = np.full((h, w), np.inf); came = {}; heap = [(0.0, 0, j) for j in range(w)]; best[0] = 0
    while heap:
        c, i, j = heapq.heappop(heap)
        if c > best[i, j]: continue
        if i == h - 1: break
        for di, dj, l in ((1, 0, 1), (0, 1, 1), (0, -1, 1), (-1, 0, 1), (1, 1, 1.42), (1, -1, 1.42), (-1, 1, 1.42), (-1, -1, 1.42)):
            p, q = i + di, j + dj
            if 0 <= p < h and 0 <= q < w and c + price[p, q] * l < best[p, q]: best[p, q] = c + price[p, q] * l; came[p, q] = (i, j); heapq.heappush(heap, (best[p, q], p, q))
    wall = np.zeros((h, w), bool); wall[i, j] = True
    while (i, j) in came: i, j = came[i, j]; wall[i, j] = True
    out = np.zeros((h, w), bool); out[:, 0] = ~wall[:, 0]; k = 0
    while out.sum() != k: k = out.sum(); g = out.copy(); g[1:] |= out[:-1]; g[:-1] |= out[1:]; g[:, 1:] |= out[:, :-1]; g[:, :-1] |= out[:, 1:]; out = g & ~wall
    keep = np.ones_like(a); keep[:h * n, :w * n] = 1 - out.repeat(n, 0).repeat(n, 1); keep[h * n:] = keep[h * n - 1]; return ss(0.30, 0.70, blur(keep, 2.2))

def bank(name, k, base, soft, left, right, x0, x1, W, H, seed):
    f = glob.glob(os.path.join(sys.argv[1], f"*{name}.png"))[0]; L = np.asarray(Image.open(f).convert("RGB"), np.float64) @ np.array([0.30, 0.55, 0.15]) / 255; rng = np.random.default_rng(seed)
    L = np.pad(np.clip((L[:, x0:x1] - 0.012) / 0.988, 0, 1), ((H, 40), (0, 0))); base += H
    if k != 1: L = np.clip(size(L, round(L.shape[1] * k), round(L.shape[0] * k), Image.LANCZOS), 0, 1); base, soft, left, right = round(base * k), soft * k, [q * k for q in left], [q * k for q in right]
    L = L[:, :W]; p = W - L.shape[1]; top = base + 26 - H
    # what is cloud: as bright as 0.62 of the brightest stroke near by; so a dark heart is as closed as a light one, and no black comes along with the edge
    top_ = blur(brightest(L, 12), 5); a = np.clip(blur(L, 0.6) / np.maximum(0.62 * top_, 0.13), 0, 1) * ss(0.04, 0.10, L); a += (1 - a) * ss(0.90, 0.995, blur(ss(0.07, 0.13, blur(L, 0.7)), 7)); a *= scissors(a, L, base, *left) * scissors(a[:, ::-1], L[:, ::-1], base, *right)[:, ::-1]
    a, L, top_ = (np.pad(q, ((0, 0), (p // 2, p - p // 2))) for q in (a, L, top_)); a = np.maximum(a, closed(a, round(base - soft * 0.5))); a *= whole(a, 2 if H > 300 else 1)
    y, x = np.mgrid[0:L.shape[0], 0:W].astype(float); n = strokes(*L.shape, 46, 5, rng) * 0.6 + strokes(*L.shape, 14, 2.5, rng) * 0.4      # the foot thins out along strokes, and earlier towards the ends
    in_ = np.minimum(x - p // 2, W - 1 - p + p // 2 - x); lift = soft * 1.9 * np.clip(1 - in_ / (330 * k), 0, 1) ** 1.4; foot = (1 - ss(base - soft - lift, base - lift * 0.75, y + n * (soft + 0.4 * lift) * 0.55)) * ss(0, 1, (in_ + n * 20 * k) / (50 * k))
    under = ss(-14, 10, y - (base - soft - lift)); a, foot, L, top_, under = (q[top:top + H] for q in (a, foot, L, top_, under)); cov = a * foot
    one = whole(cov, 1, True); on = blur(np.repeat((cov * one).max(0)[None] > 0.5, 3, 0) * 1.0, 22 * k)[1:2]; one = np.maximum(one, under * ss(0.25, 0.75, on)); a = a * one; cov = cov * one      # no loose pieces beside the cloud: before the moon they look like dirt. The strokes of the foot stay, below it
    m = cov > 0.50; q = inside(m, 8) > 6
    for _ in range(60): q = (brightest(q * 1.0, 1) > 0) & m
    q = np.maximum(ss(0.3, 0.7, blur(brightest(q * 1.0, 2), 0.7)), under); a = a * q; cov = cov * q      # and no single dots of paint in the sky
    d = inside(a > 0.5); sure = ss(2.5, 5.0, d) * np.maximum(ss(9, 16, d), ss(0.70, 0.90, L / np.maximum(top_, 1e-3))) * np.maximum(ss(0.05, 0.11, blur(L, 1.2)), under); T = L * sure + fill(L, sure, (1.6, 4, 9, 30, 90)) * (1 - sure)      # towards the black the strokes get darker: their tone there comes from further in, and so it does in the black gaps between two billows
    # how easily light comes through an edge: by chance, and more where the brush was light
    t = blur(T, 5); lo, hi = np.percentile(t[a > 0.9], (5, 95)); thin = np.clip(0.50 + 0.42 * strokes(H, W, 150, 100, rng) + 0.34 * strokes(H, W, 40, 28, rng) + 0.20 * strokes(H, W, 12, 9, rng) + 0.35 * (np.clip((t - lo) / (hi - lo), 0, 1) - 0.6), 0, 1)
    way = 3.0 * (46.0 / 3.0) ** (thin ** 1.25); first = 0.62 * (1 - thin) ** 1.1; D = first + (1 - first) * (0.72 * (1 - np.exp(-(d / way) ** 0.85)) + 0.28 * (1 - np.exp(-d / 55.0)))
    air = np.clip(0.8 * (blur(cov, 10) + blur(cov, 26)), 0, 1); v = np.maximum(0.12 * air, np.where(cov > 0.02, 0.12 + ss(0, 1, cov) * (0.23 + 0.65 * D * ss(0, 0.9, foot)), 0))
    shut = blur(-brightest(-brightest(T, 6), 6), 2.0); T += np.maximum(shut - T, 0) * ss(0.05, 0.14, shut - T) * (1 - ss(0.10, 0.20, T))      # small black specks between the strokes
    # the paintings are lit from the upper right, the moon stands where it wants: the large light goes into the direction, so that it turns with the moon; the strokes keep their tone
    big = blur(T * a, 26) / np.maximum(blur(a, 26), 1e-3); low = blur(T * a, 90) / np.maximum(blur(a, 90), 1e-3); mean = (low * a).sum() / a.sum(); large = big - low + 0.6 * (low - mean)
    tone = np.clip(0.5 + (T - big) * 1.15 + 0.78 * large + (T - blur(T, 2.2)), 0, 1); gx, gy = 1.5 * large, -1.1 * large
    for q, s, k in [(T, 2, .55), (T, 5, .9), (T, 12, 1.3), (T, 28, 1.6), (a, 6, .8), (a, 20, 1.2), (a, 50, 1.0)]: dy, dx = np.gradient(blur(q, s)); gx = gx - dx * s * k; gy = gy - dy * s * k      # light strokes stand out, dark ones lie behind; and the whole cloud is round towards its edge
    l = np.sqrt(gx * gx + gy * gy); g = np.tanh(l * 1.6) / np.maximum(l, 1e-6) * ss(0, 0.05, air); print(name, "ok"); return np.stack([0.5 + 0.5 * gx * g, 0.5 + 0.5 * gy * g, v, 0.5 + 0.5 * np.where(air > 0.001, tone, 0.5)], -1)

# --- how the first painting becomes the second (cloud-forms.png). Looked at in steps of 4 pixels, with a margin of PAD steps above and beside the bank
N, PAD = 4, 12
def soft(a, s): return line(line(a, s, 0), s, 1)
def small(a): h, w = a.shape; return a.reshape(h // N, N, w // N, N).mean((1, 3))
def at(q, x, y):                          # q at the places x, y, between the dots
    h, w = q.shape; x = np.clip(x, 0, w - 1.001); y = np.clip(y, 0, h - 1.001); i, j = x.astype(int), y.astype(int); f, g = x - i, y - j; return (q[j, i] * (1 - f) + q[j, i + 1] * f) * (1 - g) + (q[j + 1, i] * (1 - f) + q[j + 1, i + 1] * f) * g
def there(q): return np.pad(q[..., 2].reshape(q.shape[0] // N, N, q.shape[1] // N, N).max((1, 3)) > 0.10, ((PAD, 4), (PAD, PAD))) * 1.0      # even the thinnest air
def seen(q):                              # of a finished bank: how far a place is inside the outline (outside: minus), and the tone
    m = q[..., 2] > 0.24; rim = ((PAD, 4), (PAD, PAD)); d = np.pad(small((inside(m, 48) - inside(~m, 48)) / N), rim, constant_values=-12.5); far = np.pad(small(m * 1.0), rim) > 0.5; far = inside(far, 40) - inside(~far, 40)
    return np.where(np.abs(far) > 9, far, d), soft(np.pad(small(np.where(m, q[..., 3] * 2 - 1, 0.45)), rim, constant_values=0.45), 1.6)
def bend(da, ta, db, tb):                 # U: the first painting at x + s U shows the same shape as the second at x - (1 - s) U, for every s from 0 to 1. Found step by step: the outlines pull at each other, a little the strokes too, and the way stays smooth
    h, w = da.shape; y, x = np.mgrid[0:h, 0:w].astype(float); U = np.zeros((2, h, w)); lim = lambda d: np.clip(d, -40, 14)
    for wide, turns in ((18, 60), (13, 80), (9, 100)):
        for k in range(turns):
            s = (0.5, 0.0, 1.0, 0.5, 0.25, 0.75)[k % 6]; ax, ay, bx, by = x + s * U[0], y + s * U[1], x - (1 - s) * U[0], y - (1 - s) * U[1]
            a, b = at(da, ax, ay), at(db, bx, by); gy, gx = (0.5 * (p + q) for p, q in zip(np.gradient(soft(a, 1.0)), np.gradient(soft(b, 1.0)))); near = np.exp(-np.minimum(np.abs(a), np.abs(b)) ** 2 / 162.0); q = near * np.clip(lim(b) - lim(a), -6, 6) / (gx * gx + gy * gy + 0.35); vx, vy = q * gx, q * gy
            p, o = at(ta, ax, ay), at(tb, bx, by); hy, hx = np.gradient(0.5 * (p + o)); q = 10.8 * (o - p) * (np.minimum(a, b) > 2.0) / (81.0 * (hx * hx + hy * hy) + 0.20); vx += q * hx; vy += q * hy
            l = np.hypot(vx, vy); c = np.minimum(1, 1.2 / np.maximum(l, 1e-6)); U += np.stack([soft(vx * c, wide * 0.6), soft(vy * c, wide * 0.6)]) * 1.6
            if k % 3 == 0: U = np.stack([soft(U[0], wide * 0.30), soft(U[1], wide * 0.30)])
    return U
def change(name, A, B):
    k = 1.0 if A.shape[0] > 300 else 0.5; da, ta = seen(A); db, tb = seen(B); U = bend(da, ta, db, tb); h, w = da.shape; y, x = np.mgrid[0:h, 0:w].astype(float); up = (h - 4 - y) * N; foot = ss(20 * k, 130 * k, up)      # the foot of a cloud stays flat
    U *= foot; l = np.hypot(*U) * N; U *= 80 * np.tanh(l / 80) / np.maximum(l, 1e-6)
    # the strokes swell outwards from every light crown, and all of them from the heart towards the outline; at the outline a billow rolls away behind itself: there only along it
    d = 0.5 * (np.clip(da, -40, 40) + np.clip(db, -40, 40)); gy, gx = np.gradient(soft(0.5 * (ta + tb), 7 * k)); ty, tx = np.gradient(soft(np.clip(d, -20, 34), 9 * k)); G = np.stack([-gx * 60 * k - tx * 0.75, -gy * 60 * k - ty * 0.75]); l = np.hypot(*G); G *= np.tanh(l * 1.2) / np.maximum(l, 1e-6)
    ny, nx = np.gradient(soft(d, 3.0)); l = np.maximum(np.hypot(nx, ny), 0.05); nx, ny = nx / l, ny / l; q = (G[0] * nx + G[1] * ny) * (1 - ss(1.0, 15.0 * k, d)); G = np.stack([soft(G[0] - nx * q, 2.5), soft((G[1] - ny * q) * foot, 2.5)]) * ss(-14, -4, d)
    e = (x - PAD) / (w - 2 * PAD) - 0.5; G[0] += (np.sign(e) * ss(0.16, 0.42, np.abs(e)) * 0.85 - G[0]) * (1 - ss(25 * k, 120 * k, up)); G *= 1 if k == 1 else 0.25      # the thin strokes at the foot are pulled out at both ends, and there they dissolve; small clouds, small steps
    z = soft(np.random.default_rng(int(name)).standard_normal((h, w)), 30 * k); z = np.tanh((z - z.mean()) / z.std() * 0.85); turn = np.clip(0.5 + 0.42 * z + 0.16 * (ss(0, 26 * k, d) - 0.5), 0, 1)      # every heap has its own time, its heart a little earlier than its rim
    oy, ox = np.gradient(soft(np.clip(d, -30, 30), 5.5 * k)); out = -np.stack([ox, oy]) * foot * (22 if k == 1 else 6)      # more would press the small billows flat
    a, b = at(da, x + 0.5 * U[0], y + 0.5 * U[1]), at(db, x - 0.5 * U[0], y - 0.5 * U[1]); a, b = np.maximum(a, b), np.minimum(a, b); way = soft(np.where(b > 0, 1.0, np.clip(a / np.maximum(a - b, 0.5), 0, 1)), 0.7)
    ea, eb, some = there(A), there(B), np.zeros((h, w))      # wherever the shader can look from this place (bent, swollen, flown): is there any cloud at all? Where not, it stops at once (turn 0)
    for s in np.linspace(0, 1, 6):
        for swell in (0, 1):
            for old in (-0.45, 0.0, 0.55): dx, dy = -swell * out[0] / N - 18.7 * old * G[0], -swell * out[1] / N - 18.7 * old * G[1]; some = np.maximum(some, np.maximum(at(ea, x + dx + s * U[0], y + dy + s * U[1]), at(eb, x + dx - (1 - s) * U[0], y + dy - (1 - s) * U[1])))
    turn = np.clip(turn, 0.03, 1) * (soft((some > 0) * 1.0, 4) > 0.02)
    o = np.concatenate([U * N / 128, turn[None], G, out / 32, way[None]])[:, PAD:-4, PAD:-PAD]; _, h, w = o.shape; o = 0.5 + 0.5 * np.where(np.arange(8)[:, None, None, None, None] == 2, o.reshape(8, h // 2, 2, w // 2, 2).max((2, 4), keepdims=True), o.reshape(8, h // 2, 2, w // 2, 2)).mean((2, 4)); print(name, "bent by up to %.0f pixels, %.0f%% empty" % (N * np.hypot(*U).max(), 100 * (o[2] < 0.505).mean())); return o

def cook(job): b, W, H, seed = job; return bank(*b, W, H, seed)
def turn_into(job): return change(*job)
def rows(p): return np.concatenate(p[:3] + [np.concatenate(p[3:5], -1), np.concatenate(p[5:], -1)], -2)      # three high banks, below them two rows of small ones
def save(a, to): Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8), "RGBA").save(to, optimize=True); print(to, a.shape)
if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit(__doc__)
    out = sys.argv[2] if len(sys.argv) > 2 else OUT; jobs = [((b[0] + x, *b[1:]), W, H, seed + i) for x in ("", "b") for l, W, H, seed in ((HIGH, 2048, 576, 3), (LOW, 1024, 288, 23)) for i, b in enumerate(l)]
    with ProcessPoolExecutor(min(7, os.cpu_count() or 1)) as pool:
        done = [q.astype(np.float32) for q in pool.map(cook, jobs)]; forms = list(pool.map(turn_into, [(jobs[i][0][0], done[i].astype(float), done[i + 7].astype(float)) for i in range(7)]))
    A = np.concatenate([rows([q.transpose(2, 0, 1) for q in done[i:i + 7]]) for i in (0, 7)], 1).transpose(1, 2, 0).astype(float); A[..., :2] = np.round(np.clip(A[..., :2], 0, 1) * 85) / 85; save(A, out)      # the direction needs no finer steps, and the file is a third smaller
    F = rows(forms); save(np.concatenate([np.stack([F[0], F[1], F[5], F[2]], -1), np.stack([F[3], F[4], F[6], F[7]], -1)], 0), os.path.join(os.path.dirname(os.path.abspath(out)), "cloud-forms.png"))
