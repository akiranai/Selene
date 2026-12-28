# stardust: read by ../gen-effects.py
SAND='''
vec3 gold(float h) { return h < 0.55 ? mix(uGold, uWarm, h * 1.4) : h < 0.84 ? mix(uWarm, vec3(1.0), 0.35) : mix(uCyan, uLight, 0.5); }
'''
GR=SAND+'''void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    float r = length(vAt), dot_ = smoothstep(1.0, 0.40, r), big = vHow.y, blink = 0.60 + 0.40 * sin(hypr_elapsed * (7.0 + 12.0 * vH.y) + vH.x * 60.0); vec3 c = mix(vOwn.rgb, gold(vH.z), smoothstep(0.02, 0.35, vHow.x));
    color = vec4(c * (0.75 + 0.45 * blink), 0.80) * dot_ * vOwn.a * (1.0 - big) + fxLight(gold(vH.z) * fxStar(vAt * 1.5, 0.55) * smoothstep(1.0, 0.7, r) * blink * vOwn.a * big * 1.2); }'''
ORB='''out vec2 hypr_uv;     // the plugin wants it
out vec2 vAt; out vec4 vOwn, vH, vHow;
void main() {   // every grain finds its way into a ring round the window
    hypr_uv = vec2(0.0); vec2 k = FX_QUAD[gl_VertexID % 6] * 2.0 - 1.0, cell, dims; vAt = k; vOwn = vH = vHow = vec4(0.0); gl_Position = fxPark(); if (!fxCell(gl_InstanceID, vec2(15.0), 5200, cell, dims)) return;
    vec2 size = hypr_size / dims; vec4 h = vec4(fxH22(cell + hypr_seed.xy * 61.0), fxH22(cell * 1.7 + 9.0 + hypr_seed.zw * 13.0)); vec2 home = (cell + 0.5 + (h.xy - 0.5) * 0.9) * size; float g = fxGone(), u = U(), w = whenGone(home) * 0.92, a = (g - w) / max(1.0 - w, 0.1); if (a <= 0.0) return;
    vec2 m = ringHeart(g), q = home - ringHeart(w); float band = 0.33 + 0.085 * floor(h.x * 5.0) + 0.060 * h.w * h.w, R = band * mix(1.12, 0.74, smoothstep(0.25, 1.0, g)) * (1.0 + 0.55 * h.y * h.y * smoothstep(0.86, 1.0, g)), th = atan(q.y, q.x) + spin() * (g - w) * 3.4 * pow(0.45 / band, 1.5) + spin() * 0.5 * fxEase(fxSat(a * 2.0));
    vec2 ring = fxRot(TILT) * (vec2(cos(th), sin(th) * FLATNESS) * R * u); float into = fxEase(fxSat((g - w) / (0.16 + 0.12 * h.y))), deep = sin(th); vec2 p = mix(home + normalize(q + 0.01) * u * 0.05 * fxSat((g - w) * 9.0), m + ring, into);
    float hid = max(smoothstep(-0.006 * u, 0.012 * u, edge(p, g)), smoothstep(0.0, 0.40, deep)), big = step(0.965, fxH1(h.w * 77.0 + h.x * 13.0)), s = u * mix(0.0021 + 0.0022 * h.y, 0.016 + 0.014 * h.y, big) * (1.0 + 0.40 * deep * into); vec4 own = fxWin(home);
    vOwn = vec4(own.a > 0.0 ? own.rgb / own.a : uMid, own.a * hid * smoothstep(0.0, 0.03, g - w) * (1.0 - smoothstep(0.84 + 0.10 * h.y, 0.92 + 0.08 * h.y, g)) * (0.72 + 0.28 * deep) * fxInTarget(p)); vH = h; vHow = vec4(a * 1.6, big, 0.0, 0.0); gl_Position = fxClip(p + k * max(s, 1.1));
}'''
RING='''
#define FLATNESS 0.27
#define TILT ((fxDice(17.0) - 0.5) * 0.75)
'''
HALO=SAND+'''
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { float s = fxNoise(px / 1.7); w.rgb = mix(w.rgb, gold(0.4 * s) * (0.55 + 0.75 * s) * w.a, smoothstep(0.35, 1.0, near) * 0.75); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), end = 1.0 - smoothstep(0.84, 0.99, g), there = smoothstep(0.10, 0.42, g) * end; vec2 c = (px - ringHeart(g)) / u, q = fxRot(-TILT) * c; q.y /= FLATNESS; float r = length(q) / mix(1.12, 0.74, smoothstep(0.25, 1.0, g)), an = atan(q.y, q.x), front = max(smoothstep(-0.004, 0.012, d / u), smoothstep(0.02, 0.55, sin(an)));    // behind the planet, and softly out of it to the front
    float bands = 0.35 + 0.65 * fxNoise(vec2(r * 46.0, 3.0)) * (0.6 + 0.6 * fxNoise(vec2(r * 130.0, 7.0))), in_ = smoothstep(0.31, 0.345, r) * smoothstep(0.80, 0.66, r) * (1.0 - 0.85 * exp(-pow((r - 0.565) * 60.0, 2.0))), sheen = 0.55 + 0.45 * cos(an - t * 0.8), last = smoothstep(SHUT - 0.12, SHUT, g) * (1.0 - smoothstep(SHUT + 0.04, 1.0, g));
    vec3 k = mix(uGold, uWarm, bands); return vec4(k * 0.8, 1.0) * in_ * bands * there * front * 0.42 + fxLight(k * in_ * bands * sheen * there * front * 0.42 + uWarm * (exp(-abs(d / u) * 90.0) * 0.75 + exp(-abs(d / u) * 14.0) * 0.16) * on * (1.0 - smoothstep(SHUT, 1.0, g)) + mix(uWarm, vec3(1.0), 0.4) * (fxStar(px - ringHeart(g), u * (0.03 + 0.07 * last)) + 0.6 * exp(-length(c) * 13.0)) * last);
}
'''

# Halo: the window becomes a small planet with a ring of golden dust.
look('stardust',[.20,.22,.20,.22],[('window',window(HALO,PULL='0.10',SOFT='0.003')),('orbit',HEAD+'in vec2 vAt;\nin vec4 vOwn, vH, vHow;\n'+GR,ORB,(5200,6))],move=0,define=dict(ROUGH='0.030',SHUT='0.80'),helper=RING)
