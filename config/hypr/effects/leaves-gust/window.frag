#define PULL 0.052
#define SOFT 0.004
#define GLOW 0.45
// what is left of the window, and the smoke or light along its edge
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec4 mist(vec2 px, vec2 from, float d, float g, float t, float on, vec3 a, vec3 b, float strong, float wide_) {
    float u = U(), x = d / u, end = 1.0 - smoothstep(SHUT, 1.0, g); vec2 q = px / u * 3.0 + hypr_seed.xy * 7.0 + vec2(t * 0.35, -t * 0.25); float n1 = fxFbm(q + fxFbm(q * 0.8 + t * 0.4) * 1.4), n2 = fxFbm(q * 2.6 - t * 0.8);
    float env = exp(-fxSq(x / (x > 0.0 ? wide_ * 1.3 : wide_ * 0.55))) * smoothstep(0.16, 0.0, fxBox(from - hypr_size * 0.5, hypr_size * 0.5, radius) / u) * on * end, dens = smoothstep(0.34, 0.80, n1 * 0.7 + n2 * 0.4); 
    return vec4(mix(a, b, dens), 1.0) * env * (0.12 + dens) * strong * 0.8 + fxLight(b * (exp(-abs(x + 0.012 + 0.05 * (n1 - 0.5)) * 85.0) * (0.35 + dens) + 0.18 * exp(-abs(x) * 16.0)) * strong * on * end * smoothstep(0.10, 0.0, fxBox(from - hypr_size * 0.5, hypr_size * 0.5, radius) / u));
}

vec3 autumn(float k) { vec3 deep = uWarm * vec3(0.56, 0.15, 0.15), amber = uWarm * vec3(0.98, 0.47, 0.19), gd = uWarm * vec3(1.0, 0.86, 0.52); return k < 0.5 ? mix(deep, amber, k * 2.0) : mix(amber, gd, k * 2.0 - 1.0); }

vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { float n = fxNoise(from / U() * 7.0) * 0.6 + fxNoise(from / U() * 24.0) * 0.4, lum = dot(w.rgb, vec3(0.3, 0.55, 0.15)); w.rgb = mix(w.rgb, autumn(n) * (0.35 + 0.9 * lum) * w.a, smoothstep(0.15, 0.9, near) * 0.85); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) { return mist(px, from, d, g, t, on, autumn(0.42) * 0.8, mix(uWarm, autumn(0.85), 0.5), GLOW, 0.07); }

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
