#!/usr/bin/env python3
"""Normalize an imported colour source into a Selene palette JSON (printed to stdout).

Usage:
  import-palette.py --gpl <file.gpl>
  import-palette.py --base16 <file.yaml|.json>
  import-palette.py --wallpaper <image>

Output shape:
  { "name": str, "mode": "accent"|"theme", "accent": "#rrggbb",
    "swatches": ["#rrggbb", ...],                 # source colours (for accent picking / preview)
    "tokens": { "<token>": "#rrggbb", ... } }      # only when mode == "theme"

Selene's 15 theme tokens (see Theme.qml): void, midnight, indigo, nebula, astral,
magenta, crystal, cyan, starlight, gold, deepgold, moonstone, rose, teal, aurora.
"""
import sys, os, re, json, colorsys

# Selene built-in defaults - used as fallbacks so an imported theme is always complete.
DEFAULTS = {
    "void": "#060818", "midnight": "#0c1230", "indigo": "#141d44", "nebula": "#3a2f6e",
    "astral": "#5a4a9c", "magenta": "#9d5bd2", "crystal": "#5b8fe6", "cyan": "#8fd0ff",
    "starlight": "#bfe3ff", "gold": "#e2b96a", "deepgold": "#b8923f", "moonstone": "#f5ede4",
    "rose": "#d4899a", "teal": "#6abfbf", "aurora": "#7fdcb0",
}

def clamp(x, lo=0, hi=255): return max(lo, min(hi, int(round(x))))
def to_hex(r, g, b): return "#%02x%02x%02x" % (clamp(r), clamp(g), clamp(b))

def parse_hex(s):
    s = s.strip().lstrip("#")
    if len(s) == 3: s = "".join(c * 2 for c in s)
    if len(s) != 6: return None
    try: return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))
    except ValueError: return None

