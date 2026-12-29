#version 440
// trail-bloom.frag - colours of what grows on the twig (assets/painted/dial-blossom.png: r tone, g petal, b gold, a how much of it). See trail-bloom.vert
layout(location = 0) in vec4 q;
layout(location = 1) in vec4 h;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D bloom;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float part;        // 0 the side twigs, 1 blossoms, petals and gold dust
    float life;        // seconds
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
vec3 wood(float t) { return mix(mix(shade.rgb * 0.85, mix(middle.rgb, shade.rgb, 0.52), smoothstep(0.10, 0.50, t)), mix(light.rgb, middle.rgb, 0.22), smoothstep(0.46, 0.95, t)); }
vec4 cell(float x, float row) { return texture(bloom, (vec2(x, row) + clamp(q.xy * 0.5 + 0.5, 0.01, 0.99)) / vec2(8.0, 5.0), -0.4); }
void main() {
    if (q.w < 0.004) { fragColor = vec4(0.0); return; }
    if (q.z < -1.5) { float e = clamp(q.x / h.z, -1.0, 1.0), al = clamp(h.z + 0.5 - abs(q.x), 0.0, 1.0), n = 0.6 * wave(vec2(h.x * 0.13, e + 7.0)) + 0.4 * wave(vec2(h.x * 0.45, e * 2.0)); al *= smoothstep(h.w - 0.30, h.w - 0.10, n); fragColor = vec4(wood(0.42 + 0.50 * q.y * e) * al, al) * qt_Opacity; return; }
    if (q.z < -0.5) { float d = length(q.xy), k = (exp(-d * d * 22.0) + 0.35 * exp(-d * 4.5)) * smoothstep(1.0, 0.7, d) * q.w; fragColor = vec4(mix(warm.rgb * vec3(1.0, 0.86, 0.60), vec3(1.0), exp(-d * d * 60.0) * 0.6) * k, k * 0.8) * qt_Opacity; return; }
    float petal = step(3.5, q.z), s = clamp(h.x, 0.0, mix(7.0, 8.0, petal)), i = floor(s), nx = petal > 0.5 ? mod(i + 1.0, 8.0) : min(i + 1.0, 7.0); vec4 c = mix(cell(mod(i, 8.0), q.z), cell(nx, q.z), smoothstep(0.15, 0.85, s - i)); if (c.a < 0.003) { fragColor = vec4(0.0); return; } c.rgb /= c.a;
    vec3 deep = mix(middle.rgb, high.rgb, 0.30) * 0.86, mid_ = mix(deep, light.rgb, 0.74), pet = c.r < 0.58 ? mix(deep, mid_, smoothstep(0.16, 0.58, c.r)) : mix(mid_, mix(light.rgb, vec3(1.0), 0.6), smoothstep(0.58, 0.98, c.r)); float d = length(q.xy); pet += warm.rgb * 0.22 * h.y * exp(-d * d * 9.0);
    vec3 col = mix(wood(c.r * 1.2), pet, c.g); col = mix(col, warm.rgb * vec3(1.0, 0.88, 0.62) * (0.70 + 0.45 * c.r), c.b); float z = h.w * 1.32, n = 0.6 * wave(q.xy * 2.6 + h.x + 9.0) + 0.4 * wave(q.xy * 6.0), al = c.a * q.w * smoothstep(z - 0.30, z - 0.10, n); fragColor = vec4(col * al, al) * qt_Opacity;
}
