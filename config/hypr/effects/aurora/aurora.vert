// Aurora — pieces. The window is sliced into narrow vertical ribbons; each ribbon is pulled
// upward from its top, swaying like a curtain of light and thinning as it rises
// (open: the curtain drifts down and settles into the window).
// Vertices move as a function of (ribbon, y), so a ribbon stays one unbroken strip.
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;
out vec2 vQ;
out float vT;
out float vSeed;
out float vH;       // 0 at the ribbon's top .. 1 at its bottom (window space)
out float vEdge;

void main() {
    vec2 corner = FX_QUAD[gl_VertexID];
    hypr_uv = corner;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID, vec2(8.0, 22.0), 9000, cell, dims)) {
        gl_Position = fxPark(); vSrc = vec2(0.0); vQ = vec2(0.0); vT = 0.0; vSeed = 0.0; vH = 0.0; vEdge = 0.0;
        return;
    }
    vec2 cs = hypr_size / dims;
    float col = cell.x;
    float sd  = fxH1(col * 7.13 + hypr_seed.x * 131.0);
    float cx  = (col + 0.5) * cs.x;
    vec2  w   = vec2(cx + (corner.x - 0.5) * cs.x, (cell.y + corner.y) * cs.y);  // this vertex, window px
    float h   = w.y / hypr_size.y;

    // ribbons leave in soft bands across the window; the top of each ribbon goes first
    float band  = fxFbm(vec2(col * 0.045, 3.1) + hypr_seed.zw * 5.0);
    float delay = band * 0.45 + sd * 0.12 + h * 0.35;
    float t = clamp((fxGone() * 1.15 - delay * 0.8) / 0.45, 0.0, 1.0);
    float e = t * t;

    float lift  = e * (0.55 + 0.2 * sd) * hypr_size.y + 30.0 * t;
    float sway  = sin(w.y * 0.011 + col * 0.35 + t * 5.0 + sd * 6.0) * (18.0 + 26.0 * sd) * t;
    float thin  = 1.0 - 0.7 * smoothstep(0.0, 0.7, t);
    vec2 p = vec2(cx + (w.x - cx) * thin + sway, w.y - lift);

    vSrc = w / hypr_size;
    vQ = corner - 0.5; vT = t; vSeed = sd; vH = h;
    vEdge = fxInTarget(p);
    gl_Position = fxClip(p);
}
