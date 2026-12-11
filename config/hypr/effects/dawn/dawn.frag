// Dawn — a slat: the window on its face, warm gold light on its underside. Premultiplied.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in vec2 vQ;
in float vT;
in float vFace;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    vec4 src = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);
    // blur matte replay: the frosted backdrop follows the pieces while they still read as glass
    if (hypr_blur_mask) { color = vec4(src.r * (1.0 - smoothstep(0.55, 1.0, vT)) * vEdge * step(0.0, vFace)); return; }
    float t = vT;
    vec4 c;
    if (vFace >= 0.0) {
        c = src;
        c.rgb *= 0.55 + 0.45 * vFace;                                  // turning away darkens
        c.rgb += uGold * c.a * smoothstep(0.0, 0.4, t) * 0.35 * (1.0 - vFace);
    } else {
        float sheen = 0.6 + 0.4 * (1.0 - abs(vQ.y) * 2.0);
        vec3 warm = mix(uGold, uStarlight, 0.15 + 0.25 * vQ.x + 0.15);
        c = vec4(warm * sheen, 1.0) * max(src.a, 0.7) * (0.55 + 0.45 * -vFace);
    }
    color = c * (1.0 - smoothstep(0.55, 1.0, t)) * vEdge;
}
