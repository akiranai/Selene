// Dawn — pieces. The window is cut into horizontal slats; as the dawn line climbs from the
// bottom, each slat flips over on its long axis, shows its sunlit gold underside, lifts
// and fades (open: the slats flip back into place behind the falling line).
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;
out vec2 vQ;
out float vT;
out float vFace;    // cos of the flip: >0 front (window), <0 underside
out float vEdge;

void main() {
    vec2 corner = FX_QUAD[gl_VertexID];
    hypr_uv = corner;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID, vec2(90.0, 14.0), 4000, cell, dims)) {
        gl_Position = fxPark(); vSrc = vec2(0.0); vQ = vec2(0.0); vT = 0.0; vFace = 1.0; vEdge = 0.0;
        return;
    }
    vec2 cs  = hypr_size / dims;
    vec2 ctr = (cell + 0.5) * cs;
    float sd = fxH2(cell + hypr_seed.zw * 71.0);
    float t  = clamp((ctr.y - dawnFront(ctr.x)) / (0.28 * hypr_size.y) - sd * 0.25, 0.0, 1.0);
    float e  = fxEase(t);

    float ang = e * FX_PI * (0.85 + 0.3 * sd);
    vec2 o = (corner - 0.5) * cs;
    vec3 p3 = vec3(ctr.x + o.x * (1.0 - 0.25 * e), ctr.y + o.y * cos(ang), o.y * sin(ang));
    p3.y -= e * e * (60.0 + 90.0 * sd);
    p3.x += (sd - 0.5) * 40.0 * e;
    p3.z += 120.0 * e;
    vec2 p = fxProject(p3);

    vSrc = (ctr + o) / hypr_size;
    vQ = corner - 0.5; vT = t; vFace = cos(ang);
    vEdge = fxInTarget(p);
    gl_Position = fxClip(p);
}
