#version 440
// disc-veil.frag - a menu opens and the shadow of an eclipse moves off it (overlays/DiscVeil.qml).
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o disc-veil.frag.qsb disc-veil.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float k;          // 0..1
    float radius;     // the clock's
    vec2  area;
    vec4  ink;
    vec4  glass;
    vec4  low;
    vec4  high;
    float away;       // closed while the eclipse was still on it: 0..1 gone
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D moonTex;     // the painted moon, seen in earthlight
const float PI = 3.14159265;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + 1.0), f.x), f.y); }
vec4 pic(vec2 p) { vec2 uv = p * radius / area + 0.5; return textureLod(source, uv, 0.0) * step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0); }
float rays(float a, float k) { return 0.62 + 0.38 * vn(vec2(a * 5.0, 3.0 + k * 2.0)) + 0.22 * vn(vec2(a * 17.0, 9.0)); }      // mixed at the left, where the angle starts over
vec4 add(vec4 a, vec3 c, float m) { return vec4(a.rgb * (1.0 - m) + c * m, a.a * (1.0 - m) + m); }       // premultiplied
vec4 light(vec4 a, vec3 c, float m) { return vec4(a.rgb + c * m, max(a.a, min(1.0, a.a + m * 0.35))); }
// the dark moon and its crown of light. d: distance to its edge, bead: where the light breaks out first
vec4 moon(vec4 c, vec2 e, float d, vec2 bead, float body, float crown) {
    float a = atan(e.y, e.x), ray = mix(rays(a, k), rays(a - 6.2831853, k), smoothstep(2.6, 3.1415926, a)), b = pow(max(dot(normalize(e), bead), 0.0), 10.0);
    vec3 warm = mix(high.rgb, ink.rgb, 0.45); float out_ = max(d, 0.0);
    c = light(c, warm, (exp(-out_ / (0.055 + 0.05 * ray)) * 0.80 + exp(-out_ / 0.22) * 0.30 * ray) * smoothstep(-0.02, 0.004, d) * crown); c = light(c, ink.rgb, exp(-out_ / 0.05) * smoothstep(-0.02, 0.0, d) * b * crown * 1.2);
    float in_ = smoothstep(0.004, -0.006, d); float limb = length(e) / 1.4; vec3 sea = textureLod(moonTex, e / 1.4 * 0.47 + 0.5, 1.0).rgb; vec3 face = glass.rgb * 0.30 + mix(low.rgb, high.rgb, 0.5) * pow(dot(sea, vec3(0.33)), 1.6) * 0.26 * (0.6 + 0.4 * limb); face += warm * exp(min(d, 0.0) / 0.022) * 0.55 * crown;
    return add(c, face, in_ * body);
}
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * area / radius; float r = length(p), e = k * k * (3.0 - 2.0 * k);
    vec2 way = normalize(vec2(0.97, -0.22)), at = way * 3.0 * pow(smoothstep(0.16, 1.0, k), 1.35); float d = length(p - at) - 1.38;      // the shadow moves off the clock
    vec4 c = pic(p) * mix(smoothstep(-0.01, 0.06, d), 1.0, smoothstep(0.70, 0.98, k)) * mix(1.0, smoothstep(0.25, 0.75, k), smoothstep(1.25, 1.45, r)); c.rgb *= 1.0 + 0.9 * exp(-max(d, 0.0) / 0.22) * (1.0 - e);
    c = moon(c, p - at, d, -way, smoothstep(0.08, 0.20, k) * smoothstep(0.98, 0.70, k), smoothstep(0.09, 0.25, k) * smoothstep(1.0, 0.62, k));
    fragColor = c * (1.0 - away) * qt_Opacity;
}
