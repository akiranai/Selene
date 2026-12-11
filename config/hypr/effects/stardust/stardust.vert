// Stardust — pieces. The window is cut into ~9 px tiles; from the edges inward each tile
// heats, rounds into a mote and drifts upward on a lazy curl (open: motes condense back).
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;      // window uv this fragment samples
out vec2 vQ;        // tile-local coords; |q| < 0.5 is the tile itself, beyond is its halo
out float vT;       // this tile's own progress 0..1
out float vSeed;
out float vEdge;

void main() {
    vec2 corner = FX_QUAD[gl_VertexID];
    hypr_uv = corner;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID, vec2(9.0), 14000, cell, dims)) {
        gl_Position = fxPark(); vSrc = vec2(0.0); vQ = vec2(0.0); vT = 0.0; vSeed = 0.0; vEdge = 0.0;
        return;
    }
    vec2 cs  = hypr_size / dims;
    vec2 ctr = (cell + 0.5) * cs;
    float sd = fxH2(cell + hypr_seed.xy * 97.0);

    // edges first, the centre last, broken up by a soft cloud and per-tile grain
    float inset = clamp(-fxBox(ctr - hypr_size * 0.5, hypr_size * 0.5, radius)
                        / (0.5 * min(hypr_size.x, hypr_size.y)), 0.0, 1.0);
    float delay = inset * 0.62 + fxFbm(ctr / 170.0 + hypr_seed.zw * 7.0) * 0.28 + sd * 0.10;
    float t = clamp((fxGone() - delay * 0.6) / 0.4, 0.0, 1.0);

    float rise  = 50.0 + 140.0 * fxH2(cell + 5.1);
    vec2  drift = vec2((sd - 0.5) * 80.0 * t + sin(sd * 40.0 + t * 4.0) * 14.0 * t,
                       -rise * t * t - 16.0 * t);
    float scale = mix(1.0, 0.35 + 0.25 * fxH2(cell + 2.2), smoothstep(0.0, 0.5, t));
    float halo  = 1.0 + 1.6 * smoothstep(0.05, 0.5, t);

    vec2 q = (corner - 0.5) * halo;
    vec2 p = ctr + drift + fxRot((sd - 0.5) * 5.0 * t) * (q * cs * scale);
    vSrc = (ctr + q * cs) / hypr_size;
    vQ = q; vT = t; vSeed = sd;
    vEdge = fxInTarget(ctr + drift);
    gl_Position = fxClip(p);
}
