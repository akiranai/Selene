#!/usr/bin/env bash
# build-cursor-theme.sh - recolor the Selene cursor templates from the live
# palette tokens and rebuild + install + apply the theme.
#
# Sources: assets/cursors/ (svg frames + metadata.json + meta.hl per shape,
# aliases.txt, manifest/index/AUTHORS/LICENSE - see assets/cursors/README.md).
# Outputs: ~/.local/share/icons/Selene-cursors (hyprcursors/ .hlc zips for
# Wayland, cursors/ xcursor binaries for XWayland, recolored cursors_scalable/).
# Hooked from apply-palette.sh; safe to run standalone.
#
# Colour mapping (template placeholder → live token):
#   #bfe3ff BODY      → gold      (the cursor matches Selene's gold identity)
#   #0c1230 OUTLINE   → midnight
#   #141d44 SECONDARY → indigo
set -eu
SELJSON="$HOME/.config/selene/selene.json"
SDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$SDIR/../assets/cursors"
OUT="$HOME/.local/share/icons/Selene-cursors"
command -v jq >/dev/null || { echo "jq required"; exit 1; }
command -v rsvg-convert >/dev/null || { echo "rsvg-convert required"; exit 1; }
command -v xcursorgen >/dev/null || { echo "xcursorgen required"; exit 1; }

tok() { jq -r --arg k "$1" --arg d "$2" '.paletteTokens[$k] // $d' "$SELJSON" 2>/dev/null || echo "$2"; }
# user overrides (Settings ▸ Motion ▸ Pointer) - "" / absent / malformed = follow the palette.
# Overrides live in selene.json so they survive palette changes (apply-palette re-runs us).
ov() { jq -r --arg k "$1" '.[$k] // empty' "$SELJSON" 2>/dev/null | grep -E '^#[0-9a-fA-F]{6}$' || true; }
GOLD=$(ov cursorBodyColor);        [ -n "$GOLD" ]     || GOLD=$(tok gold "#e2b96a")
MIDNIGHT=$(ov cursorOutlineColor); [ -n "$MIDNIGHT" ] || MIDNIGHT=$(tok midnight "#0c1230")
INDIGO=$(tok indigo "#141d44")

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

GOLD="$GOLD" MIDNIGHT="$MIDNIGHT" INDIGO="$INDIGO" SRC="$SRC" OUT="$OUT" TMP="$TMP" \
python3 - <<'PYEOF'
import json, os, re, shutil, subprocess, sys, zipfile

GOLD, MIDNIGHT, INDIGO = os.environ['GOLD'], os.environ['MIDNIGHT'], os.environ['INDIGO']
SRC, OUT, TMP = os.environ['SRC'], os.environ['OUT'], os.environ['TMP']
SIZES = (24, 32, 48, 64)          # declared xcursor sizes; canvas is 32 units = nominal 24

def recolor(svg):
    svg = re.sub('#bfe3ff', GOLD, svg, flags=re.I)
    svg = re.sub('#0c1230', MIDNIGHT, svg, flags=re.I)
    svg = re.sub('#141d44', INDIGO, svg, flags=re.I)
    return svg

scal = os.path.join(SRC, 'scalable')
shapes = sorted(d for d in os.listdir(scal)
                if os.path.isdir(os.path.join(scal, d)) and not os.path.islink(os.path.join(scal, d)))

st_scal = os.path.join(TMP, 'cursors_scalable')
st_hypr = os.path.join(TMP, 'hyprcursors')
st_x    = os.path.join(TMP, 'cursors')
for d in (st_scal, st_hypr, st_x): os.makedirs(d)

# two phases so all rsvg renders run in a thread pool (they're subprocesses - the
# serial loop was the whole build time), then xcursorgen per shape
from concurrent.futures import ThreadPoolExecutor

renders = 0
render_jobs = []          # (svg_path, px, png_path)
shape_cfgs = {}           # shape -> cfg lines
for shape in shapes:
    sdir = os.path.join(scal, shape)
    frames = json.load(open(os.path.join(sdir, 'metadata.json')))
    odir = os.path.join(st_scal, shape); os.makedirs(odir)
    shutil.copy(os.path.join(sdir, 'metadata.json'), odir)

    # recolored svgs (staged scalable set + zip + render source)
    for fr in frames:
        svg = recolor(open(os.path.join(sdir, fr['filename'])).read())
        open(os.path.join(odir, fr['filename']), 'w').write(svg)

    # hyprcursor .hlc = zip of svgs + meta.hl
    with zipfile.ZipFile(os.path.join(st_hypr, shape + '.hlc'), 'w', zipfile.ZIP_DEFLATED) as z:
        z.write(os.path.join(sdir, 'meta.hl'), 'meta.hl')
        for fr in frames:
            z.write(os.path.join(odir, fr['filename']), fr['filename'])

    # xcursor: render the 32-unit canvas at S*32/24 px per declared size S
    cfg = []
    for S in SIZES:
        P = round(S * 32 / 24)
        k = P / 32.0
        for fr in frames:
            png = os.path.join(TMP, f"{shape}-{fr['filename'][:-4]}-{S}.png")
            render_jobs.append((os.path.join(odir, fr['filename']), P, png))
            line = f"{S} {round(fr['hotspot_x']*k)} {round(fr['hotspot_y']*k)} {png}"
            if 'delay' in fr: line += f" {fr['delay']}"
            cfg.append(line)
    shape_cfgs[shape] = cfg

def render(job):
    svg, px, png = job
    subprocess.run(['rsvg-convert', '-w', str(px), '-h', str(px), svg, '-o', png], check=True)
def gen(shape):
    cfgp = os.path.join(TMP, shape + '.cfg')
    open(cfgp, 'w').write('\n'.join(shape_cfgs[shape]) + '\n')
    subprocess.run(['xcursorgen', cfgp, os.path.join(st_x, shape)], check=True)

with ThreadPoolExecutor(max_workers=os.cpu_count() or 8) as pool:
    list(pool.map(render, render_jobs))          # list() re-raises worker errors
    renders = len(render_jobs)
    list(pool.map(gen, shape_cfgs))

# alias symlinks: scalable set mirrors the source links; xcursor set from aliases.txt
for name in os.listdir(scal):
    p = os.path.join(scal, name)
    if os.path.islink(p):
        os.symlink(os.readlink(p), os.path.join(st_scal, name))
for line in open(os.path.join(SRC, 'aliases.txt')):
    parts = line.split()
    if len(parts) == 2:
        os.symlink(parts[1], os.path.join(st_x, parts[0]))

# install: replace the three generated dirs + top-level files
os.makedirs(OUT, exist_ok=True)
for sub in ('cursors_scalable', 'hyprcursors', 'cursors'):
    dest = os.path.join(OUT, sub)
    if os.path.exists(dest): shutil.rmtree(dest)
    shutil.move(os.path.join(TMP, sub), dest)
for f in ('manifest.hl', 'index.theme', 'AUTHORS', 'LICENSE'):
    shutil.copy(os.path.join(SRC, f), OUT)

print(f"cursor theme: {len(shapes)} shapes, {renders} renders → {OUT}")
PYEOF

# live apply (reloads the cursor manager; dynamic-cursors re-preloads its highres set).
# Size follows the Settings knob (selene.json cursorSize), not the login-time env.
CSIZE=$(jq -r '.cursorSize // 24' "$SELJSON" 2>/dev/null | grep -E '^[0-9]+$' || echo 24)
hyprctl setcursor Selene-cursors "$CSIZE" >/dev/null 2>&1 || true
echo "cursor theme applied (gold=$GOLD)"
