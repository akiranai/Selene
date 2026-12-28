#define COUNT 2200
#define TILE 27.0
#define LIFE 0.54
#define BIG 3.4
#define ROLL 8.0
#define WAVE 12.0
#define FLIP 0.90
#define GROW 0.80
#define KEEP 0.50
// the things the window turns into
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;     // the plugin wants it
out vec2 vAt;          // -1..1
out vec4 vOwn;         // the colour it had in the window, how much of it there is
out vec4 vH;           // its four chances
out vec4 vHow;         // age, nearness, light on it, how near it is to the heart
#ifndef EARLY
#define EARLY 0.012
#endif
#ifndef GROW
#define GROW 1.0
#endif
#ifndef KEEP
#define KEEP 1.0
#endif
void main() {
    hypr_uv = vec2(0.0); vec2 k = FX_QUAD[gl_VertexID % 6] * 2.0 - 1.0, cell, dims; vAt = k; vOwn = vH = vHow = vec4(0.0); gl_Position = fxPark();
    if (!fxCell(gl_InstanceID, vec2(TILE), COUNT, cell, dims)) return;
    vec2 size = hypr_size / dims; vec4 h = vec4(fxH22(cell + hypr_seed.xy * 61.0), fxH22(cell * 1.7 + 9.0 + hypr_seed.zw * 13.0)); vec2 home = (cell + 0.5 + (h.xy - 0.5) * 0.9) * size;
    float g = fxGone(), w = whenGone(home), rare = fxH1(h.w * 91.0 + h.x * 17.0), life = LIFE * (0.65 + 0.7 * h.w) * (rare < KEEP ? 1.0 : 0.30), a = (g - w + EARLY) / min(life, max(1.0 - w, 0.12)), z; if (a <= 0.0 || a >= 1.0) return;
    vec2 p = path(home, h, w, g, a, z); float big = pow(h.z, 5.0), s = size.y * GROW * mix(1.0, 0.55 + 0.75 * h.y + BIG * big, smoothstep(0.0, 0.35, a)) * exp(z * 0.9) * (1.0 - smoothstep(0.80, 1.0, a) * 0.6);
    #ifdef HEAD
    float z0, a0 = max(a - 0.04, 0.0); vec2 to = p - path(home, h, w, g - 0.04 * min(life, max(1.0 - w, 0.12)), a0, z0) + vec2(0.0, -0.004 * U()); float roll = mix((h.x - 0.5) * 2.0, atan(to.x, -to.y) + 0.35 * sin(a * 14.0 + h.w * 6.28), smoothstep(0.0, 0.18, a)),
#else
    float roll = (h.x - 0.5) * 6.28 + (h.y - 0.5) * ROLL * a,
#endif
         tip = cos(a * WAVE * (0.6 + 0.8 * h.w) + h.x * 6.28); vec2 q = fxRot(roll) * (k * vec2(1.0, mix(1.0, tip, FLIP))) * s;
    vec4 own = fxWin(home); vOwn = vec4(own.a > 0.0 ? own.rgb / own.a : uMid, own.a * smoothstep(0.0, 0.05, a) * (1.0 - smoothstep(0.72, 1.0, a)) * fxInTarget(p)); vH = h; vHow = vec4(a, big * smoothstep(0.0, 0.35, a), 0.62 + 0.38 * abs(tip), exp(-length(p - heart()) / (0.34 * U()))); gl_Position = fxClip(p + q);
}
