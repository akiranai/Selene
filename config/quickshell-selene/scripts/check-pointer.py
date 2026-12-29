#!/usr/bin/env python3
"""check-pointer.py - the mouse pointers (pointer-theme.py) and what puts them in place (build-cursor-theme.sh).
Every name a program may ask for is there and leads to a drawing, in every palette the pointer stands out, and the
theme is drawn again when its colours or its size changed, only then, and also for the plugin that lets it grow."""
import glob, json, os, re, shutil, subprocess, sys, tempfile, zipfile
import xml.etree.ElementTree as xml

here = os.path.dirname(os.path.abspath(__file__))
older = bool(shutil.which('rsvg-convert') and shutil.which('xcursorgen'))      # else there are no pictures for older programs
bad = []
def ok(what, right, more=''):
    if not right: bad.append(what); print(f'  FAIL  {what} {more}')

# what web pages (CSS) and the protocol cursor-shape may ask for, then Hyprland itself, then old programs
WANT = '''default context-menu help pointer progress wait cell crosshair text vertical-text alias copy move no-drop not-allowed grab grabbing
e-resize n-resize ne-resize nw-resize s-resize se-resize sw-resize w-resize ew-resize ns-resize nesw-resize nwse-resize col-resize row-resize
all-scroll zoom-in zoom-out all-resize dnd-ask dnd-copy dnd-link dnd-move dnd-none pirate fleur left_side right_side top_side bottom_side
top_left_corner top_right_corner bottom_left_corner bottom_right_corner left_ptr right_ptr left_ptr_watch watch xterm hand1 hand2 cross
question_arrow sb_h_double_arrow sb_v_double_arrow sb_up_arrow sb_down_arrow sb_left_arrow sb_right_arrow size_all size_hor size_ver size_bdiag
size_fdiag split_h split_v openhand closedhand forbidden half-busy link draft color-picker X_cursor center_ptr whats_this'''.split()

def light(c):      # how bright a colour is to the eye, 0..1
    v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return sum(f * (x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4) for f, x in zip((.2126, .7152, .0722), v))
def apart(a, b): a, b = sorted((light(a), light(b))); return (b + .05) / (a + .05)

def look(theme, name, edge=.1):
    have, frames = [], 0
    for f in glob.glob(theme + '/hyprcursors/*.hlc'):
        with zipfile.ZipFile(f) as z:
            meta = z.read('meta.hl').decode(); have += [os.path.basename(f)[:-4]] + re.findall(r'define_override = (\S+)', meta)
            spot = [float(re.search(rf'hotspot_{k} = (\S+)', meta)[1]) for k in 'xy']; ok(f'{name}: the point that counts', all(edge < v < 1 - edge for v in spot), f'{f} {spot}')
            for svg in re.findall(r'define_size = 0, ([^,\s]+)', meta):
                frames += 1; tree = xml.fromstring(z.read(svg)); ids = {e.get('id') for e in tree.iter() if e.get('id')}
                used = set(re.findall(r'url\(#(\w+)\)', z.read(svg).decode())); ok(f'{name}: colours that exist', used <= ids, f'{svg} {used - ids}')
    ok(f'{name}: every name', set(WANT) <= set(have), sorted(set(WANT) - set(have))); ok(f'{name}: no name twice', len(have) == len(set(have)), sorted({n for n in have if have.count(n) > 1}))
    if older:
        x = os.listdir(theme + '/cursors'); ok(f'{name}: the same names for older programs', set(x) == set(have), sorted(set(x) ^ set(have)))
        ok(f'{name}: no name leads nowhere', all(open(os.path.join(theme, 'cursors', n), 'rb').read(4) == b'Xcur' for n in x))
    return frames

