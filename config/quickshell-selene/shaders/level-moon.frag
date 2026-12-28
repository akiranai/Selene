#version 440
// level-moon.frag - a level as a small moon on its way: new at nothing, full at all of it, its light on the way behind it.
// The way is straight, or a piece of a circle. Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o level-moon.frag.qsb level-moon.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;     // assets/painted/moon-relief.png: b its tone
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float v;          // the level, 0..1
    float lit;        // 0: muted, the way is without light and the moon dark
    float r;          // the moon's radius
    float px;         // one screen pixel
    float way;        // straight: half its length. bent: its radius
    float from;       // bent: where it starts, 0 at the top, and how far it goes, radians. 0: straight
    float sweep;
    float warm;       // the hand is on it
    vec2  size;
    vec4  ink;
    vec4  enamel;
    vec4  glass;
    vec4  tint;
    vec4  high;       // the moon's lands, its seas, its dark side (as in lake-moon.frag)
    vec4  sea;
    vec4  earth;
};
const float TAU = 6.2831853;
float fillS(float d) { return clamp(0.5 - d / px, 0.0, 1.0); }
float lineS(float d, float w) { return clamp(0.5 + (w * 0.5 - abs(d)) / px, 0.0, 1.0) * min(1.0, w / px + 0.25); }
vec4 over(vec4 a, vec3 c, float k) { return vec4(mix(a.rgb, c, k / max(a.a + (1.0 - a.a) * k, 1e-4)), a.a + (1.0 - a.a) * k); }
vec2 onWay(float s) { float a = from + sweep * s; return sweep > 0.0 ? way * vec2(sin(a), -cos(a)) : vec2(way * (2.0 * s - 1.0), 0.0); }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size, m = onWay(v); float s, d;
    if (sweep > 0.0) {
        float a = mod(atan(p.x, -p.y) - from, TAU), off = (TAU - sweep) * 0.5; s = a > sweep + off ? 0.0 : min(1.0, a / sweep);
        d = a <= sweep ? abs(length(p) - way) : distance(p, onWay(s));
    } else { s = clamp(p.x / way * 0.5 + 0.5, 0.0, 1.0); d = distance(p, onWay(s)); }
    vec4 o = vec4(0.0);
    // the way: a thread of enamel between two pale lines
    o = over(o, mix(enamel.rgb, glass.rgb, 0.35), fillS(d - 2.4) * 0.9);
    o = over(o, ink.rgb, lineS(d - 2.4, 0.9) * 0.42);
    // the light on it, stronger towards the moon
    float g = clamp(s / max(v, 0.001), 0.0, 1.0), on = lit * smoothstep(v + 0.004, v - 0.004, s) * smoothstep(0.0, 0.03, v);
    o = over(o, tint.rgb, exp(-max(d - 1.0, 0.0) / 2.6) * on * (0.10 + 0.42 * g * g));
    o = over(o, mix(tint.rgb, high.rgb, 0.45 * g), fillS(d - 1.2) * on * (0.45 + 0.55 * g));
    // the moon, with a little night round it
    float q = distance(p, m), full = v * lit;
    o.a *= 1.0 - fillS(q - r - 2.0);
    o = over(o, tint.rgb, exp(-max(q - r, 0.0) / (0.42 * r)) * (0.10 + 0.42 * full + 0.22 * warm) * lit);
    vec2 n = (p - m) / r; float c = dot(n, n);
    if (c < 1.5) {
        float z = sqrt(max(0.0, 1.0 - min(c, 1.0))), a = 3.14159265 * full, l = smoothstep(-0.07, 0.07, dot(vec3(n, z), vec3(sin(a), 0.0, -cos(a))));
        float e = smoothstep(0.30, 1.0, textureLod(source, vec2(0.955 * n.x - 0.296 * n.y, 0.955 * n.y + 0.296 * n.x) * 0.4925 + 0.5, max(log2(320.0 * px / r) - 0.4, 0.0)).b);
        vec3 day = mix(sea.rgb * 0.70 + high.rgb * 0.20, mix(high.rgb, ink.rgb, 0.70), e), dark = mix(glass.rgb * 0.9, earth.rgb, 0.30 + 0.55 * e) * (0.62 + 0.30 * z), face = mix(dark, day * 0.92 * mix(0.80, 1.0, smoothstep(0.0, 0.55, z)), l);
        o = over(o, face, fillS(q - r));
    }
    o = over(o, ink.rgb, lineS(q - r, 1.0) * (0.62 + 0.30 * full));
    fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity;
}
