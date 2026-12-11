"""artkit.py - shared PIL toolkit for Selene's pre-rendered art generators.

The house technique (proven on the Alt-Tab switcher crystals): render at a
supersample factor (SS, typically 4), build glows as additive stacks of
gaussian-blurred outlines, clip fills/wisps/specks to a polygon mask, then
LANCZOS-downsample. Everything is deterministic - seeded random.Random only,
so committed PNGs regenerate identically.

Polygon-first: circular shapes pass a polygon approximation (circle_poly) so
the same mask/fill/speck helpers serve discs, gems and crystals alike.

Consumers: build-switcher-assets.py, build-decor-assets.py, build-ui-assets.py.
"""
import math
import random
from PIL import Image, ImageDraw, ImageFilter, ImageChops


def rng(seed):
    """deterministic generator - never use the global random module."""
    return random.Random(seed)


# ── geometry ─────────────────────────────────────────────────────────────

def offset_poly(pts, dx, dy):
    return [(x + dx, y + dy) for x, y in pts]


def circle_poly(cx, cy, r, n=96):
    """polygon approximation of a circle - lets every poly helper work on discs."""
    return [(cx + r * math.cos(2 * math.pi * i / n),
             cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def curl_points(cx, cy, r0, r1, turns, n=64, mirror=False, rot=0.0):
    """log-spiral polyline for filigree curls (render via glow_line + core line)."""
    pts = []
    k = math.log(max(r1, 1e-6) / max(r0, 1e-6)) / (turns * 2 * math.pi)
    for i in range(n):
        th = turns * 2 * math.pi * i / (n - 1)
        r = r0 * math.exp(k * th)
        a = (-th if mirror else th) + rot
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# ── masks ────────────────────────────────────────────────────────────────

def poly_mask(size, poly):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def clip(img, mask):
    """multiply the image's alpha by a mask, in place; returns img."""
    img.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    return img


# ── glows ────────────────────────────────────────────────────────────────

def glow_line(size, pts, color, width, blur_radii, closed=True):
    """additive stack of blurred strokes - the electric rim glow.
    blur_radii: [(gaussian_radius, alpha), ...] outer layers first or last,
    order is irrelevant (additive)."""
    path = list(pts) + ([pts[0]] if closed else [])
    acc = Image.new("RGBA", size, (0, 0, 0, 0))
    for r, alpha in blur_radii:
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.line(path, fill=color + (alpha,), width=width, joint="curve")
        layer = layer.filter(ImageFilter.GaussianBlur(r))
        acc = ImageChops.add(acc, layer)
    return acc


def ring_glow(size, center, radius, color, width, blur_radii, arc=None):
    """circular (or arc) rim glow - same additive stack, drawn with ellipse/arc."""
    cx, cy = center
    box = [cx - radius, cy - radius, cx + radius, cy + radius]
    acc = Image.new("RGBA", size, (0, 0, 0, 0))
    for r, alpha in blur_radii:
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        if arc is None:
            d.ellipse(box, outline=color + (alpha,), width=width)
        else:
            d.arc(box, arc[0], arc[1], fill=color + (alpha,), width=width)
        layer = layer.filter(ImageFilter.GaussianBlur(r))
        acc = ImageChops.add(acc, layer)
    return acc


def point_flare(size, xy, radius, color, alpha):
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x, y = xy
    d.ellipse([x - radius, y - radius, x + radius, y + radius], fill=color + (alpha,))
    return img.filter(ImageFilter.GaussianBlur(radius * 0.55))


# ── fills ────────────────────────────────────────────────────────────────

def vertical_gradient(size, mask_poly, stops):
    """stops: [(pos, (r,g,b,a)), ...] across the polygon's own height."""
    w, h = size
    ys = [p[1] for p in mask_poly]
    y0, y1 = min(ys), max(ys)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for yy in range(int(y0), int(y1) + 1):
        t = (yy - y0) / max(1, y1 - y0)
        for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
            if p0 <= t <= p1:
                f = (t - p0) / max(1e-6, p1 - p0)
                col = tuple(int(a + (b - a) * f) for a, b in zip(c0, c1))
                d.line([(0, yy), (w, yy)], fill=col)
                break
    return clip(img, poly_mask(size, mask_poly))


def radial_gradient(size, center, radius, stops):
    """concentric antialiased fill; stops: [(pos, (r,g,b,a)), ...], pos 0=centre."""
    cx, cy = center
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    steps = max(2, int(radius))
    for i in range(steps, 0, -1):           # outside-in so inner rings overwrite
        t = i / steps
        for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
            if p0 <= t <= p1:
                f = (t - p0) / max(1e-6, p1 - p0)
                col = tuple(int(a + (b - a) * f) for a, b in zip(c0, c1))
                r = radius * t
                d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
                break
    return img


def nebula(size, mask_poly, blobs, seed_shift=0):
    """soft drifting colour wisps clipped to the mask polygon.
    blobs: [((r,g,b), alpha), ...] - placed deterministically by index."""
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    w, h = size
    for i, (col, alpha) in enumerate(blobs):
        bx = w * (0.25 + ((i * 37 + seed_shift) % 50) / 100)
        by = h * (0.18 + ((i * 53 + seed_shift) % 64) / 100)
        rx = w * (0.18 + (i % 3) * 0.10)
        ry = rx * (0.6 + (i % 2) * 0.5)
        d.ellipse([bx - rx, by - ry, bx + rx, by + ry], fill=col + (alpha,))
    img = img.filter(ImageFilter.GaussianBlur(w * 0.10))
    return clip(img, poly_mask(size, mask_poly))


def star_specks(size, mask_poly, n, seed, ss=4):
    """randomized point stars with soft halos and tapered 4-point diffraction
    glints on the brightest, clipped to the mask. Glints/halos live on a single
    blurred layer (O(1) blurs regardless of n) so the rays read soft, not stiff;
    crisp cores sit on top."""
    glow = Image.new("RGBA", size, (0, 0, 0, 0))   # halos + spikes → blurred into soft rays
    core = Image.new("RGBA", size, (0, 0, 0, 0))   # crisp star centres, kept sharp
    dg = ImageDraw.Draw(glow); dc = ImageDraw.Draw(core)
    r2 = random.Random(seed)
    xs = [p[0] for p in mask_poly]; ys = [p[1] for p in mask_poly]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)

    def spike(draw, x, y, dx, dy, length, halfw, fill):
        # a tapered triangle from a short base across the centre out to a point
        px, py = -dy * halfw, dx * halfw
        draw.polygon([(x + px, y + py), (x - px, y - py),
                      (x + dx * length, y + dy * length)], fill=fill)

    for _ in range(n):
        x = r2.uniform(x0 + (x1 - x0) * 0.12, x1 - (x1 - x0) * 0.12)
        y = r2.uniform(y0 + (y1 - y0) * 0.08, y1 - (y1 - y0) * 0.08)
        rr = r2.choice([1.2, 1.6, 2.2, 3.2]) * ss
        a = r2.randint(110, 235)
        col = r2.choice([(220, 238, 255), (170, 205, 255), (228, 224, 255)])
        dg.ellipse([x - rr * 2.4, y - rr * 2.4, x + rr * 2.4, y + rr * 2.4],
                   fill=col + (int(a * 0.22),))                       # soft halo
        if rr > 2.4 * ss:                                            # tapered glint on the biggest
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                spike(dg, x, y, dx, dy, rr * 3.4, max(1.0, rr * 0.45), col + (int(a * 0.55),))
            for dx, dy in ((.707, .707), (-.707, .707), (.707, -.707), (-.707, -.707)):
                spike(dg, x, y, dx, dy, rr * 1.5, max(1.0, rr * 0.28), col + (int(a * 0.28),))
        dc.ellipse([x - rr * 0.7, y - rr * 0.7, x + rr * 0.7, y + rr * 0.7], fill=col + (a,))

    glow = glow.filter(ImageFilter.GaussianBlur(max(1.0, ss * 1.0)))
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    out.alpha_composite(glow)
    out.alpha_composite(core)
    return clip(out, poly_mask(size, mask_poly))


# ── constructs ───────────────────────────────────────────────────────────

def facet_gem(size, outline, table, light_deg, base, seed, ss=4):
    """faceted gem: quad facets between the outline polygon and an inner table
    polygon (same vertex count), plus the table itself. Per-facet brightness =
    0.55 + 0.45*cos(facet_normal - light), pale facet edges, specular streaks
    on the facets facing the light. base: (r,g,b) body colour."""
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    nv = len(outline)
    light = math.radians(light_deg)
    cx = sum(p[0] for p in outline) / nv
    cy = sum(p[1] for p in outline) / nv

    def shade(brightness, alpha=235):
        return (min(255, int(base[0] * brightness)),
                min(255, int(base[1] * brightness)),
                min(255, int(base[2] * brightness)), alpha)

    lit = []
    for i in range(nv):
        quad = [outline[i], outline[(i + 1) % nv],
                table[(i + 1) % nv], table[i]]
        fx = sum(p[0] for p in quad) / 4 - cx
        fy = sum(p[1] for p in quad) / 4 - cy
        ang = math.atan2(fy, fx)
        b = 0.55 + 0.45 * math.cos(ang - light)
        lit.append((b, quad))
        d.polygon(quad, fill=shade(0.45 + b * 0.85))
    d.polygon(table, fill=shade(1.05, 245))            # table catches the most light
    for _, quad in lit:                                # pale facet edge lines
        d.line(quad + [quad[0]], fill=(235, 245, 255, 140), width=ss)
    d.line(list(table) + [table[0]], fill=(245, 250, 255, 170), width=ss)
    # specular streaks across the two best-lit facets
    r2 = random.Random(seed)
    for b, quad in sorted(lit, key=lambda t: -t[0])[:2]:
        mx = sum(p[0] for p in quad) / 4
        my = sum(p[1] for p in quad) / 4
        ln = (abs(quad[0][0] - quad[2][0]) + abs(quad[0][1] - quad[2][1])) * 0.3
        a = math.atan2(quad[1][1] - quad[0][1], quad[1][0] - quad[0][0])
        streak = Image.new("RGBA", size, (0, 0, 0, 0))
        ds = ImageDraw.Draw(streak)
        ds.line([(mx - ln * math.cos(a), my - ln * math.sin(a)),
                 (mx + ln * math.cos(a), my + ln * math.sin(a))],
                fill=(255, 255, 255, r2.randint(120, 170)), width=2 * ss)
        img.alpha_composite(streak.filter(ImageFilter.GaussianBlur(2 * ss)))
    return img


# ── io ───────────────────────────────────────────────────────────────────

def save(img, path, ss=4):
    """LANCZOS-downsample by ss and write; warns past the size budget."""
    out = img.resize((img.width // ss, img.height // ss), Image.LANCZOS)
    out.save(path, optimize=True)
    kb = path.stat().st_size // 1024
    flag = "  ⚠ over 300 KB budget" if kb > 300 else ""
    print(f"{path.name}: {kb} KB{flag}")
    return out


def save_ora(path, layers, ss=4):
    """Write an OpenRaster .ora (the open layered format - Krita/GIMP) from
    [(name, RGBA image)] given BOTTOM-FIRST. Each layer is LANCZOS-downsampled
    by ss like save(). The .ora is a hand-editing companion; the scripts stay
    the canonical source (re-bake overwrites the PNGs, not the .ora)."""
    import io as _io
    import zipfile
    from xml.sax.saxutils import quoteattr

    small = [(n, im.resize((im.width // ss, im.height // ss), Image.LANCZOS))
             for n, im in layers]
    W, H = small[0][1].size
    merged = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for _, im in small:
        merged.alpha_composite(im)

    def png_bytes(im):
        b = _io.BytesIO(); im.save(b, "PNG", optimize=True); return b.getvalue()

    stack = ['<?xml version="1.0" encoding="UTF-8"?>',
             f'<image version="0.0.3" w="{W}" h="{H}">', "  <stack>"]
    for i, (name, _) in reversed(list(enumerate(small))):     # ORA stacks top-first
        stack.append(f'    <layer name={quoteattr(name)} src="data/layer{i}.png" '
                     'composite-op="svg:src-over" opacity="1.0" x="0" y="0"/>')
    stack += ["  </stack>", "</image>"]

    thumb = merged.copy(); thumb.thumbnail((256, 256), Image.LANCZOS)
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(zipfile.ZipInfo("mimetype"), "image/openraster",
                   compress_type=zipfile.ZIP_STORED)
        z.writestr("stack.xml", "\n".join(stack))
        for i, (_, im) in enumerate(small):
            z.writestr(f"data/layer{i}.png", png_bytes(im))
        z.writestr("mergedimage.png", png_bytes(merged))
        z.writestr("Thumbnails/thumbnail.png", png_bytes(thumb))
    print(f"{path.name}: {path.stat().st_size // 1024} KB ({len(small)} layers)")
