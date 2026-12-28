// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH;
in float vAge;

vec3 lamp(vec4 h) { return mix(uWarm, mix(uWarm, uGlowLow, 0.50), step(0.78, h.x)) * mix(vec3(1.0, 0.70, 0.32), vec3(1.0, 0.92, 0.66), 0.2 + 0.7 * h.y); }
void main() { if (hypr_blur_mask) { color = vec4(0.0); return; } float y = abs(vAt.y), a = pow(1.0 - vAt.x, 1.5); color = fxLight(lamp(vH) * (exp(-y * y * 30.0) * 0.95 + exp(-y * 3.4) * 0.22 * smoothstep(1.0, 0.7, y)) * a * vOwn.a * (0.55 + 0.6 * vH.z)); }