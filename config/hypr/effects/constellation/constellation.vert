// Constellation — pieces. The window shatters into triangular shards (two per cell of a
// jittered grid that keeps the window whole at rest); each shard spins along a gentle arc
// into its nearest star, shrinking and brightening to starlight
// (open: the stars burst back into shards that lock together into the window).
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;
out float vT;
out float vSeed;
out float vEdge;

vec2 gridPt(vec2 ij, vec2 dims, vec2 cs) {
    vec2 j = (fxH22(ij + hypr_seed.zw * 29.0) - 0.5) * 0.7;
    // border vertices stay on the window edge
    j *= vec2(step(0.5, ij.x) * step(ij.x, dims.x - 0.5), step(0.5, ij.y) * step(ij.y, dims.y - 0.5));
    return (ij + j) * cs;
}

void main() {
    int tri = gl_InstanceID % 2;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID / 2, vec2(30.0), 6000, cell, dims)) {
        gl_Position = fxPark(); hypr_uv = vec2(0.0); vSrc = vec2(0.0); vT = 0.0; vSeed = 0.0; vEdge = 0.0;
        return;
    }
    vec2 cs = hypr_size / dims;
    vec2 a = gridPt(cell, dims, cs), b = gridPt(cell + vec2(1.0, 0.0), dims, cs);
    vec2 c = gridPt(cell + vec2(0.0, 1.0), dims, cs), d = gridPt(cell + vec2(1.0), dims, cs);
    bool flip = fxH2(cell + 3.7) < 0.5;
    vec2 v0, v1, v2;
    if (!flip) { if (tri == 0) { v0 = a; v1 = b; v2 = c; } else { v0 = b; v1 = d; v2 = c; } }
    else       { if (tri == 0) { v0 = a; v1 = b; v2 = d; } else { v0 = a; v1 = d; v2 = c; } }
    vec2 v = gl_VertexID == 0 ? v0 : (gl_VertexID == 1 ? v1 : v2);
    hypr_uv = gl_VertexID == 0 ? vec2(0.0) : (gl_VertexID == 1 ? vec2(1.0, 0.0) : vec2(0.0, 1.0));

    vec2 ctr = (v0 + v1 + v2) / 3.0;
    float sd = fxH2(cell * 2.0 + float(tri) + hypr_seed.xy * 17.0);
    vec2 k;
    vec2 star = starNear(ctr, k);
    float dist = length(ctr - star) / starGrid();
    float delay = dist * 0.35 + fxFbm(ctr / 220.0 + hypr_seed.zw * 3.0) * 0.3 + sd * 0.15;
    float t = clamp((fxGone() * 1.25 - delay * 0.75) / 0.5, 0.0, 1.0);
    float e = fxEase(t);

    vec2 to = star - ctr;
    vec2 side = vec2(-to.y, to.x) * (sd < 0.5 ? 1.0 : -1.0);
    vec2 path = ctr + to * e + side * sin(FX_PI * e) * 0.25;
    vec2 p = path + fxRot((sd - 0.5) * 8.0 * e) * (v - ctr) * mix(1.0, 0.08, e);

    vSrc = v / hypr_size;
    vT = t; vSeed = sd;
    vEdge = fxInTarget(path);
    gl_Position = fxClip(p);
}
