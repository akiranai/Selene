// Aurora — a ribbon of the window, glowing green-to-cyan with magenta tips as it lifts away.
// Premultiplied output.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in vec2 vQ;
in float vT;
in float vSeed;
in float vH;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    float t = vT;
    vec4 src = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);

    // the ribbon's sides soften into light once it is loose (hard while still part of the window)
    float side = mix(1.0, 1.0 - smoothstep(0.15, 0.5, abs(vQ.x)), smoothstep(0.05, 0.4, t));

    vec3 light = mix(uAurora, uCyan, smoothstep(0.2, 0.9, vSeed));
    light = mix(light, uMagenta, smoothstep(0.55, 0.0, vH) * smoothstep(0.2, 0.8, t) * 0.75);
    float heat = smoothstep(0.0, 0.35, t);
    float fade = (1.0 - smoothstep(0.45, 1.0, t)) * vEdge;
    // blur matte replay: the frosted backdrop follows the pieces while they still read as glass
    if (hypr_blur_mask) { color = vec4(src.r * side * fade * (1.0 - smoothstep(0.2, 0.6, t))); return; }
    float shim = 0.75 + 0.25 * sin(hypr_elapsed * 9.0 + vSeed * 40.0 + vH * 12.0);

    vec4 c = src * side;
    c.rgb = mix(c.rgb, light * c.a, heat * 0.85);
    float glow = heat * shim * side * max(src.a, 0.35 * heat);
    c.rgb += light * glow * 0.5;
    c.a = clamp(c.a + glow * 0.2, 0.0, 1.0);
    color = c * fade;
}
