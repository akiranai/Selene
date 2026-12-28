// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;
in vec2 vAt;
in vec4 vOwn, vH, vHow;
void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float s = fxStar(vAt * 1.5, 0.62) * smoothstep(1.0, 0.7, length(vAt)), blink = 0.55 + 0.45 * sin(hypr_elapsed * (9.0 + 14.0 * vH.y) + vH.x * 60.0);
    color = fxLight(mix(uLight, vH.w < 0.4 ? uCyan : uMagenta + 0.25, 0.45 * vH.z) * s * blink * vOwn.a * 1.15);
}