with tempfile.TemporaryDirectory() as t:
    # ── the drawings, in several palettes: Selene's own, by day, all grey, black, red, and both colours the same ──
    for name, colours in {'own': {}, 'day': dict(low='#0a5a66', high='#30208a', night='#e8ecff', deep='#ffffff'), 'grey': dict(low='#808080', high='#404040', night='#202020', deep='#000000'),
                          'black': dict(low='#000000', high='#000000', night='#000000', deep='#000000'), 'red': dict(low='#c01818', high='#701010', night='#300505', deep='#100000'), 'one': dict(low='#e2b96a', high='#e2b96a')}.items():
        r = subprocess.run([sys.executable, here + '/pointer-theme.py', f'{t}/{name}', *(f'{k}={v}' for k, v in colours.items())], capture_output=True, text=True)
        ok(f'{name}: is drawn', r.returncode == 0, r.stderr[-300:])
        if r.returncode: continue
        n = look(f'{t}/{name}', name); ok(f'{name}: few enough pictures to load', n <= 200, n)
        with zipfile.ZipFile(f'{t}/{name}/hyprcursors/default.hlc') as z: svg = z.read('default-00.svg').decode()
        edge = re.findall(r'stop-color="(#\w+)"', svg); inside = re.findall(r'<path [^>]*fill="(#\w+)"', svg)
        ok(f'{name}: dark inside', max(map(light, inside)) <= .04, inside); ok(f'{name}: its edge stands out', min(apart(e, i) for e in edge for i in inside) >= 3, (edge, inside))

    # ── the golden look: the same names, its three colours in place of those of the pictures ──
    r = subprocess.run([sys.executable, here + '/pointer-theme.py', t + '/golden', 'look=golden', 'body=#0c1230', 'line=#ffffff', 'second=#102030'], capture_output=True, text=True)
    ok('golden: is drawn', r.returncode == 0, r.stderr[-300:]); look(t + '/golden', 'golden', 0); names = {}
    for f in glob.glob(t + '/golden/hyprcursors/*.hlc'):
        with zipfile.ZipFile(f) as z:
            meta = z.read('meta.hl').decode(); names.update(dict.fromkeys([os.path.basename(f)[:-4]] + re.findall(r'define_override = (\S+)', meta), os.path.basename(f)[:-4]))
            for n in z.namelist():
                if n.endswith('.svg'): ok('golden: only its own colours', not re.search('#bfe3ff|#141d44', z.read(n).decode(), re.I), n)
    drawing = zipfile.ZipFile(t + '/golden/hyprcursors/default.hlc').read('default-00.svg').decode(); ok('golden: its colour and its outline, not mixed up', '#0c1230' in drawing and '#ffffff' in drawing); ok('golden: a size is not the plain arrow', names.get('size-bdiag') == 'size_bdiag', names.get('size-bdiag'))
    ok('golden: those who drew it are named', {'AUTHORS', 'LICENSE'} <= set(os.listdir(t + '/golden')))

    # ── putting it in place, in a home of its own, with only the programs it needs (none for the older pictures) and a Hyprland that writes down what it is told ──
    home, tools = t + '/home', t + '/bin'; conf = home + '/.config/selene'; theme = home + '/.local/share/icons/Selene-cursors'; os.makedirs(conf); os.makedirs(tools)
    open(tools + '/hyprctl', 'w').write('''#!/bin/sh
echo "$*" >> "$HOME/told"
case "$1" in getoption) cat "$HOME/plugin" 2>/dev/null || echo "no such option" ;; eval) echo "$2" | sed -n 's/.*resolution = \\([0-9-]*\\).*/{"int": \\1}/p' > "$HOME/plugin.new"; mv "$HOME/plugin.new" "$HOME/plugin" ;; esac
'''); os.chmod(tools + '/hyprctl', 0o755)
    for p in 'bash sh jq python3 sha1sum cut awk grep sed cat wc mv mkdir dirname flock'.split(): os.symlink(shutil.which(p), f'{tools}/{p}')
    env = {**{k: v for k, v in os.environ.items() if not k.startswith(('XDG_', 'HYPR'))}, 'HOME': home, 'PATH': tools, 'XDG_RUNTIME_DIR': t}
    def put(name, what): open(f'{conf}/{name}', 'w').write(json.dumps(what))
    def build(*how):
        open(home + '/told', 'w').close(); r = subprocess.run(['bash', here + '/build-cursor-theme.sh', *how], env=env, capture_output=True, text=True)
        ok('the builder ends well', r.returncode == 0, (r.stdout + r.stderr)[-400:]); return open(home + '/told').read()
    def drawn(**colours): subprocess.run([sys.executable, here + '/pointer-theme.py', t + '/same', *(f'{k}={v}' for k, v in colours.items())], check=True, capture_output=True, env=env); return pictures(t + '/same') == pictures(theme)
    def pictures(d):
        with zipfile.ZipFile(d + '/hyprcursors/pointer.hlc') as z: return [z.read(n) for n in sorted(z.namelist())]

    told = build(); ok('nothing is set: Selene\'s own colours', drawn()); ok('it is shown, in the usual size', 'setcursor Selene-cursors 24' in told, told)
    put('palette.json', {'night': {'aurora-low': '#c08020', 'aurora-high': '#802040'}}); put('selene.json', {'cursorSize': 30, 'paletteTokens': {'midnight': '#200810', 'void': '#100408'}})
    told = build('--if-changed'); ok('the northern light of the palette', drawn(low='#c08020', high='#802040', night='#200810', deep='#100408')); ok('its size', 'setcursor Selene-cursors 30' in told, told)
    ok('and nothing without need', build('--if-changed') == '' and build() != '')
    put('selene.json', {'cursorSize': 30, 'cursorLightColor': '#30c060', 'cursorLightColor2': '', 'cursorBodyColor': '#e2b96a'})
    build('--if-changed'); ok('a colour of one\'s own goes before, the other stays', drawn(low='#30c060', high='#802040'))
    put('selene.json', {'cursorSize': 'big', 'cursorLightColor': 'green; rm', 'cursorLightColor2': '#12'}); told = build(); ok('nonsense counts as nothing', drawn(low='#c08020', high='#802040') and 'setcursor Selene-cursors 24' in told, told)
    put('selene.json', {'cursorLook': 'golden', 'cursorBodyColor': '#30c060', 'cursorOutlineColor': '', 'paletteTokens': {'midnight': '#200810', 'gold': '#c0a020'}})
    build('--if-changed'); ok('the golden look, in a colour of one\'s own', drawn(look='golden', body='#30c060', line='#200810'))
    put('selene.json', {'cursorLook': 'golden', 'paletteTokens': {'gold': '#c0a020', 'indigo': '#203040'}}); build('--if-changed'); ok('or in the palette\'s gold', drawn(look='golden', body='#c0a020', second='#203040'))
    put('selene.json', {'cursorLook': 'aurora', 'cursorBodyColor': '#30c060'}); build('--if-changed'); ok('and back', drawn(low='#c08020', high='#802040'))
    # the plugin keeps its large pictures as long as name and size are the same: they must differ each time
    json.dump({'int': -1}, open(home + '/plugin', 'w')); seen = [-1]
    for _ in range(4):
        told = build(); n = re.findall(r'resolution = (-?\d+)', told); ok('the grown pointer is drawn again', len(n) == 1 and told.index('eval') < told.index('setcursor'), told); seen += map(int, n)
    size = lambda n: 144 if n == -1 else n
    ok('each time in another size, by one pixel', all(size(a) != size(b) and abs(size(b) - 144) <= 1 for a, b in zip(seen, seen[1:])), seen)
    ok('nothing is left lying about', sorted(os.listdir(home + '/.local/share/icons')) == ['Selene-cursors'], os.listdir(home + '/.local/share/icons'))

print('some checks failed' if bad else 'all good'); sys.exit(bool(bad))
