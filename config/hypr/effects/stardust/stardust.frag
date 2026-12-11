// Stardust — a tile, or the mote it becomes. Premultiplied output.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in vec2 vQ;
in float vT;
in float vSeed;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    float t = vT;
    // square tile -> round mote (no antialiasing while still part of the whole window: no seams)
    float m  = smoothstep(0.08, 0.5, t);
    float d  = mix(max(abs(vQ.x), abs(vQ.y)), length(vQ) * 1.15, m);
    float aa = max(fwidth(d), 1e-3);
    float body = mix(step(d, 0.5), 1.0 - smoothstep(0.5 - aa, 0.5 + aa, d), smoothstep(0.0, 0.04, t));

    vec4 src = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);
    vec3 ember = mix(uGold, uStarlight, smoothstep(0.3, 0.8, vSeed));
    ember = mix(ember, uCyan, step(0.86, vSeed) * 0.7);

    float heat = smoothstep(0.0, 0.3, t);
    float fade = (1.0 - smoothstep(0.5, 1.0, t)) * vEdge;
    // blur matte replay: the frosted backdrop follows the pieces while they still read as glass
    if (hypr_blur_mask) { color = vec4(src.r * body * fade * (1.0 - smoothstep(0.1, 0.45, t))); return; }
    float twk  = 0.6 + 0.4 * sin(hypr_elapsed * 22.0 + vSeed * 60.0);
    float glow = exp(-dot(vQ, vQ) * 9.0) * heat * twk * (0.35 + 0.65 * m) * src.a;

    vec4 c = src * body;
    c.rgb = mix(c.rgb, ember * c.a, heat * 0.8);
    c *= fade;
    c.rgb += ember * glow * fade * 0.9;
    c.a = clamp(c.a + glow * fade * 0.45, 0.0, 1.0);
    color = c;
}
