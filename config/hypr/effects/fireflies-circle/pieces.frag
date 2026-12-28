// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;
#define SHINE 1.0

vec3 lamp(vec4 h) { return mix(uWarm, mix(uWarm, uGlowLow, 0.50), step(0.78, h.x)) * mix(vec3(1.0, 0.70, 0.32), vec3(1.0, 0.92, 0.66), 0.2 + 0.7 * h.y); }
void main() { if (hypr_blur_mask) { color = vec4(0.0); return; } float r = length(vAt), end_ = 1.0 - smoothstep(0.72, 1.0, r), blink = 0.40 + 0.60 * pow(0.5 + 0.5 * sin(hypr_elapsed * (4.0 + 5.0 * vH.w) + vH.x * 60.0), 1.5); vec3 k = lamp(vH);
    vec3 c = k * (0.95 * exp(-r * r * 110.0) + 0.42 * exp(-r * r * 20.0) + 0.17 * exp(-r * 4.0)) + mix(k, vec3(1.0), 0.75) * exp(-r * r * 700.0) * 1.4; color = fxLight(min(c * vOwn.a * end_ * blink * SHINE, vec3(1.0))); }