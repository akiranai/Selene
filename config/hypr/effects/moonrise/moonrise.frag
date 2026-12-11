// Moonrise — the window's face as moonlight: terminator lighting, astral earthshine on the
// dark side and a gold limb. Premultiplied output.
// SPDX-License-Identifier: GPL-3.0-or-later
in vec2 vSrc;
in vec3 vN;
in float vEdge;
layout(location = 0) out vec4 color;

void main() {
    Moon k = moonState();
    vec3 n = normalize(vN);
    vec4 c = hypr_sample_source(vSrc) * fxShape(vSrc * hypr_size);
    // blur matte replay: the frosted backdrop follows the pieces while they still read as glass
    if (hypr_blur_mask) { color = vec4(c.r * mix(1.0, smoothstep(-0.05, 0.12, n.z), k.m) * k.fade * vEdge); return; }
    float luma = dot(hypr_unpremultiply(c).rgb, vec3(0.299, 0.587, 0.114));

    float lit = smoothstep(-0.12, 0.22, dot(n, moonLight(k)));
    // lunar maria: a soft cloud so the face reads as a moon even over a dark window
    float mare = fxFbm(vSrc * vec2(hypr_size.x / hypr_size.y, 1.0) * 3.0 + hypr_seed.xy * 9.0);
    vec3 moon = uStarlight * (0.62 + 0.38 * luma) * (0.75 + 0.35 * mare);
    c.rgb = mix(c.rgb, moon * c.a, k.m * 0.78);
    c.rgb = c.rgb * mix(1.0, lit, k.m) + uAstral * c.a * 0.35 * (1.0 - lit) * k.m;
    float limb = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0) * k.m;
    c.rgb += uGold * limb * c.a * (0.25 + 0.75 * lit);
    c *= mix(1.0, smoothstep(-0.05, 0.12, n.z), k.m);    // turned-away face
    color = c * k.fade * vEdge;
}
