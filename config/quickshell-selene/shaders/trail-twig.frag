#version 440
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
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
vec3 wood(float t) { return mix(mix(shade.rgb * 0.85, mix(middle.rgb, shade.rgb, 0.52), smoothstep(0.10, 0.50, t)), mix(light.rgb, middle.rgb, 0.22), smoothstep(0.46, 0.95, t)); }
void main() {
    float e = clamp(at_.x / at_.w, -1.0, 1.0), al = clamp(at_.w + 0.5 - abs(at_.x), 0.0, 1.0); vec2 o = normalize(out_); float up = dot(o * e, normalize(vec2(-0.62, -0.78))), z = sqrt(max(1.0 - e * e, 0.0));
    float bark = wave(vec2(at_.z * 0.16, e * 1.7 + at_.z * 0.03)) - 0.5, t = 0.30 + 0.52 * up + 0.12 * z + 0.55 * bark * smoothstep(0.8, 2.0, at_.w); t = mix(t + 0.16, t, smoothstep(0.7, 1.8, at_.w));
    float k = clamp(at_.y / life, 0.0, 1.0), g = smoothstep(0.70, 1.0, k) * 1.32, n = 0.6 * wave(vec2(at_.z * 0.11, e + 7.0)) + 0.4 * wave(vec2(at_.z * 0.42, e * 2.0)), keep = smoothstep(g - 0.30, g - 0.10, n), edge = (1.0 - smoothstep(g - 0.10, g + 0.08, n)) * step(0.001, g);
    vec3 c = mix(wood(t), light.rgb, edge * 0.75); al *= keep * smoothstep(0.10, 0.42, at_.y); float glow = (exp(-at_.x * at_.x * 1.1) * 0.85 + exp(-at_.x * at_.x * 0.16) * 0.28) * (1.0 - smoothstep(0.12, 0.72, at_.y));      // it grows out of a thread of light
    vec3 gold = mix(warm.rgb * vec3(1.0, 0.86, 0.60), vec3(1.0), 0.45 * exp(-at_.x * at_.x * 1.6)); fragColor = vec4(c * al * (1.0 - glow) + gold * glow, al * (1.0 - glow) + glow * 0.90) * qt_Opacity;
}
