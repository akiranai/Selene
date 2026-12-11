// Comet — a tile, or the streak it becomes. Premultiplied output.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in vec2 vQ;
in float vA;
in float vSeed;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    vec4 src = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);
    float heat = smoothstep(0.0, 0.18, vA);
    vec3 hot  = mix(uStarlight, uCyan, smoothstep(0.2, 0.8, vA));
    hot = mix(hot, uAstral * 1.5, smoothstep(0.65, 1.0, vA) * 0.6);
    // a streak thins across its width as it stretches
    float across = 1.0 - smoothstep(0.5 - 0.35 * heat, 0.5, abs(vQ.y));
    float fade = (1.0 - smoothstep(0.4, 1.0, vA)) * vEdge;
    // blur matte replay: the frosted backdrop follows the pieces while they still read as glass
    if (hypr_blur_mask) { color = vec4(src.r * mix(1.0, across, heat) * fade * (1.0 - smoothstep(0.15, 0.5, vA))); return; }
    vec4 c = src * mix(1.0, across, heat);
    c.rgb = mix(c.rgb, hot * c.a, heat * 0.9);
    c.rgb += hot * c.a * heat * (1.0 - vA) * 0.9;          // freshly torn pieces glow
    color = c * fade;
}
