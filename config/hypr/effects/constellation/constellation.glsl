// constellation.glsl — the star field the shards fly to, shared by both passes.
// SPDX-License-Identifier: GPL-3.0-or-later
float starGrid() { return clamp(0.2 * min(hypr_size.x, hypr_size.y), 90.0, 170.0); }
vec2 starAt(vec2 k) {
    return (k + 0.5 + (fxH22(k + hypr_seed.xy * 41.0) - 0.5) * 0.7) * starGrid();
}
// nearest star to a window px
vec2 starNear(vec2 px, out vec2 kOut) {
    vec2 k0 = floor(px / starGrid());
    float best = 1e9; vec2 s = vec2(0.0); kOut = k0;
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            vec2 k = k0 + vec2(float(i), float(j));
            vec2 c = starAt(k);
            float d = dot(c - px, c - px);
            if (d < best) { best = d; s = c; kOut = k; }
        }
    return s;
}
// a star only shines if it sits inside the window
float starLive(vec2 k) {
    vec2 c = starAt(k);
    return step(0.0, c.x) * step(c.x, hypr_size.x) * step(0.0, c.y) * step(c.y, hypr_size.y);
}
