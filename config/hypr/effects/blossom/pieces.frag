// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;
uniform sampler2D petalTex;
vec4 view(vec2 u, float n) { return texture(petalTex, vec2((mod(floor(n), 8.0) + clamp(u.x, 0.02, 0.98)) / 8.0, clamp(u.y, 0.02, 0.98))); }
void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float n = (vH.x + vHow.x * (1.0 + 2.4 * vH.w)) * 8.0, far = 0.10 * smoothstep(0.35, 1.0, vHow.y); vec2 u = vAt * 0.5 + 0.5; vec4 s = mix(view(u, n), view(u, n + 1.0), fract(n));
    if (far > 0.0) { s = s * 0.3; for (int i = 0; i < 6; i++) { vec2 o = fxRot(float(i) * 1.047) * vec2(far, 0.0); s += view(u + o, n) * 0.117; } }          // the near ones are out of focus
    if (s.a < 0.01) discard; float k = s.r / s.a, day = 0.46 + 0.34 * vH.w + 0.75 * vHow.w; vec3 c = fxPaint(0.60 + 0.40 * k); c = mix(c, uMagenta * 0.75 + 0.35, 0.42 * (1.0 - k) + 0.16 * vH.y); c = mix(mix(uMid, c, 0.55) * 0.62, c, fxSat(day));   // lit from the middle, the far ones stay in the night
    color = min(vec4(mix(vOwn.rgb * (0.7 + 0.5 * k), c * (0.70 + 0.45 * k) * (0.85 + 0.30 * day), smoothstep(0.02, 0.26, vHow.x)), 1.0), vec4(1.0)) * s.a * vOwn.a * (1.0 - 4.5 * far);
}