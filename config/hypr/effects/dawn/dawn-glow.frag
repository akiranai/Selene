// Dawn — the gold horizon line, its warm wash and rising embers. Premultiplied.
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }   // light, not glass
    vec2 px = hypr_window_uv() * hypr_size;
    float f = dawnFront(px.x);
    float dy = px.y - f;
    float span = smoothstep(-30.0, 30.0, px.x) * smoothstep(-30.0, 30.0, hypr_size.x - px.x);
    float line = exp(-dy * dy / 40.0);
    float bloom = exp(-dy * dy / 2200.0) * 0.45;
    float wash = dy > 0.0 ? exp(-dy / (0.22 * hypr_size.y)) * 0.22 : 0.0;
    // embers lifting off the line
    vec2 g = floor(vec2(px.x / 5.0, (px.y + hypr_elapsed * 90.0) / 5.0));
    float ember = step(0.996, fxH2(g)) * smoothstep(160.0, 0.0, -dy) * step(dy, 4.0) * 1.6;
    vec3 col = mix(uGold, uStarlight, 0.6) * line * 1.6 + uGold * (bloom + wash + ember);
    float a = clamp(line * 0.9 + bloom * 0.5 + wash * 0.4 + ember * 0.6, 0.0, 1.0);
    color = vec4(col, a) * span * fxEnds() * fxInTarget(px);
}
