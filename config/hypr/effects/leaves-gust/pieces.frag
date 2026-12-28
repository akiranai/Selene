// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;
uniform sampler2D leafTex;

vec3 autumn(float k) { vec3 deep = uWarm * vec3(0.56, 0.15, 0.15), amber = uWarm * vec3(0.98, 0.47, 0.19), gd = uWarm * vec3(1.0, 0.86, 0.52); return k < 0.5 ? mix(deep, amber, k * 2.0) : mix(amber, gd, k * 2.0 - 1.0); }
vec4 view(vec2 u, float n) { return texture(leafTex, vec2((n + clamp(u.x, 0.012, 0.988)) * 0.25, clamp(u.y, 0.012, 0.988))); }
void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float n = floor(vH.x * 3.999), far = 0.07 * smoothstep(0.35, 1.0, vHow.y); vec2 u = vAt * 0.5 + 0.5; vec4 h = view(u, n); if (far > 0.0) { h = h * 0.3; for (int i = 0; i < 6; i++) h += view(u + fxRot(float(i) * 1.047) * vec2(far, 0.0), n) * 0.117; } if (h.a < 0.01) discard;
    float t = h.r / h.a, red = h.g / h.a, vein = h.b / h.a, day = 0.42 + 0.34 * vH.w + 0.80 * vHow.w; vec3 c = autumn(fxSat(1.02 - 0.55 * red - 0.62 * vH.y + 0.30 * t)) * (0.44 + 0.74 * t) + uWarm * vein * 0.30; c *= (0.62 + 0.52 * vHow.z) * mix(0.60, 1.10, fxSat(day));
    color = min(vec4(mix(vOwn.rgb * (0.70 + 0.45 * t), c, smoothstep(0.02, 0.24, vHow.x)), 1.0), vec4(1.0)) * h.a * vOwn.a * (1.0 - 5.0 * far);
}