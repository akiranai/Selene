"""artkit.py - shared PIL toolkit for Selene's pre-rendered art generators.

The house technique (proven on the Alt-Tab switcher crystals): render at a
supersample factor (SS, typically 4), build glows as additive stacks of
gaussian-blurred outlines, then LANCZOS-downsample.

Consumers: build-switcher-assets.py, build-ui-assets.py, build-dial-assets.py.
"""
from PIL import Image, ImageDraw, ImageFilter, ImageChops


# ── geometry ─────────────────────────────────────────────────────────────

def offset_poly(pts, dx, dy):
    return [(x + dx, y + dy) for x, y in pts]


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


# ── io ───────────────────────────────────────────────────────────────────

def save(img, path, ss=4):
    """LANCZOS-downsample by ss and write; warns past the size budget."""
    out = img.resize((img.width // ss, img.height // ss), Image.LANCZOS)
    out.save(path, optimize=True)
    kb = path.stat().st_size // 1024
    flag = "  ⚠ over 300 KB budget" if kb > 300 else ""
    print(f"{path.name}: {kb} KB{flag}")
    return out
