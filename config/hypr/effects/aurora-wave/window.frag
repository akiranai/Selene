#define PULL 0.050
#define SOFT 0.060
// what is left of the window, and the smoke or light along its edge
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec3 polar(float k) { return mix(mix(uGlowLow, uAurora, 0.45) * 1.25, mix(uGlowHigh, uMagenta, 0.35) * 1.15, fxSat(k)); }
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, polar(fxNoise(from / U() * 4.0)) * w.a, smoothstep(0.30, 1.0, near) * 0.70); return w; }

vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), end = 1.0 - smoothstep(0.80, 1.0, g); vec4 o = vec4(0.0); vec2 w = wind(); float vis = smoothstep(0.0, 0.10, g) * end;
    for (int i = 0; i < 5; i++) {                                                                  // five folds, one behind the other, each a little later
        float n = float(i), lag = n * 0.075 + 0.012, gi = g - lag; if (gi <= 0.0) continue; float x = px.x / u, sway = 0.085 * sin(x * (4.2 + n) + t * (2.6 - 0.3 * n) + n * 2.1 + 6.28 * fxDice(n + 20.0)) + 0.035 * sin(x * 11.0 - t * 3.2 + n);
        float k = fxSat(gi / 0.62), front = mix(1.22, -0.30, k), base = (hypr_size.y / u) * (front + 0.0) + sway + (w.x * (px.x / hypr_size.x - 0.5)) * 0.55, y = base - px.y / u;     // the hem climbs, slanted by the wind
        float ray = fxNoise(vec2(x * 24.0 + sway * 40.0 + n * 9.0, t * 1.4 + n)) * 0.55 + fxNoise(vec2(x * 70.0 + sway * 90.0, t * 2.0)) * 0.45, tall = (0.16 + 0.42 * fxFbm(vec2(x * 1.7 + n * 5.0, t * 0.5))) * (0.65 + 0.7 * ray), up = y / tall;
        float body = smoothstep(-0.004, 0.012, y) * exp(-max(up, 0.0) * 2.2) * (0.25 + 1.15 * ray), hem = exp(-abs(y - 0.006) * 95.0) * (0.45 + 0.8 * ray), side_ = smoothstep(-0.16, 0.05, px.x / hypr_size.x) * smoothstep(1.16, 0.95, px.x / hypr_size.x), fade = (1.0 - 0.14 * n) * side_ * smoothstep(0.0, 0.10, gi) * (1.0 - smoothstep(0.55, 0.80, gi));
        o += fxLight((polar(up * 0.8 + 0.12 * n - 0.1) * body * 0.80 + mix(uAurora, uLight, 0.6) * hem * 0.60) * fade);
    }
    return o * vis;
}

#ifndef PULL
#define PULL 0.10
#endif
#ifndef SOFT
#define SOFT 0.004
#endif
void main() {
    vec2 px = hypr_window_uv() * hypr_size; float g = fxGone(), t = hypr_elapsed, u = U(), on = smoothstep(0.0, 0.07, g), d = -((mix(1.22, -0.30, fxSat((g - 0.012) / 0.62)) + wind().x * (px.x / hypr_size.x - 0.5) * 0.55 * u / hypr_size.y) * hypr_size.y - px.y + (0.085 * sin(px.x / u * 4.2 + t * 2.6 + 6.28 * fxDice(20.0)) + 0.035 * sin(px.x / u * 11.0 - t * 3.2)) * u), near = exp(-max(-d, 0.0) / (0.13 * u)) * on; vec2 from = px;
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
