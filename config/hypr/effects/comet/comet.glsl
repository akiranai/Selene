// comet.glsl — the comet's path, shared by the piece and glow passes.
// SPDX-License-Identifier: GPL-3.0-or-later
struct Comet { vec2 c, dir, perp; float s0, len, head, lat, r; };

Comet cometPath() {
    Comet k;
    float flip = hypr_seed.x < 0.5 ? 1.0 : -1.0;            // left->right or right->left
    k.dir  = normalize(vec2(flip, 0.38 + 0.25 * hypr_seed.y));
    k.perp = vec2(-k.dir.y, k.dir.x);
    k.c    = hypr_size * 0.5;
    float ext = abs(k.dir.x) * hypr_size.x * 0.5 + abs(k.dir.y) * hypr_size.y * 0.5;
    k.s0   = -ext;
    k.len  = 2.0 * ext;
    // the head enters a little before the window and leaves well past it, so every tile
    // it tears loose has time to stream away into the tail
    k.head = mix(k.s0 - 0.1 * k.len, k.s0 + 1.45 * k.len, fxGone());
    k.lat  = (hypr_seed.z - 0.5) * 0.3 * min(hypr_size.x, hypr_size.y);
    k.r    = clamp(0.07 * min(hypr_size.x, hypr_size.y), 14.0, 56.0);
    return k;
}
vec2 cometHead(Comet k) { return k.c + k.dir * k.head + k.perp * k.lat; }
