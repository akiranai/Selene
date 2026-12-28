#define PULL 0.16
#define MID ringHeart(g)
#define HOLD 1.0
// what is left of the window, and the smoke or light along its edge
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec3 violet(float k, float n) { return mix(mix(uAstral * 0.50, uAstral * 1.32 + uMid * 0.18, k), uMagenta * 1.15, smoothstep(0.50, 0.80, n) * 0.45); }
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, w.rgb * 0.62 + uAstral * 0.40 * w.a, near * 0.85); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), x = d / u, end = (1.0 - smoothstep(SHUT, 1.0, g)) * HOLD; vec2 mid = MID, c = (px - mid) / u, r = fxRot(-spin() * (t * 1.1 + 0.8 * g)) * c; float an = atan(c.y, c.x);
    vec2 fold = vec2(fxFbm(r * 2.6 + 3.1 + t * 0.5), fxFbm(r * 2.6 + 8.3 - t * 0.4)) - 0.5; float n1 = fxFbm(r * 3.2 + fold * 1.9 + hypr_seed.xy * 5.0), n2 = fxFbm(r * 7.5 + fold * 2.6 - t * 0.7), width = 0.055 + 0.105 * smoothstep(0.0, 0.35, g);
    float env = exp(-fxSq(x / (x > 0.0 ? width * 1.25 : width * 0.55))), dens = smoothstep(0.30, 0.74, n1 * 0.72 + n2 * 0.38), smoke = fxSat(env * (0.16 + 1.25 * dens)) * on * end;
    vec4 o = vec4(violet(dens, n2), 1.0) * smoke * 0.95;
    float bend = x + 0.022 + 0.10 * (n1 - 0.5) + 0.05 * (n2 - 0.5), arc = smoothstep(0.44, 0.66, fxFbm(vec2(cos(an), sin(an)) * 1.5 + vec2(t * 1.6, 9.0) + hypr_seed.zw * 9.0)); // bright arcs run along the inside
    o += fxLight(mix(uCyan, uLight, 0.75) * (exp(-abs(bend) * 105.0) * 1.05 + exp(-abs(bend) * 24.0) * 0.34) * arc * on * end + mix(uMagenta, uLight, 0.35) * exp(-abs(x) * 13.0) * 0.13 * on * end);
    float last = smoothstep(SHUT - 0.13, SHUT, g) * (1.0 - smoothstep(SHUT + 0.02, 1.0, g)); return o + fxLight(mix(uLight, vec3(1.0), 0.5) * (fxStar(px - mid, u * (0.03 + 0.06 * last)) + 0.5 * exp(-length(c) * 16.0)) * last);
}

#ifndef PULL
#define PULL 0.10
#endif
#ifndef SOFT
#define SOFT 0.004
#endif
void main() {
    vec2 px = hypr_window_uv() * hypr_size; float g = fxGone(), t = hypr_elapsed, u = U(), on = smoothstep(0.0, 0.07, g), d = edge(px, g) + rag(px) * ROUGH * u * on, near = exp(-max(-d, 0.0) / (0.13 * u)) * on; vec2 from = px;
#if MOVE == 0
    from += (px - ringHeart(g)) * PULL * near * near;                                                                     // drawn in a little at the edge
#elif MOVE == 1
    { vec2 c = px - heart(); float r = length(c) / reach(); from = heart() + fxRot(spin() * PULL * 22.0 * g * g / (r + 0.30)) * c * (1.0 + 0.25 * near * on); }   // the picture turns with it
#else
    { vec2 w = wind(), n = vec2(-w.y, w.x); float s = dot(px, w) / u, v = dot(px, n) / u, a = PULL * u * smoothstep(0.0, 0.35, g) * (0.25 + near); from += n * a * 0.45 * sin(s * 7.0 - t * 9.0 + v * 2.0) - w * a * 0.8 * near * (0.6 + 0.4 * sin(v * 11.0 + t * 6.0)); }   // it waves like cloth
#endif
    vec4 win = fxWin(from) * (1.0 - smoothstep(-SOFT * u, SOFT * u, d) * on);
    if (hypr_blur_mask) { color = vec4(win.r); return; }
    win = lit(win, px, from, d, near, g, t); color = min(fxOver(air(px, from, d, g, t, on) * fxFade(px), win), vec4(1.0));
}
