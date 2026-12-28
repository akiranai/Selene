#!/usr/bin/env python3
"""gen-effects.py: writes the packages of Selene's window effects (one folder each, for hyprimate) from _shared/ and _looks/.

An effect is a few passes one over the other: `window` is what is left of the window itself with the light along its edge, the others are
the things it turns into, each kind an instanced mesh that a vertex shader moves. What the looks have in common lies in _shared/:
  selene-fx.glsl   chance (fxDice: no two windows go the same way), noise, light, the palette
  moves.glsl       how an effect goes over the window: MOVE 0 closes from the edges to the middle, 1 whirls up, 2 goes with the wind
  window.frag, pieces.vert, trails.vert   the usual passes; every look sets their numbers with #defines
_looks/<effect>.py says which passes a look has and draws its pieces. bounds = room to draw round the window [left, top, right, bottom], as parts
of the window; (1 + left + right) * (1 + top + bottom) stays under 3.3, so that a fullscreen 3440x1440 window fits hyprimate's 16.7 million pixels.

All packages take the same parameters, so what Effects.qml sends fits whichever effect is chosen. The defaults are the stock palette.
Run it after every change here; the packages are kept in the repository, nobody needs Python to install them."""
import glob, json, os, shutil
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
SRC = {k: open(HERE + '_shared/' + k).read() for k in ('selene-fx.glsl', 'moves.glsl', 'window.frag', 'pieces.vert', 'trails.vert')}


def hexrgb(h):
    h = h.lstrip('#'); return [round(int(h[i:i + 2], 16) / 255, 3) for i in (0, 2, 4)]


PALETTE = {"uGold": "#e2b96a", "uAstral": "#5a4a9c", "uVoid": "#060818", "uCyan": "#8fd0ff", "uAurora": "#7fdcb0", "uMagenta": "#9d5bd2",
           # the colours of the paintings (Painted.qml): shadow, middle, light; sky; aurora; small lights
           "uShade": "#0a1030", "uMid": "#3a55b8", "uLight": "#e6ecff", "uHaze": "#4a55c8", "uSky": "#05071c", "uLow": "#1a1a52",
           "uWarm": "#ffe2a8", "uGlowLow": "#2fb4c8", "uGlowHigh": "#5a4bd8"}
PARAMETERS = {"radius": {"type": "float", "default": 10, "min": 0, "max": 64}}
PARAMETERS.update({k: {"type": "vec3", "default": hexrgb(v), "min": 0, "max": 1} for k, v in PALETTE.items()})
LICENCE = '// SPDX-License-Identifier: GPL-3.0-or-later\n'
HEAD = LICENCE + 'layout(location = 0) out vec4 color;\n'
SQUARE = 'float fxSq(float x) { return x * x; }\nvec2 fxSq(vec2 x) { return x * x; }\n'
made = []


def square(code):
    """pow(x, 2.0) is undefined for x < 0: write fxSq(x) instead"""
    i = 0
    while True:
        i = code.find('pow(', i)
        if i < 0: return code
        j, deep = i + 4, 1
        while deep: deep += (code[j] == '(') - (code[j] == ')'); j += 1
        a = code[i + 4:j - 1]; k = a.rfind(',')
        if a[k + 1:].strip() == '2.0' and a[:k].count('(') == a[:k].count(')'): code = code[:i] + 'fxSq(' + a[:k] + ')' + code[j:]; i += 5
        else: i += 4


defs = lambda **k: ''.join(f'#define {a} {b}\n' for a, b in k.items())
full = lambda code: HEAD + code                                                     # a pass over the whole target
window = lambda material, **k: defs(**k) + SRC['window.frag'].replace('//MAT', material)
# n small pictures that leave the window's edge and fly
pieces = lambda frag, n, **k: ('pieces', HEAD + 'in vec2 vAt;\nin vec4 vOwn, vH, vHow;\n' + frag,
                               defs(COUNT=n, **{**dict(TILE='30.0', LIFE='0.34', BIG='2.0', ROLL='6.0', WAVE='9.0', FLIP='0.0'), **k}) + SRC['pieces.vert'], (n, 6))
