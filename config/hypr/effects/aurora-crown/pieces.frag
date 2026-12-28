// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;
void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    color = fxLight(mix(vH.y < 0.6 ? mix(uGlowLow, uAurora, 0.5) * 1.2 : uGlowHigh * 1.4, uLight, 0.55) * fxStar(vAt * 1.5, 0.60) * smoothstep(1.0, 0.7, length(vAt)) * (0.5 + 0.5 * sin(hypr_elapsed * (9.0 + 12.0 * vH.y) + vH.x * 60.0)) * vOwn.a); }