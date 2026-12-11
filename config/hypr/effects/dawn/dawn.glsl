// dawn.glsl — the rising dawn line, shared by the slat and glow passes.
// SPDX-License-Identifier: GPL-3.0-or-later
float dawnFront(float x) {
    float H = hypr_size.y;
    float wave = sin(x * 0.006 + hypr_seed.x * 6.28) * 0.05 + sin(x * 0.017 + hypr_seed.y * 6.28) * 0.025;
    return mix(H * 1.08, -H * 0.45, fxGone()) + wave * H;
}