# n lines of light that follow the same ways
trails = lambda frag, n, segs=14, **k: ('trails', HEAD + 'in vec2 vAt;\nin vec4 vOwn, vH;\nin float vAge;\n' + frag,
                                        defs(TCOUNT=n, SEGS=segs, **{**dict(TTILE='60.0', TLIFE='0.40', TLEN='0.35', TWIDE='0.006'), **k}) + SRC['trails.vert'], (n, segs * 6))


def look(name, bounds, passes, move=0, define={}, pictures={}, helper=''):
    """passes: [(kind, fragment shader, vertex shader or nothing, (instances, vertices of one))]"""
    d = HERE + name; shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
    open(d + '/selene-fx.glsl', 'w').write(SRC['selene-fx.glsl'])
    open(d + '/moves.glsl', 'w').write(LICENCE + defs(MOVE=move, **define) + SQUARE + square(SRC['moves.glsl'] + helper))
    P, M = [], {}
    for n, p in enumerate(passes):
        kind, frag, vert, count = (list(p) + [None] * 4)[:4]
        if any(x['name'] == kind for x in P): kind += str(n)                         # hyprimate wants a name of its own for every pass
        q = dict(name=kind, phase='render', fragment=kind + '.frag', outputs=['output'], blend='premultiplied', clear=n == 0)
        open(f'{d}/{kind}.frag', 'w').write(square(frag))
        if vert:
            q['vertex'] = kind + '.vert'; q['mesh'] = kind; M[kind] = dict(primitive='triangles', count=count[1], instances=count[0])
            open(f'{d}/{kind}.vert', 'w').write(square(vert))
        used = {s: s for s in pictures if s in frag}
        if used: q['inputs'] = used
        P.append(q)
    m = dict(version=1, events=['open', 'close'], bounds=bounds, blur_mask=True, helpers=['selene-fx.glsl', 'moves.glsl'], parameters=PARAMETERS)
    if pictures:
        m['textures'] = {s: dict(path=f, filter='linear', wrap='clamp') for s, f in pictures.items()}
        for f in pictures.values(): shutil.copyfile(HERE + '_shared/pictures/' + f, f'{d}/{f}')
    if M: m['meshes'] = M
    json.dump(m | dict(passes=P), open(d + '/effect.json', 'w'), indent=1); made.append(name)
    assert (1 + bounds[0] + bounds[2]) * (1 + bounds[1] + bounds[3]) <= 3.3, name + ': too much room round the window'


# a thin mist of light along the edge: two colours, how strong, how wide
MIST='''
vec4 mist(vec2 px, vec2 from, float d, float g, float t, float on, vec3 a, vec3 b, float strong, float wide_) {
    float u = U(), x = d / u, end = 1.0 - smoothstep(SHUT, 1.0, g); vec2 q = px / u * 3.0 + hypr_seed.xy * 7.0 + vec2(t * 0.35, -t * 0.25); float n1 = fxFbm(q + fxFbm(q * 0.8 + t * 0.4) * 1.4), n2 = fxFbm(q * 2.6 - t * 0.8);
    float env = exp(-pow(x / (x > 0.0 ? wide_ * 1.3 : wide_ * 0.55), 2.0)) * smoothstep(0.16, 0.0, fxBox(from - hypr_size * 0.5, hypr_size * 0.5, radius) / u) * on * end, dens = smoothstep(0.34, 0.80, n1 * 0.7 + n2 * 0.4); 
    return vec4(mix(a, b, dens), 1.0) * env * (0.12 + dens) * strong * 0.8 + fxLight(b * (exp(-abs(x + 0.012 + 0.05 * (n1 - 0.5)) * 85.0) * (0.35 + dens) + 0.18 * exp(-abs(x) * 16.0)) * strong * on * end * smoothstep(0.10, 0.0, fxBox(from - hypr_size * 0.5, hypr_size * 0.5, radius) / u));
}
'''

if __name__ == "__main__":
    for f in sorted(glob.glob(HERE + "_looks/*.py")): exec(compile(open(f).read(), f, "exec"))
    print(len(made), "effects:", ", ".join(made))
