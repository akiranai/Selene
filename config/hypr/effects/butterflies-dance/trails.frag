// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH;
in float vAge;
void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    float soft = fxSq(1.0 - abs(vAt.y)) * pow(1.0 - vAt.x, 1.4); color = fxLight(mix(mix(uGlowLow, uGlowHigh, vH.z), uLight, 0.45 * (1.0 - vAt.x)) * soft * vOwn.a * 0.85); }