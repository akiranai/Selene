#define PULL 0.10
#define SOFT 0.003
// what is left of the window, and the smoke or light along its edge
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec3 gold(float h) { return h < 0.55 ? mix(uGold, uWarm, h * 1.4) : h < 0.84 ? mix(uWarm, vec3(1.0), 0.35) : mix(uCyan, uLight, 0.5); }

vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { float s = fxNoise(px / 1.7); w.rgb = mix(w.rgb, gold(0.4 * s) * (0.55 + 0.75 * s) * w.a, smoothstep(0.35, 1.0, near) * 0.75); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), end = 1.0 - smoothstep(0.84, 0.99, g), there = smoothstep(0.10, 0.42, g) * end; vec2 c = (px - ringHeart(g)) / u, q = fxRot(-TILT) * c; q.y /= FLATNESS; float r = length(q) / mix(1.12, 0.74, smoothstep(0.25, 1.0, g)), an = atan(q.y, q.x), front = max(smoothstep(-0.004, 0.012, d / u), smoothstep(0.02, 0.55, sin(an)));    // behind the planet, and softly out of it to the front
    float bands = 0.35 + 0.65 * fxNoise(vec2(r * 46.0, 3.0)) * (0.6 + 0.6 * fxNoise(vec2(r * 130.0, 7.0))), in_ = smoothstep(0.31, 0.345, r) * smoothstep(0.80, 0.66, r) * (1.0 - 0.85 * exp(-fxSq((r - 0.565) * 60.0))), sheen = 0.55 + 0.45 * cos(an - t * 0.8), last = smoothstep(SHUT - 0.12, SHUT, g) * (1.0 - smoothstep(SHUT + 0.04, 1.0, g));
    vec3 k = mix(uGold, uWarm, bands); return vec4(k * 0.8, 1.0) * in_ * bands * there * front * 0.42 + fxLight(k * in_ * bands * sheen * there * front * 0.42 + uWarm * (exp(-abs(d / u) * 90.0) * 0.75 + exp(-abs(d / u) * 14.0) * 0.16) * on * (1.0 - smoothstep(SHUT, 1.0, g)) + mix(uWarm, vec3(1.0), 0.4) * (fxStar(px - ringHeart(g), u * (0.03 + 0.07 * last)) + 0.6 * exp(-length(c) * 13.0)) * last);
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
