// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;
uniform sampler2D wingTex;
vec3 wing(vec4 h, float hue, float face) { float tone = h.r / h.a, k = h.g / h.a, line = h.b / h.a; vec3 c = mix(uGlowLow * 1.25, mix(uGlowHigh * 1.25, vec3(1.0, 0.72, 0.95), 0.30), fxSat(k * 1.1 - 0.05 + hue)) * (0.45 + 0.85 * tone) * face; return c + mix(uCyan, uLight, 0.65) * line * 0.85; }
void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float beat = 0.5 + 0.5 * sin(hypr_elapsed * (26.0 + 16.0 * vH.w) + vH.x * 40.0), open_ = mix(0.14, 1.0, beat), glow = exp(-length(vAt) * 3.0); vec2 q = vec2(abs(vAt.x) / open_, vAt.y) * 1.25; vec4 c = vec4(0.0);
    if (q.x < 1.0 && abs(q.y) < 1.0) { vec4 h = texture(wingTex, vec2((step(0.5, vH.y) + clamp(q.x, 0.01, 0.99)) * 0.5, q.y * 0.5 + 0.5)); if (h.a > 0.01) { vec3 k = mix(vOwn.rgb, wing(h, 0.7 * (vH.z - 0.4), 0.70 + 0.45 * beat), smoothstep(0.0, 0.16, vHow.x)); c = vec4(k * (0.72 + 0.5 * vHow.w), 1.0) * h.a; } }
    color = min(c * 0.96 + fxLight(mix(uGlowLow, uGlowHigh, vH.z) * glow * 0.26 * (1.0 - c.a)), vec4(1.0)) * vOwn.a;
}