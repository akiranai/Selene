#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-aurora.frag - rays in the curtain, a bright hem, green-blue below and violet above. See trail-aurora.vert
layout(location = 0) in vec4 at_;
layout(location = 1) in vec2 lie;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float count;       // points of the path
    float unit;        // its size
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
void main() {
    float s = at_.x, v = at_.y; if (at_.w < 0.003) { fragColor = vec4(0.0); return; }
    float broad = wave(vec2(s / 26.0, time * 0.55)), fine = wave(vec2(s / 7.0, time * 0.9 + 7.0)), hair = wave(vec2(s / 2.6, time * 0.5 + 3.0));
    float ray = 0.22 + 0.95 * broad * broad + 0.55 * fine * broad + 0.16 * (hair - 0.5), high_ = 0.42 + 0.75 * wave(vec2(s / 34.0, time * 0.4 + 21.0)) + 0.18 * fine, w = v / high_;
    float body = smoothstep(0.0, 0.10, v) * (0.62 * exp(-w * 2.6) + 0.30 * exp(-w * 1.1)) * smoothstep(1.0, 0.55, v) * smoothstep(1.35, 0.75, w), hem = exp(-pow((v - 0.055) / 0.035, 2.0)) * (0.35 + 0.65 * broad);
    vec3 green = mix(low.rgb, vec3(0.62, 1.0, 0.92), 0.34), c = mix(green, high.rgb * 1.25, smoothstep(0.10, 0.62, w)); c = mix(c, vec3(0.80, 0.52, 0.98), 0.34 * smoothstep(0.55, 1.1, w));
    float k = (body * ray * 1.15 + hem * 0.55) * at_.w * mix(0.42, 1.0, smoothstep(0.05, 0.75, lie.x)); c = mix(c, vec3(0.90, 1.0, 1.0), clamp(hem * 0.55 + body * ray * 0.18, 0.0, 0.7));
    fragColor = vec4(c * k, k * 0.62) * qt_Opacity;
}
