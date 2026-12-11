// selene-fx.glsl — shared helpers for Selene's hyprimate window effects.
// gen-manifests.py copies this file into every effect package (hyprimate helpers must live
// inside the package); edit THIS copy, then re-run the generator.
// Prepended to both vertex and fragment stages, so nothing here may use stage-only builtins.
// Coordinates: "px" = logical window pixels, origin top-left, y down.
// SPDX-License-Identifier: GPL-3.0-or-later

const float FX_PI = 3.14159265;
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
// fade-in/out at the very ends of the event so glows never pop
float fxEnds() { return smoothstep(0.0, 0.05, hypr_progress) * (1.0 - smoothstep(0.93, 1.0, hypr_progress)); }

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
// perspective projection about the window centre; z > 0 comes toward the viewer
vec2 fxProject(vec3 p) {
    vec2 c = hypr_size * 0.5;
    float f = 2.2 * length(hypr_size);
    return c + (p.xy - c) * f / max(f - p.z, 1.0);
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
