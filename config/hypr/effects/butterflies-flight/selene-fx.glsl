// selene-fx.glsl — shared helpers for Selene's hyprimate window effects.
// gen-manifests.py copies this file into every effect package (hyprimate helpers must live
// inside the package); edit THIS copy, then re-run the generator.
// Prepended to both vertex and fragment stages, so nothing here may use stage-only builtins.
// Coordinates: "px" = logical window pixels, origin top-left, y down.
// SPDX-License-Identifier: GPL-3.0-or-later

const vec2 FX_QUAD[6] = vec2[6](vec2(0.0, 0.0), vec2(1.0, 0.0), vec2(0.0, 1.0),
                                vec2(0.0, 1.0), vec2(1.0, 0.0), vec2(1.0, 1.0));

float fxH1(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float fxH2(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
vec2 fxH22(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.xx + q.yz) * q.zy);
}
float fxNoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(fxH2(i), fxH2(i + vec2(1.0, 0.0)), u.x),
               mix(fxH2(i + vec2(0.0, 1.0)), fxH2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fxFbm(vec2 p) {
    float v = 0.0, a = 0.55;
    for (int i = 0; i < 4; i++) { v += fxNoise(p) * a; p = p * 2.03 + 11.7; a *= 0.5; }
    return v;
}
mat2 fxRot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }
float fxEase(float t) { return t * t * (3.0 - 2.0 * t); }

float fxBox(vec2 c, vec2 h, float r) {
    vec2 d = abs(c) - h + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}
// coverage of the rounded window at a window pixel
float fxShape(vec2 px) {
    return 1.0 - smoothstep(-0.75, 0.75, fxBox(px - hypr_size * 0.5, hypr_size * 0.5, radius));
}
// 0 = the whole window, 1 = gone. Close plays forward; open plays the same story backwards.
float fxGone() { return hypr_event == 0 ? 1.0 - hypr_progress : hypr_progress; }

// window px -> clip position inside the (bounds-expanded) target
vec4 fxClip(vec2 px) {
    vec2 t = (px / hypr_size - hypr_domain.xy) / hypr_domain.zw;
    return vec4(t * 2.0 - 1.0, 0.0, 1.0);
}
// how far a window px sits inside the target (0 at its edge) — fades pieces/glow before the clip
float fxInTarget(vec2 px) {
    vec2 t = (px / hypr_size - hypr_domain.xy) / hypr_domain.zw;
    vec2 m = min(t, 1.0 - t) * hypr_target_size;
    return smoothstep(0.0, 24.0, min(m.x, m.y));
}
// a grid of ~tile-px cells over the window, at most cap of them (cells grow on big windows).
// false for instances past the grid — park those with fxPark().
bool fxCell(int id, vec2 tile, int cap, out vec2 cell, out vec2 dims) {
    float k = max(1.0, sqrt(hypr_size.x * hypr_size.y / (float(cap) * tile.x * tile.y)) * 1.03);
    dims = max(ceil(hypr_size / (tile * k)), vec2(1.0));
    int cols = int(dims.x);
    cell = vec2(float(id % cols), float(id / cols));
    return id < cols * int(dims.y);
}
vec4 fxPark() { return vec4(2.0, 2.0, 2.0, 1.0); }

// the window at a window pixel, with its round corners; nothing outside of it
vec4 fxWin(vec2 px) { return hypr_sample_source(px / hypr_size) * fxShape(px); }
float fxSat(float x) { return clamp(x, 0.0, 1.0); }
// chance: number n of this one event, the same everywhere in it. No two windows go the same way.
float fxDice(float n) { return fxH1(dot(hypr_seed, vec4(171.0, 317.0, 473.0, 599.0)) + n * 7.31); }
float fxSign(float n) { return fxDice(n) < 0.5 ? -1.0 : 1.0; }
// Light ends before the picture does, and nobody may see where that is: no straight line, but rounded corners and a border that
// wavers like the edge of a cloud. Full in the middle, nothing at the very end; 0.26 of the way out from the middle is soft.
float fxFade(vec2 px) {
    vec2 q = abs((px / hypr_size - hypr_domain.xy) / hypr_domain.zw * 2.0 - 1.0);
    q *= q; q *= q; q *= q;                                                      // to the power of 8: a rectangle with round corners
    float r = pow(q.x + q.y, 0.125), n = fxFbm(px / min(hypr_size.x, hypr_size.y) * 5.0 + hypr_seed.xy * 31.0);
    return (1.0 - smoothstep(0.74, 0.99, r + (n - 0.5) * 0.24)) * (1.0 - smoothstep(0.90, 1.0, r));
}
// slow eddies: what drifts in them neither gathers nor thins out
vec2 fxFlow(vec2 p) {
    const float e = 0.35;
    return vec2(fxNoise(p + vec2(0.0, e)) - fxNoise(p - vec2(0.0, e)), fxNoise(p - vec2(e, 0.0)) - fxNoise(p + vec2(e, 0.0))) / (2.0 * e);
}
// grey of a painting -> the palette: shadow, middle, light
vec3 fxPaint(float k) { return k < 0.5 ? mix(uShade, uMid, k * 2.0) : mix(uMid, uLight, k * 2.0 - 1.0); }
// light lies on top of what is there, it covers nothing (premultiplied output)
vec4 fxLight(vec3 c) { return vec4(c, 0.0); }
vec4 fxOver(vec4 top, vec4 under) { return top + under * (1.0 - top.a); }
// a small star: a point with four fine rays. p in pixels, r its size
float fxStar(vec2 p, float r) {
    vec2 a = abs(p) / r;
    return exp(-dot(a, a) * 2.2) + 0.55 * (exp(-a.x * 7.0 - a.y * 0.9) + exp(-a.y * 7.0 - a.x * 0.9));
}
