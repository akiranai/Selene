#version 440
// trail-petal.frag - a petal of the cherry: notched, veined, lit from the upper left; it goes in crumbs of light. See trail-petal.vert
layout(location = 0) in vec4 on_;
layout(location = 1) in vec4 n;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
void main() {
    if (n.w < 0.004) { fragColor = vec4(0.0); return; }
    float a = on_.x, b = on_.y / (1.0 - 0.13 * exp(-a * a * 34.0)), w = 1.90 * pow(max(on_.y, 0.0001), 0.62) * pow(max(1.0 - b, 0.0), 0.36), d = w - abs(a), al = clamp(d / max(fwidth(d), 0.001) + 0.5, 0.0, 1.0); if (al < 0.004) { fragColor = vec4(0.0); return; }
    vec3 N = normalize(n.xyz); float back = step(N.z, 0.0); N = mix(N, -N, back); vec3 L = normalize(vec3(-0.50, -0.62, 0.60)); float lit = 0.5 + 0.5 * dot(N, L), row = a / (0.32 + b) * 3.5, vein = abs(fract(row + 0.5) - 0.5) * 2.0, near = 1.0 - smoothstep(0.16, 0.42, fwidth(row));      // no veins where they would only be dots
    vec3 deep = mix(middle.rgb, high.rgb, 0.40) * 1.12, half_ = mix(middle.rgb, light.rgb, 0.60), c = mix(mix(deep, half_, smoothstep(0.02, 0.30, b)), mix(light.rgb, vec3(1.0), 0.35), smoothstep(0.18, 0.78, b)); c = mix(c, half_, 0.34 * back);
    c *= 0.58 + 0.56 * lit; c = mix(c, half_ * (0.62 + 0.40 * lit), smoothstep(0.20, 0.0, vein) * smoothstep(0.08, 0.45, b) * 0.34 * near + 0.46 * (1.0 - smoothstep(0.0, 0.20, d))); c += light.rgb * pow(max(dot(N, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 26.0) * 0.22;
    float z = on_.z * 1.32, grain = 0.62 * wave(vec2(a * 2.6 + on_.w * 71.0, b * 4.2)) + 0.38 * wave(vec2(a * 6.0, b * 9.0 + on_.w * 37.0)), keep = smoothstep(z - 0.30, z - 0.12, grain), edge = (1.0 - smoothstep(z - 0.12, z + 0.10, grain)) * step(0.001, on_.z);
    al *= keep * n.w * smoothstep(0.02, 0.22, abs(n.z)); c = mix(c, mix(light.rgb, vec3(1.0), 0.6) * 1.15, edge * 0.8); fragColor = vec4(c * al, al) * qt_Opacity;
}
