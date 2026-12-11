// Comet — the head and its luminous tail. Premultiplied output over the pieces.
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }   // light, not glass
    Comet k = cometPath();
    vec2 px = hypr_window_uv() * hypr_size;
    vec2 r  = px - cometHead(k);
    float rd = dot(r, k.dir), rp = dot(r, k.perp);
    float rr = dot(r, r) / (k.r * k.r);

    float core = exp(-rr * 6.0);
    float halo = exp(-rr * 0.55);
    float behind = clamp(-rd / (0.9 * k.len), 0.0, 1.0);
    float width  = k.r * (0.35 + 2.4 * behind);
    float tail = (1.0 - behind) * (1.0 - behind) * step(rd, k.r * 0.3) * exp(-rp * rp / (width * width));
    // sparks shed along the tail
    vec2 g = floor(px / 3.0);
    float spark = step(0.992, fxH2(g + floor(hypr_elapsed * 30.0))) * tail * 2.5;

    vec3 col = uStarlight * core * 2.4 + mix(uCyan, uStarlight, 0.3) * halo * 0.7
             + mix(uCyan, uAstral * 1.4, behind) * tail * 1.1 + uStarlight * spark;
    float a = clamp(core * 1.4 + halo * 0.35 + tail * 0.55 + spark * 0.5, 0.0, 1.0);
    float k2 = fxEnds() * fxInTarget(px);
    color = vec4(col, a) * k2;
}
