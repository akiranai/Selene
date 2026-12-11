// void.glsl — the singularity the window falls into, shared by both passes.
// SPDX-License-Identifier: GPL-3.0-or-later
vec2 voidCentre() { return hypr_size * (0.5 + (hypr_seed.xy - 0.5) * 0.12); }
float voidReach()  { return 0.5 * length(hypr_size) * 1.1; }
// radius of the dark core: opens, holds, closes
float voidCore() {
    float g = fxGone();
    return 0.08 * min(hypr_size.x, hypr_size.y) * smoothstep(0.05, 0.35, g) * (1.0 - smoothstep(0.8, 1.0, g));
}
