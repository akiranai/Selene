// Moonrise — the halo around the moon. Premultiplied output over the pieces.
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }   // light, not glass
    Moon k = moonState();
    vec2 px = hypr_window_uv() * hypr_size;
    vec2 cc = fxProject(vec3(k.c, -k.R * k.m * k.s));
    float r = k.R * k.s;
    float d = length(px - cc) / max(r, 1.0);
    float outside = smoothstep(0.92, 1.02, d);
    float halo = exp(-max(d - 1.0, 0.0) * 2.8) * outside;
    float ring = exp(-pow((d - 1.0) * 14.0, 2.0)) * 0.6;
    vec3 col = mix(uStarlight, uGold, 0.25) * halo * 0.55 + uStarlight * ring;
    float a = clamp(halo * 0.3 + ring * 0.4, 0.0, 1.0);
    color = vec4(col, a) * k.m * k.fade * fxEnds() * fxInTarget(px);
}
