// Void — pieces. The window is a fine grid wound into a whirlpool: the core gives way
// first and the rest is dragged after it, spiralling ever faster into the dark and swallowed
// (open: the void unwinds the window back out).
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;
out float vR;       // remaining radius, 0..1 of the reach
out float vE;
out float vEdge;

void main() {
    vec2 corner = FX_QUAD[gl_VertexID];
    hypr_uv = corner;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID, vec2(16.0), 9000, cell, dims)) {
        gl_Position = fxPark(); vSrc = vec2(0.0); vR = 1.0; vE = 0.0; vEdge = 0.0;
        return;
    }
    vec2 w = (cell + corner) * (hypr_size / dims);
    vec2 c = voidCentre();
    float R = voidReach();
    vec2 rel = w - c;
    float r = length(rel) / R;
    float e = clamp((fxGone() * 1.55 - 0.55 * r) / 0.85, 0.0, 1.0);
    e = fxEase(e);
    float r2 = r * pow(1.0 - e, 0.8 + 0.8 * (1.0 - r));
    float ang = (0.6 * e + 2.4 * e * e) / (r2 + 0.12) * (hypr_seed.z < 0.5 ? 1.0 : -1.0);
    vec2 dir = r > 1e-4 ? rel / (r * R) : vec2(0.0);
    vec2 p = c + fxRot(ang) * dir * r2 * R;
    vSrc = w / hypr_size;
    vR = r2; vE = e;
    vEdge = fxInTarget(p);
    gl_Position = fxClip(p);
}
