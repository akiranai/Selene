#version 440
// house-moon.frag - the seat of one app: a small moon of dark glass, the icon in it lights its own glass.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o house-moon.frag.qsb house-moon.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D icon;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float side;       // the picture's side in disc pixels
    float px;
    float sel;        // 0..1 chosen
    float has;        // is there an icon
    float moonlit;    // 0 own colours .. 1 silver until chosen
    float outA;       // where outwards is, 0 = top, clockwise
    float symbol;     // 1: the picture is a one-colour symbol
    float accentOn;   // how much of the accent the rim takes
    vec4  ink;
    vec4  gold;
    vec4  enamel;
    vec4  glass;
    vec4  glow;
    vec4  accent;
};
float fillS(float d) { return clamp(0.5 - d / px, 0.0, 1.0); }
float lineS(float d, float w) { return clamp(0.5 + (w * 0.5 - abs(d)) / px, 0.0, 1.0) * min(1.0, w / px + 0.25); }
float dia(vec2 p, vec2 r) { p = abs(p); return (p.x / r.x + p.y / r.y - 1.0) * r.x * r.y / length(r); }
float star4(vec2 p, vec2 r) { p = abs(p) / r; return (pow(pow(p.x + 1e-4, 0.72) + pow(p.y + 1e-4, 0.72), 1.3889) - 1.0) * min(r.x, r.y) * 0.85; }
vec4 over(vec4 a, vec3 c, float k) { return vec4(mix(a.rgb, c, k), a.a + (1.0 - a.a) * k); }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * side; float r = length(p), R = 26.0, d = r - R; vec4 o = vec4(0.0);
    vec4 amb = textureLod(icon, vec2(0.5), 6.0); vec3 own = has > 0.5 && amb.a > 0.01 ? amb.rgb / amb.a : glow.rgb; own = mix(own, glow.rgb, 0.25 + 0.35 * moonlit * (1.0 - sel));
    // light round it, shadow under it
    o = over(o, glass.rgb * 0.25, 0.60 * smoothstep(9.0, -3.0, length(p - vec2(0.0, 3.0)) - R)); if (d > 0.0) { o = over(o, mix(own, ink.rgb, 0.45), sel * 0.62 * exp(-d / 4.5)); float a4 = abs(atan(p.y, p.x)); o = over(o, ink.rgb, sel * 0.35 * exp(-d / 5.0) * pow(abs(cos(a4 * 2.0)), 24.0)); }
    // the glass: dark, its foot lit by the icon, a thin moon of light on its upper left edge
    vec3 c = mix(glass.rgb * 0.75, enamel.rgb, smoothstep(-R, R, p.y) * 0.55); c += own * (0.10 + 0.20 * sel) * exp(-pow(length(p - vec2(0.0, 13.0)) / 19.0, 2.0)) * 1.4;
    float cres = smoothstep(0.0, 9.0, length(p - vec2(3.2, 4.2)) - (R - 5.0)); c = mix(c, mix(enamel.rgb, ink.rgb, 0.60), cres * (0.34 + 0.30 * sel) * fillS(d));
    o = over(o, c, fillS(d) * 0.96);
    // the icon with a soft shadow
    float S = 36.5 + 2.0 * sel; vec2 u = p / S + 0.5; if (has > 0.5) {
        float sh = textureLod(icon, clamp(u - vec2(0.0, 0.05), 0.0, 1.0), 3.0).a; o = over(o, glass.rgb * 0.2, sh * 0.55 * fillS(d));
        if (all(greaterThan(u, vec2(0.0))) && all(lessThan(u, vec2(1.0)))) { vec4 t = texture(icon, u); if (t.a > 0.003) { vec3 k = t.rgb / t.a; float l = dot(k, vec3(0.30, 0.59, 0.11)); vec3 silver = mix(enamel.rgb * 1.1, ink.rgb, smoothstep(0.05, 0.90, l)); k = mix(k, silver, moonlit * (1.0 - sel) * 0.90); if (symbol > 0.5) k = t.rgb / t.a; k *= 1.04 - 0.16 * u.y; k = mix(k, ink.rgb, 0.10 * smoothstep(0.55, 0.0, u.x + u.y)); o = over(o, k, t.a * fillS(d + 1.5)); } } }
    // the setting: cream line, fine gold line outside, a small star that points outwards
    o = over(o, mix(mix(gold.rgb, enamel.rgb, 0.25), ink.rgb, 0.30 + 0.70 * sel), lineS(d, 1.3 + 0.6 * sel) * (0.80 + 0.20 * sel)); o = over(o, accent.rgb, accentOn * lineS(d, 1.3 + 0.6 * sel) * (0.75 + 0.25 * sel)); o = over(o, accent.rgb, accentOn * exp(-abs(d) / 5.0) * (0.16 + 0.24 * sel)); o = over(o, gold.rgb, lineS(d - 3.2, 0.7) * (0.34 + 0.5 * sel));
    float ca = cos(outA), sa = sin(outA); vec2 q = vec2(ca * p.x + sa * p.y, -sa * p.x + ca * p.y); float s = star4(q + vec2(0.0, R + 3.2), vec2(3.4 + 1.4 * sel, 5.4 + 3.4 * sel)); o = over(o, glass.rgb * 0.5, fillS(s - 1.2) * 0.9); o = over(o, mix(gold.rgb, ink.rgb, 0.35 + 0.65 * sel), fillS(s));
    fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity;
}
