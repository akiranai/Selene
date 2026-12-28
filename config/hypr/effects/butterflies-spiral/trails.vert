#define TCOUNT 300
#define SEGS 12
#define TTILE 58.0
#define TLIFE 0.62
#define TLEN 0.30
#define TWIDE 0.0060
// light drawn along the way of a piece
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;     // the plugin wants it
out vec2 vAt;          // along 0 (head) .. 1, across -1..1
out vec4 vOwn;
out vec4 vH;
out float vAge;
void main() {
    hypr_uv = vec2(0.0); vec2 k = FX_QUAD[gl_VertexID % 6], cell, dims; float t = (float(gl_VertexID / 6) + k.x) / float(SEGS), v = k.y * 2.0 - 1.0; vAt = vec2(t, v); vOwn = vH = vec4(0.0); vAge = 0.0; gl_Position = fxPark();
    if (!fxCell(gl_InstanceID, vec2(TTILE), TCOUNT, cell, dims)) return;
    vec2 size = hypr_size / dims; vec4 h = vec4(fxH22(cell + hypr_seed.xy * 47.0), fxH22(cell * 1.7 + 5.0 + hypr_seed.zw * 11.0)); vec2 home = (cell + 0.5 + (h.xy - 0.5) * 0.9) * size;
    float g = fxGone(), w = whenGone(home), life = min(TLIFE * (0.65 + 0.7 * h.w), max(1.0 - w, 0.12)), a = (g - w + 0.012) / life, z, z2; if (a <= 0.0 || a >= 1.0) return;
    float back = t * TLEN * (0.5 + h.y), a1 = max(a - back, 0.0), a2 = max(a - back - 0.03, 0.0) - 1e-3; vec2 p = path(home, h, w, w + a1 * life, a1, z), to = p - path(home, h, w, w + a2 * life, max(a2, 0.0), z2); float l = length(to); vec2 n = l > 1e-3 ? vec2(-to.y, to.x) / l : vec2(0.0);
    vec4 own = fxWin(home); vOwn = vec4(own.a > 0.0 ? own.rgb / own.a : uMid, own.a * smoothstep(0.0, 0.10, a) * (1.0 - smoothstep(0.70, 1.0, a)) * fxInTarget(p) * smoothstep(0.0, 0.02, a - back)); vH = h; vAge = a; gl_Position = fxClip(p + n * v * TWIDE * U() * (0.4 + h.z) * exp(z) * (1.0 - 0.75 * t));
}
