// Moonrise — pieces. The window is a fine grid that bends into a sphere: the flat window
// wraps onto a moon's face, which slowly turns, shrinks and sets below the window
// (open: the moon rises, swells and unrolls into the window).
// SPDX-License-Identifier: GPL-3.0-or-later
out vec2 hypr_uv;
out vec2 vSrc;
out vec3 vN;
out float vEdge;

void main() {
    vec2 corner = FX_QUAD[gl_VertexID];
    hypr_uv = corner;
    vec2 cell, dims;
    if (!fxCell(gl_InstanceID, vec2(20.0), 6000, cell, dims)) {
        gl_Position = fxPark(); vSrc = vec2(0.0); vN = vec3(0.0, 0.0, 1.0); vEdge = 0.0;
        return;
    }
    Moon k = moonState();
    vec2 w = (cell + corner) * (hypr_size / dims);       // shared grid vertex, window px
    vec2 u = w / hypr_size - 0.5;
    float lon = u.x * 0.95 * FX_PI + k.spin, lat = u.y * 0.95 * FX_PI;
    vec3 n = vec3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat));
    vec3 plane  = vec3(w - hypr_size * 0.5, 0.0);
    vec3 sphere = vec3(n.xy * k.R, (n.z - 1.0) * k.R);
    vec3 p3 = mix(plane, sphere, k.m) * k.s;
    p3.xy += k.c;
    vec2 p = fxProject(p3);
    vSrc = w / hypr_size;
    vN = normalize(mix(vec3(0.0, 0.0, 1.0), n, k.m));
    vEdge = fxInTarget(p);
    gl_Position = fxClip(p);
}
