#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// mist.frag — soft cloud drifting in front of the lower planets.
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; float ratio; vec4 mid; vec4 light; };
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = p * 2.03 + 17.0; a *= 0.5; } return v; }
void main() { vec2 uv = qt_TexCoord0; vec2 p = vec2(uv.x * ratio, uv.y);
    float w = fbm(p * vec2(1.2, 1.9) + vec2(time * 0.020, 0.0));
    float n = fbm(p * vec2(1.7, 2.7) + vec2(time * 0.045, -time * 0.006) + w * 1.3);
    float lie = smoothstep(0.10, 1.0, uv.y) * mix(1.0, 0.25, smoothstep(0.55, 0.05, abs(uv.x - 0.5)));
    float a = smoothstep(0.58 - lie * 0.38, 0.96 - lie * 0.24, n) * smoothstep(0.0, 0.35, uv.y) * 0.80;
    if (a <= 0.0) { fragColor = vec4(0.0); return; }
    float lit = smoothstep(0.35, 0.8, fbm(p * vec2(2.6, 4.0) + vec2(time * 0.045, 0.3)));
    fragColor = vec4(mix(mid.rgb * 0.75, mix(mid.rgb, light.rgb, 0.55), lit) * a, a) * qt_Opacity; }
