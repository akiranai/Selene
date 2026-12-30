#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-bloom.frag - colours of what grows on the twig (assets/painted/dial-blossom.png: r tone, g petal, b gold, a how much of it; trail-leaves.png: r light, g how red, b veins). See trail-bloom.vert
layout(location = 0) in vec4 q;
layout(location = 1) in vec4 h;
layout(location = 2) in vec4 more;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D bloom;
layout(binding = 2) uniform sampler2D leaf;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float part;        // 0 side twigs, 1 blossoms, gold dust, crystals, 2 leaves behind the wood, 3 leaves in front of it, 4 frost that falls
    float life;        // seconds
    float size;        // 1 = as it was drawn
    float quick;       // how much faster it grows when it has only a short time to stand
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11; mat4 a12; mat4 a13; mat4 a14; mat4 a15;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11; mat4 b12; mat4 b13; mat4 b14; mat4 b15;
    vec4  shade; vec4 middle; vec4 light; vec4 deep; vec4 pale; vec4 warm; vec4 gold;      // three of the wood, two of a blossom, its small lights
    vec4  leaf0; vec4 leaf1; vec4 leaf2; vec4 leaf3;      // a leaf in the shadow, and the shades one can have
};
#include "trail-twig.glsl"
// a crystal of frost: a fan of needles out of one point, each with finer ones on its sides. p: px from that point, it grows upwards; R: how long; come: how far it has grown
float fern(vec2 p, float R, float seed, float come) {
    float a = 0.0; for (int i = 0; i < 7; i++) {
        float k = float(i) - 3.0, an = k * 0.31 + 0.26 * (hh(vec2(seed, k)) - 0.5), L = R * (1.0 - 0.17 * abs(k)) * (0.55 + 0.45 * hh(vec2(k, seed + 3.0))) * smoothstep(0.10 * abs(k), 0.64 + 0.12 * abs(k), come), u = p.x * sin(an) + p.y * cos(an), v = abs(p.x * cos(an) - p.y * sin(an)); if (L < 0.5 || u < -0.6 || u > L) continue;
        a = max(a, clamp(0.55 * (1.0 - u / L) + 0.42 - v, 0.0, 1.0) * smoothstep(0.0, 2.0, L)); float g = 0.19 * R, n = floor((u - 0.65 * v) / g + 0.5), out_ = (L - n * g) * 0.46; if (n > 0.5 && v < out_) a = max(a, clamp(0.34 * (1.0 - v / out_) + 0.36 - abs(u - 0.65 * v - n * g) * 0.84, 0.0, 1.0));
    }
    return a;
}
vec4 cell(float x, float row) { return texture(bloom, (vec2(x, row) + clamp(q.xy * 0.5 + 0.5, 0.01, 0.99)) / vec2(8.0, 5.0), -0.4); }
void main() {
    if (q.w < 0.004) { fragColor = vec4(0.0); return; }
    if (q.z < -4.5) { vec2 e = abs(q.xy); float d = length(e), k = (exp(-d * d * 60.0) * 1.2 + exp(-e.x * 26.0 - e.y * 3.6) + exp(-e.y * 26.0 - e.x * 3.6) + 0.16 * exp(-d * 4.0)) * smoothstep(1.0, 0.65, d) * q.w; fragColor = vec4(mix(pale.rgb, vec3(1.0), exp(-d * d * 16.0)) * k, min(k, 1.0)) * qt_Opacity; return; }
    if (q.z < -3.5) {                                       // a crystal
        vec2 p = vec2(q.x, 0.65 - q.y) * more.y; float R = more.y / 0.66, far = length(p) / R, z = h.w * 1.32, al = fern(p, R, more.x, h.x) * smoothstep(z - 0.30, z - 0.10, 0.6 * rough(p * 0.35 + more.x) + 0.4 * rough(p * 0.9)), d = length(q.xy), soft = 0.13 * exp(-d * d * 4.0) * smoothstep(1.0, 0.6, d) * h.x * (1.0 - h.w) * (1.0 - al); vec3 c = ice(0.25 + 0.9 * far, al);
        fragColor = vec4(c * al + mix(middle.rgb, pale.rgb, 0.7) * soft, al + soft) * qt_Opacity; return;
    }
    if (q.z < -2.5) {                                       // a leaf. Its stalk would be fine as a hair at this size: a line of one dot helps it
        vec4 c = texture(leaf, q.xy, -0.6); float n_ = floor(q.x * 4.0), stalk = clamp(1.15 - abs(h.z) / max(fwidth(h.z), 0.0001), 0.0, 1.0) * smoothstep(0.0, 0.03, q.y - (n_ > 2.5 ? 0.68 : n_ > 1.5 ? 0.58 : n_ > 0.5 ? 0.65 : 0.69)); if (max(c.a, stalk) < 0.01) { fragColor = vec4(0.0); return; } c.rgb /= max(c.a, 0.01); float lit = mix(h.x, h.y, smoothstep(-0.06, 0.06, h.z)), t = clamp(0.06 + 0.42 * c.r + 0.78 * (lit - 0.30), 0.0, 1.0), k = clamp(more.w > 0.5 ? 1.12 - 0.98 * more.x - 0.30 * more.y - 0.40 * (c.g - 0.42) : more.x * more.x + 0.30 * (c.r - 0.4), 0.0, 1.0);
        vec3 hi = k < 0.5 ? mix(leaf1.rgb, leaf2.rgb, k * 2.0) : mix(leaf2.rgb, leaf3.rgb, k * 2.0 - 1.0), col = mix(leaf0.rgb, hi, smoothstep(0.0, 0.72, t)); col = mix(col, mix(hi, light.rgb, 0.55), smoothstep(0.66, 1.05, t) * 0.75 + 0.30 * c.b); col = mix(col, mix(hi, leaf1.rgb, 0.40) * (0.50 + 0.6 * t), 0.50 * more.z);
        float z = h.w * 1.32, n = 0.6 * rough(q.xy * vec2(40.0, 10.0) + more.x * 31.0) + 0.4 * rough(q.xy * vec2(96.0, 24.0)), al = max(c.a, stalk) * q.w * smoothstep(z - 0.30, z - 0.10, n); col = mix(col, mix(wood(0.5), hi, 0.45) * (0.6 + 0.6 * lit), stalk); col = mix(col, light.rgb, (1.0 - smoothstep(z - 0.10, z + 0.08, n)) * step(0.001, z) * 0.6); fragColor = vec4(col * al, al) * qt_Opacity; return;
    }
    if (q.z < -1.5) { float e = clamp(q.x / h.z, -1.0, 1.0), al = clamp(h.z + 0.5 - abs(q.x), 0.0, 1.0), n = 0.6 * rough(vec2(h.x * 0.13, e + 7.0)) + 0.4 * rough(vec2(h.x * 0.45, e * 2.0)), keep = smoothstep(h.w - 0.30, h.w - 0.10, n); vec3 c = wood(0.42 + 0.50 * q.y * e - 0.16 * min(h.y, 1.0));
        if (h.y > 0.0) { vec4 r = rime(q.x * sign(q.y), h.z, more.y, abs(q.y), more.x, h.y); c = mix(c, r.rgb, r.a); al = max(al, r.a); } al *= keep; fragColor = vec4(c * al, al) * qt_Opacity; return; }
    if (q.z < -0.5) { float d = length(q.xy), k = (exp(-d * d * (h.x > 0.5 ? 9.0 : 22.0)) + 0.35 * exp(-d * 4.5)) * smoothstep(1.0, 0.7, d) * q.w; fragColor = (h.x > 0.5 ? vec4(mix(mix(middle.rgb, pale.rgb, 0.62), vec3(1.0), exp(-d * d * 16.0) * 0.8) * min(k, 1.0), min(k, 1.0)) : vec4(mix(gold.rgb, vec3(1.0), exp(-d * d * 60.0) * 0.6) * k, k * 0.8)) * qt_Opacity; return; }
    float petal = step(3.5, q.z), s = clamp(h.x, 0.0, mix(7.0, 8.0, petal)), i = floor(s), nx = petal > 0.5 ? mod(i + 1.0, 8.0) : min(i + 1.0, 7.0); vec4 c = mix(cell(mod(i, 8.0), q.z), cell(nx, q.z), smoothstep(0.15, 0.85, s - i)); if (c.a < 0.003) { fragColor = vec4(0.0); return; } c.rgb /= c.a;
    vec3 mid_ = mix(deep.rgb, pale.rgb, 0.74), pet = c.r < 0.58 ? mix(deep.rgb, mid_, smoothstep(0.16, 0.58, c.r)) : mix(mid_, mix(pale.rgb, vec3(1.0), 0.6), smoothstep(0.58, 0.98, c.r)); float d = length(q.xy); pet += warm.rgb * 0.22 * h.y * exp(-d * d * 9.0);
    vec3 col = mix(wood(c.r * 1.2), pet, c.g); col = mix(col, gold.rgb * vec3(1.0, 1.023, 1.033) * (0.70 + 0.45 * c.r), c.b); float z = h.w * 1.32, n = 0.6 * rough(q.xy * 2.6 + h.x + 9.0) + 0.4 * rough(q.xy * 6.0), al = c.a * q.w * smoothstep(z - 0.30, z - 0.10, n); fragColor = vec4(col * al, al) * qt_Opacity;
}
