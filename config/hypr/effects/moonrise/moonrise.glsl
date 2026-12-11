// moonrise.glsl — the moon the window becomes, shared by the piece and glow passes.
// SPDX-License-Identifier: GPL-3.0-or-later
struct Moon { vec2 c; float R, m, s, spin, la, fade; };

Moon moonState() {
    Moon k;
    float g = fxGone();
    k.m    = smoothstep(0.0, 0.45, g);                 // plane -> sphere
    float e = smoothstep(0.3, 1.0, g);                 // shrink + set
    k.s    = mix(1.0, 0.22, e);
    k.c    = hypr_size * 0.5 + vec2(0.0, 0.40 * hypr_size.y * e * e);
    k.R    = 0.5 * min(hypr_size.x, hypr_size.y);
    k.spin = 0.7 * g;
    k.la   = 2.3 * e;                                  // light swings round: full -> crescent
    k.fade = 1.0 - smoothstep(0.82, 1.0, g);
    return k;
}
vec3 moonLight(Moon k) { return normalize(vec3(sin(k.la), -0.25 * sin(k.la), cos(k.la))); }
