// Constellation — a shard, brightening into starlight as it nears its star. Premultiplied.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in float vT;
in float vSeed;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    vec4 c = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);
    // blur matte replay: the frosted backdrop follows the pieces while they still read as glass
    if (hypr_blur_mask) { color = vec4(c.r * (1.0 - smoothstep(0.3, 0.7, vT)) * vEdge); return; }
    float heat = smoothstep(0.0, 0.6, vT);
    vec3 light = mix(uStarlight, uCyan, step(0.75, vSeed) * 0.6);
    c.rgb = mix(c.rgb, light * c.a, heat * 0.85);
    c.rgb += light * c.a * heat * 0.4;
    c.a = max(c.a, heat * 0.6 * step(0.001, c.a));
    color = c * (1.0 - smoothstep(0.75, 1.0, vT)) * vEdge;
}
