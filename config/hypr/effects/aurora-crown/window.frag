#define PULL 0.10
#define SOFT 0.008
// what is left of the window, and the smoke or light along its edge
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec3 polar(float k) { return mix(mix(uGlowLow, uAurora, 0.45) * 1.25, mix(uGlowHigh, uMagenta, 0.35) * 1.15, fxSat(k)); }
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, polar(fxNoise(from / U() * 4.0)) * w.a, smoothstep(0.30, 1.0, near) * 0.70); return w; }

vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), x = d / u, end = 1.0 - smoothstep(SHUT + 0.02, 1.0, g); vec2 c = (px - ringHeart(g)) / u, e = c / max(length(c), 1e-3), q = fxRot(spin() * (t * 0.45 + x * 0.35)) * e;
    float fold = fxSat((fxFbm(q * 1.5 + hypr_seed.xy * 9.0 + t * 0.35) - 0.25) * 1.9), ray = 0.75 * pow(fxNoise(q * 12.0 + fold * 3.0 + 7.0), 1.7) + 0.45 * fxNoise(q * 41.0 + fold * 6.0 + t * 0.7), tall = (0.05 + 0.50 * fold * (0.25 + 1.0 * ray)) * smoothstep(0.02, 0.30, g), up = x / tall;
    float curtain = smoothstep(-0.012, 0.02, x) * exp(-max(up, 0.0) * 1.9) * (0.10 + 1.15 * ray) * (0.35 + 0.75 * fold), hem = exp(-abs(x - 0.004 - 0.02 * (fold - 0.5)) * 120.0) * (0.15 + 1.0 * ray) * (0.25 + 0.8 * fold), in_ = exp(-fxSq(min(x, 0.0) / 0.05)) * step(x, 0.0);
    vec3 k = polar(up * 0.85 + 0.35 * (fold - 0.5) - 0.05); vec4 o = vec4(k * 0.55, 1.0) * curtain * 0.30 + fxLight(k * (curtain * 0.72 + in_ * 0.16) + mix(uAurora, uLight, 0.45) * hem * 0.60);
    return o * on * end + fxLight(mix(uAurora, uLight, 0.6) * exp(-length(c) * 17.0) * smoothstep(SHUT - 0.15, SHUT, g) * end * 0.7);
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
