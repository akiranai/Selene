#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-twig.frag - its wood in the moonlight; at the end it falls to dust, the oldest first. See trail-twig.vert
layout(location = 0) in vec4 at_;
layout(location = 1) in vec2 out_;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float count;       // points of the path
    float life;        // seconds
    mat4  p0;
    mat4  p1;
    mat4  p2;
    mat4  p3;
    mat4  p4;
    mat4  p5;
    mat4  p6;
    mat4  p7;
    mat4  p8;
    mat4  p9;
    mat4  p10;
    mat4  p11;
    mat4  p12;
    mat4  p13;
    mat4  p14;
    mat4  p15;
    vec4  shade; vec4 middle; vec4 light; vec4 gold; vec4 deep; vec4 pale;      // the wood, the thread of light it grows out of, its frost
    float size;        // 1 = as it was drawn
    float quick;       // how much faster it grows when it has only a short time to stand
    float frost;       // 0..1.6
};
#include "trail-twig.glsl"
void main() {
    float e = clamp(at_.x / at_.w, -1.0, 1.0), al = clamp(at_.w + 0.5 - abs(at_.x), 0.0, 1.0), grown = at_.y * quick; vec2 o = normalize(out_); float side = dot(o, normalize(vec2(-0.62, -0.78))), up = side * e, z = sqrt(max(1.0 - e * e, 0.0));
    float bark = rough(vec2(at_.z * 0.16, e * 1.7 + at_.z * 0.03)) - 0.5, t = 0.30 + 0.52 * up + 0.12 * z + 0.55 * bark * smoothstep(0.8, 2.0, at_.w); t = mix(t + 0.16, t, smoothstep(0.7, 1.8, at_.w));
    float k = clamp(at_.y / life, 0.0, 1.0), g = smoothstep(0.70, 1.0, k) * 1.32, n = 0.6 * rough(vec2(at_.z * 0.11, e + 7.0)) + 0.4 * rough(vec2(at_.z * 0.42, e * 2.0)), keep = smoothstep(g - 0.30, g - 0.10, n), edge = (1.0 - smoothstep(g - 0.10, g + 0.08, n)) * step(0.001, g);
    vec3 c = mix(wood(t - 0.16 * min(frost, 1.0)), light.rgb, edge * 0.75);
    if (frost > 0.0) { vec4 r = rime(at_.x * sign(side), at_.w, at_.z, abs(side), grown, frost); c = mix(c, r.rgb, r.a); al = max(al, r.a); }
    al *= keep * smoothstep(0.10, 0.42, grown); float x = at_.x / size, glow = (exp(-x * x * 1.1) * 0.85 + exp(-x * x * 0.16) * 0.28) * (1.0 - smoothstep(0.12, 0.72, grown));      // it grows out of a thread of light
    vec3 thread = mix(gold.rgb, vec3(1.0), 0.45 * exp(-x * x * 1.6)); fragColor = vec4(c * al * (1.0 - glow) + thread * glow, al * (1.0 - glow) + glow * 0.90) * qt_Opacity;
}
