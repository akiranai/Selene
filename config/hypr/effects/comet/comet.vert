// Comet — pieces. As the head passes, each tile is torn loose, stretched along the flight
// path and dragged into the tail, cooling from moonstone to cyan as it thins away.
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;
out vec2 vQ;
out float vA;       // 0 attached .. 1 gone
out float vSeed;
out float vEdge;

void main() {
    vec2 corner = FX_QUAD[gl_VertexID];
    hypr_uv = corner;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID, vec2(12.0), 9000, cell, dims)) {
        gl_Position = fxPark(); vSrc = vec2(0.0); vQ = vec2(0.0); vA = 0.0; vSeed = 0.0; vEdge = 0.0;
        return;
    }
    Comet k = cometPath();
    vec2 cs  = hypr_size / dims;
    vec2 ctr = (cell + 0.5) * cs;
    float sd = fxH2(cell + hypr_seed.yz * 53.0);
    vec2  rel = ctr - k.c;
    float s = dot(rel, k.dir), l = dot(rel, k.perp);

    // torn loose once the head (with a ragged, jittered front) has passed this tile
    float a = clamp((k.head - s - (sd - 0.5) * 0.08 * k.len) / (0.45 * k.len), 0.0, 1.0);
    float e = fxEase(a);
    float along = pow(a, 1.4) * (0.55 + 0.35 * sd) * k.len;
    float lat   = mix(l, k.lat + (l - k.lat) * 0.15, smoothstep(0.0, 0.75, a))
                + sin(sd * 30.0 + a * 9.0) * 10.0 * a;
    vec2 o  = (corner - 0.5) * cs;
    float od = dot(o, k.dir) * (1.0 + 5.0 * e), op = dot(o, k.perp) * (1.0 - 0.75 * e);
    vec2 p  = k.c + k.dir * (s + along + od) + k.perp * (lat + op);

    vSrc = (ctr + (corner - 0.5) * cs) / hypr_size;
    vQ = corner - 0.5; vA = a; vSeed = sd;
    vEdge = fxInTarget(k.c + k.dir * (s + along) + k.perp * lat);
    gl_Position = fxClip(p);
}
