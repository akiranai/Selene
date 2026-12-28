// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;

vec3 temp(float h) { return h < 0.22 ? mix(uGold, uWarm, 0.6) : h < 0.60 ? mix(uLight, vec3(1.0), 0.45) : mix(uCyan, uLight, 0.50); }
void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    color = fxLight(temp(vH.z) * fxStar(vAt * 1.5, 0.60) * smoothstep(1.0, 0.7, length(vAt)) * (0.55 + 0.45 * sin(hypr_elapsed * (8.0 + 13.0 * vH.y) + vH.x * 60.0)) * vOwn.a * 1.1); }