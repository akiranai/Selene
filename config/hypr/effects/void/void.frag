// Void — the window as it spirals in: violet near the core, smoke-stained, swallowed through
// a ragged smoky edge. Premultiplied.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in float vR;
in float vE;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    vec4 c = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);
    float pull = vE * smoothstep(0.45, 0.05, vR);
    vec3 tint = mix(uAstral * 1.5, uMagenta, smoothstep(0.25, 0.05, vR));
    c.rgb = mix(c.rgb, tint * c.a, pull * 0.8);
    c.rgb += uMagenta * c.a * pull * 0.25;
    // swallowed through a ragged, smoky edge rather than a clean circle
    float wisp = fxFbm(vSrc * hypr_size / 60.0 + hypr_elapsed * vec2(0.7, -0.4));
    float swallow = mix(1.0, smoothstep(0.0, 0.05 + 0.12 * wisp, vR), step(0.001, vE));
    if (hypr_blur_mask) {
        color = vec4(c.r * swallow * (1.0 - smoothstep(0.6, 0.95, vE)) * vEdge);
        return;
    }
    // smoke stains the window as it is drawn in
    c.rgb = mix(c.rgb, uVoid * c.a, pull * smoothstep(0.35, 0.8, wisp) * 0.6);
    color = c * swallow * (1.0 - smoothstep(0.85, 1.0, vE)) * vEdge;
}
