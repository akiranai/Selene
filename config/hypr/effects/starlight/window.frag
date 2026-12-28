#define PULL 0.10
#define SOFT 0.008
// what is left of the window, and the smoke or light along its edge
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec3 temp(float h) { return h < 0.22 ? mix(uGold, uWarm, 0.6) : h < 0.60 ? mix(uLight, vec3(1.0), 0.45) : mix(uCyan, uLight, 0.50); }

vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, w.rgb * 0.50 + mix(uLow, uMid, 0.35) * 0.45 * w.a, near * 0.85); return w; }
// one set of rings round the pole; in each some stars, and behind each its trail
vec3 arcs(vec2 c, float N, float n0, float turned, float long_) {
    float u = U(), r = length(c) * N, i = floor(r), f = r - i - 0.5; vec2 h = fxH22(vec2(i + n0, n0 * 1.7) + hypr_seed.xy * 43.0); if (h.x < 0.30) return vec3(0.0);
    float M = 1.0 + floor(h.y * 3.0), a = (atan(c.y, c.x) * -spin() / 6.28318 + 0.5 + fxH1(i * 3.1 + n0) + turned) * M, s = fract(a), j = mod(floor(a), M), b = fxH1(i * 7.0 + j * 3.0 + n0 + 0.5), len = min(long_ * M * (0.55 + 0.6 * b), 0.92), thick = max(1.0, 0.0019 * u) * (0.8 + 1.0 * b * b);
    float light = smoothstep(0.0, 0.006 * M, s) * exp(-s / len * 1.5) * (1.0 - smoothstep(len * 0.75, len, s)), line = exp(-fxSq(f * u / N / thick)); float hx = s * 6.28318 * length(c) / M * u, head = exp(-hx * hx / (thick * thick * 7.0)) * exp(-fxSq(f * u / N / (thick * 1.9)));
    return temp(fxH1(j * 1.7 + i * 1.9)) * (light * line * (0.40 + 1.15 * b) + head * 1.4 * b);
}
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), x = d / u, end = 1.0 - smoothstep(SHUT, 1.0, g), go = 0.30 * g + 0.45 * g * g + t * 0.045, long_ = 0.03 + 0.30 * smoothstep(0.02, 0.60, g) * (1.0 - 0.7 * smoothstep(0.7, 1.0, g)); vec2 c = (px - ringHeart(g)) / u;
    float where_ = smoothstep(-0.03, 0.03, x) * exp(-max(x, 0.0) * 2.6) + 0.35 * exp(-fxSq(min(x, 0.0) / 0.07)) * step(x, 0.0); vec3 k = (arcs(c, 41.0, 1.0, go, long_) + arcs(c, 27.0, 50.0, go, long_) + 0.7 * arcs(c, 67.0, 90.0, go, long_)) * where_;
    float haze = fxFbm(fxRot(-spin() * go * 6.28) * c * 2.4 + 4.0), last = smoothstep(SHUT - 0.14, SHUT, g) * (1.0 - smoothstep(SHUT + 0.02, 1.0, g));
    vec4 o = vec4(mix(uLow, uMid, haze) * 0.8, 1.0) * exp(-fxSq(x / (x > 0.0 ? 0.16 : 0.05))) * 0.55 * smoothstep(0.25, 0.70, haze) * on * end; return o + fxLight(k * on * end + mix(uCyan, uLight, 0.7) * exp(-abs(x) * 70.0) * 0.40 * on * end + mix(uLight, vec3(1.0), 0.5) * (fxStar(px - ringHeart(g), u * (0.03 + 0.07 * last)) + 0.5 * exp(-length(c) * 16.0)) * last);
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
