// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;

vec3 gold(float h) { return h < 0.55 ? mix(uGold, uWarm, h * 1.4) : h < 0.84 ? mix(uWarm, vec3(1.0), 0.35) : mix(uCyan, uLight, 0.5); }
void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    float r = length(vAt), dot_ = smoothstep(1.0, 0.40, r), big = vHow.y, blink = 0.60 + 0.40 * sin(hypr_elapsed * (7.0 + 12.0 * vH.y) + vH.x * 60.0); vec3 c = mix(vOwn.rgb, gold(vH.z), smoothstep(0.02, 0.35, vHow.x));
    color = vec4(c * (0.75 + 0.45 * blink), 0.80) * dot_ * vOwn.a * (1.0 - big) + fxLight(gold(vH.z) * fxStar(vAt * 1.5, 0.55) * smoothstep(1.0, 0.7, r) * blink * vOwn.a * big * 1.2); }