def lum(rgb):
    r, g, b = (c / 255 for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b

def hsv(rgb):
    return colorsys.rgb_to_hsv(*(c / 255 for c in rgb))  # h,s,v in 0..1

def hue_dist(a, b):  # circular distance in degrees
    d = abs(a - b) % 360
    return min(d, 360 - d)

# ── GIMP .gpl → accent-mode palette (list of swatches) ──────────────────────
def from_gpl(path):
    name = os.path.splitext(os.path.basename(path))[0]
    swatches = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.lower().startswith("gimp palette"):
                continue
            if line.lower().startswith("name:"):
                name = line.split(":", 1)[1].strip() or name
                continue
            if line.lower().startswith("columns:"):
                continue
            parts = line.split()
            if len(parts) >= 3 and all(p.isdigit() for p in parts[:3]):
                swatches.append(to_hex(int(parts[0]), int(parts[1]), int(parts[2])))
    swatches = dedupe(swatches)
    if not swatches:
        die("No colours found in GPL file")
    accent = most_saturated(swatches) or swatches[0]
    return {"name": name, "mode": "accent", "accent": accent, "swatches": swatches}

# ── base16/base24 (yaml or json) → theme-mode palette ───────────────────────
# base16 role → Selene token mapping (yellow base0A == Selene gold accent).
# role names are lowercased to match the parsed keys (base0a, not base0A)
B16_MAP = {
    "void": "base00", "midnight": "base01", "indigo": "base02", "nebula": "base03",
    "astral": "base0e", "magenta": "base0e", "crystal": "base0d", "cyan": "base0c",
    "teal": "base0c", "starlight": "base07", "gold": "base0a", "deepgold": "base09",
    "moonstone": "base05", "rose": "base08", "aurora": "base0b",
}

def from_base16(path):
    text = open(path, encoding="utf-8", errors="replace").read()
    bases, name = {}, os.path.splitext(os.path.basename(path))[0]
    data = None
    if path.lower().endswith(".json"):
        try: data = json.loads(text)
        except Exception: data = None
    if isinstance(data, dict):
        if isinstance(data.get("palette"), dict): data = {**data, **data["palette"]}      # the newer schemes
        for k, v in data.items():
            kl = str(k).lower()
            if kl in ("scheme", "name"): name = str(v) or name
            if kl.startswith("base") and isinstance(v, str):
                rgb = parse_hex(v)
                if rgb: bases[kl] = to_hex(*rgb)
    else:  # lightweight YAML/key:val line parse (no pyyaml dependency)
        for line in text.splitlines():
            line = re.sub(r"(^|\s)#.*", "", line).strip()      # a comment; "#181818" in quotes is a colour
            if ":" not in line: continue
            k, v = line.split(":", 1)
            k, v = k.strip().lower(), v.strip().strip('"').strip("'")
            if k in ("scheme", "name") and v: name = v
            if k.startswith("base"):
                rgb = parse_hex(v)
                if rgb: bases[k] = to_hex(*rgb)
    if len(bases) < 8:
        die("Not a base16/base24 scheme (need base00..base0F)")
    tokens = {tok: bases.get(role, DEFAULTS[tok]) for tok, role in B16_MAP.items()}
    accent = tokens["gold"]
    swatches = [bases[k] for k in sorted(bases)]
    return {"name": name, "mode": "theme", "accent": accent, "swatches": swatches, "tokens": tokens}

# ── wallpaper → theme-mode palette (Pillow quantization) ────────────────────
# target hue (deg) for each accent-ish token; backgrounds/text handled separately
HUE_ROLES = {
    "rose": 345, "gold": 42, "deepgold": 33, "aurora": 150,
    "teal": 175, "cyan": 195, "crystal": 215, "astral": 260, "magenta": 290,
}

def lighten(rgb, target_v=0.86):
    """Raise a colour's value (and tame saturation) so text stays legible on dark bg."""
    h, s, v = hsv(rgb)
    r, g, b = colorsys.hsv_to_rgb(h, min(s, 0.22), max(v, target_v))
    return (r * 255, g * 255, b * 255)

def raised(rgb, least=0.6):
    """Words are written in this colour on dark plates: lighter until it can be read, same hue."""
    h, s, v = hsv(rgb)
    while lum(rgb) < least and (v < 1 or s > 0.05):
        v, s = (min(1, v + 0.04), s) if v < 1 else (1, s - 0.04)
        rgb = tuple(c * 255 for c in colorsys.hsv_to_rgb(h, max(0, s), v))
    return rgb

def from_wallpaper(path):
    from PIL import Image
    im = Image.open(path).convert("RGB")
    im.thumbnail((400, 400))
    q = im.quantize(colors=16, method=Image.MEDIANCUT).convert("RGB")
    counts = q.getcolors(maxcolors=4096) or []
    rgbs = dedupe_rgb([c for _, c in counts])
    rgbs.sort(key=lum)
    name = os.path.splitext(os.path.basename(path))[0]

    tokens = dict(DEFAULTS)
    if len(rgbs) >= 6:
        # backgrounds: 4 darkest (in luminance order)
        tokens["void"], tokens["midnight"], tokens["indigo"], tokens["nebula"] = (
            to_hex(*rgbs[0]), to_hex(*rgbs[1]), to_hex(*rgbs[2]), to_hex(*rgbs[3]))
        # text: brightest two - force legibility if the image is dark
        bright, second = rgbs[-1], rgbs[-2]
        tokens["moonstone"] = to_hex(*(bright if lum(bright) >= 0.6 else lighten(bright, 0.9)))
        tokens["starlight"] = to_hex(*(second if lum(second) >= 0.5 else lighten(second, 0.78)))
    # accent roles: best near-hue match that is actually colourful, else keep Selene default
    for tok, target in HUE_ROLES.items():
        best, bestscore = None, 1e9
        for c in rgbs:
            h, s, v = hsv(c)
            if s < 0.30 or v < 0.45:          # skip muddy / dark colours
                continue
            score = hue_dist(h * 360, target) - s * 25
            if score < bestscore:
                best, bestscore = c, score
        if best is not None and hue_dist(hsv(best)[0] * 360, target) < 40:
            tokens[tok] = to_hex(*(raised(best) if tok in ("cyan", "gold", "rose", "teal", "aurora") else best))
    accent = tokens["gold"]
    return {"name": name, "drawn": True, "mode": "theme", "accent": accent,      # drawn: Config.savePaletteEntry says in the name where it is from
            "swatches": [to_hex(*c) for c in rgbs], "tokens": tokens}

# ── helpers ─────────────────────────────────────────────────────────────────
def dedupe(seq):
    seen, out = set(), []
    for x in seq:
        if x not in seen: seen.add(x); out.append(x)
    return out

def dedupe_rgb(rgbs):
    seen, out = set(), []
    for c in rgbs:
        if c not in seen: seen.add(c); out.append(c)
    return out

def most_saturated(hexes):
    best, bs = None, -1
    for h in hexes:
        rgb = parse_hex(h)
        if not rgb: continue
        _, s, v = hsv(rgb)
        if v > 0.25 and s > bs: best, bs = h, s
    return best

def die(msg):
    sys.stderr.write("import-palette: " + msg + "\n"); sys.exit(2)

def main():
    if len(sys.argv) < 3: die("usage: --gpl|--base16|--wallpaper <path>")
    mode, path = sys.argv[1], sys.argv[2]
    if not os.path.isfile(path): die("file not found: " + path)
    if mode == "--gpl":          out = from_gpl(path)
    elif mode == "--base16":     out = from_base16(path)
    elif mode == "--wallpaper":  out = from_wallpaper(path)
    else: die("unknown mode " + mode)
    print(json.dumps(out))

if __name__ == "__main__":
    main()
