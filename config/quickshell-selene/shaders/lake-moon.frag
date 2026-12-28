#version 440
// lake-moon.frag - tonight's moon, the one that stands over the painted lake: hanging free (bar), in its brass ring in the middle of a clock,
// or on a small dial of its own. Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lake-moon.frag.qsb lake-moon.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D relief;     // assets/painted/moon-relief.png: rg slope of the ground, b tone
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float phase;        // 0 new .. 0.5 full .. 1
    float side;         // half the width of the item, in the same measure
    float bezel;        // 1: in its ring, in the hole of a clock. 2: a small dial round it too
    float lamp;         // how much brighter it is for now (music)
    float glow;         // the light round it when it hangs free
    float flash;        // 0..1: news, a gleam runs over it once
    vec4  mid; vec4 light; vec4 glass; vec4 haze; vec4 low; vec4 high; vec4 gold; vec4 ink; vec4 aura; vec4 news; vec4 sea; vec4 earth;      // its seas, its dark side
};
float px;                // one screen pixel, the radius of the globe being 1
const float PI = 3.14159265359, TAU = 6.28318530718;
vec2 rot(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x + s * p.y, c * p.y - s * p.x); }
float fillS(float d) { return clamp(0.5 - d / (1.3 * px), 0.0, 1.0); }
float lineS(float d, float w) { return clamp(0.5 + (w * 0.5 - abs(d)) / (1.3 * px), 0.0, 1.0) * min(1.0, w / px + 0.25); }
vec4 over(vec4 a, vec3 c, float k) { return vec4(mix(a.rgb, c, k), a.a + (1.0 - a.a) * k); }
vec3 brass() { return mix(gold.rgb, vec3(0.85, 0.70, 0.46), 0.65); }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0 * side; px = max(length(vec2(dFdx(p.x), dFdy(p.x))), 0.002); float r = length(p); vec4 o = vec4(0.0);
    float a = phase * TAU, tilt = -0.30; float R = bezel > 0.5 ? mix(0.90, 0.955, smoothstep(0.028, 0.042, px)) : 1.0;                     // it leans a little, as the moon does
    if (bezel > 1.5) { float an = atan(p.x, -p.y), s = TAU / 48.0, b = mod(an + s * 0.5, s) - s * 0.5, i = floor(an / s + 0.5), big = step(abs(mod(i + 0.5, 6.0) - 0.5), 0.1);
        o = over(o, mix(glass.rgb * 0.75, mix(glass.rgb, mid.rgb, 0.30), smoothstep(-1.6, 1.6, p.y + p.x * 0.4)), fillS(r - 1.66)); o = over(o, ink.rgb, lineS(r * sin(b), 0.030) * step(1.40 - 0.10 * big, r) * step(r, 1.56) * (0.24 + 0.40 * big)); }
    if (bezel > 0.5) {      // the hole: dark, and the ring's own shadow falls into it from the lamp's side
        o = over(o, glass.rgb * 0.30, fillS(r - 1.0)); }
    float ev = sin(PI * clamp(flash, 0.0, 1.0));
    if (bezel < 0.5 && glow + ev > 0.001) { float out_ = max(r - 1.0, 0.0), edge = 1.0 - smoothstep(side * 0.80, side, r); o = over(o, mix(aura.rgb, news.rgb, ev), (exp(-out_ / 0.075) * 0.55 + exp(-out_ / 0.22) * 0.45) * edge * min(1.0, glow * (1.0 + lamp) + 0.75 * ev)); }
    vec2 g = p / R; float gr = length(g), z = sqrt(max(1.0 - gr * gr, 0.0)); vec2 gt = rot(g, tilt); vec3 nt = vec3(gt, z);
    float disc = fillS((gr - 1.0) * R);
    if (disc > 0.0) { vec3 c = vec3(0.0); float lod = max(log2(320.0 * px / R) - 0.4, 0.0);
        // painted seas, craters that catch the light along the shadow's edge
        vec4 m = textureLod(relief, 0.5 + gt * 0.4925, lod); vec2 sl = (m.rg - 0.5) / 0.22; vec3 L = vec3(sin(a), 0.0, -cos(a)); vec3 k = normalize(vec3(nt.xy - sl * 0.34, nt.z));
        float flat_ = dot(nt, L), nd = mix(flat_, dot(k, L), 0.75), lit = smoothstep(-0.03, 0.42, nd) * smoothstep(-0.22, 0.02, flat_); lit *= 0.80 + 0.20 * smoothstep(0.0, 1.0, z);
        float t = smoothstep(0.30, 1.0, m.b); vec3 day = mix(sea.rgb * 0.70 + light.rgb * 0.20, mix(light.rgb, ink.rgb, 0.70), t);
        vec3 night = mix(glass.rgb * 0.9, earth.rgb, 0.30 + 0.55 * t) * (0.62 + 0.30 * z);                         // the light the earth gives back
        c = mix(night, day * (0.26 + 0.66 * lit), smoothstep(0.0, 0.55, lit)); c += mix(low.rgb, light.rgb, 0.5) * exp(-pow(flat_ / 0.10, 2.0)) * 0.05;
        c += mix(haze.rgb, light.rgb, 0.7) * pow(1.0 - z, 3.0) * 0.38 * smoothstep(-0.1, 0.5, flat_) + mix(mid.rgb, high.rgb, 0.4) * pow(1.0 - z, 4.0) * 0.26;                           // thin air at its rim
        c *= 1.0 + 0.35 * lamp;
        // glass above it: one long gleam at the upper left, a breath of light below
        float an = atan(g.x, -g.y), gl = smoothstep(0.62, 0.80, gr) * smoothstep(0.965, 0.90, gr); c += ink.rgb * gl * (0.34 * exp(-pow((an + 0.86) / 0.36, 2.0)) + 0.11 * exp(-pow((an - 2.25) / 0.30, 2.0)));
        float dotg = length((g - vec2(-0.42, -0.50)) * vec2(1.0, 1.35)); c += ink.rgb * 0.30 * exp(-dotg * dotg * 60.0) * 0.7;
        if (bezel > 0.5) c *= mix(1.0, 0.46, smoothstep(0.80, 1.06, length(p + vec2(0.075, 0.095)) ) * smoothstep(0.3, -0.6, dot(normalize(p + 1e-4), vec2(0.62, 0.78)) - 0.2) );       // in the shadow of its ring
        c += mix(news.rgb, ink.rgb, 0.4) * ev * 0.75 * exp(-pow((dot(g, vec2(0.80, 0.60)) - mix(-1.5, 1.5, flash)) / 0.26, 2.0));
        o = over(o, c, disc);
    }
    if (bezel > 0.5) {      // the ring it is held by: turned brass, one side towards the lamp
        float d = r - 1.015, up = dot(normalize(p + 1e-4), normalize(vec2(-0.52, -0.66))); float in_ = smoothstep(-0.030, 0.030, d); float lit = mix(-up, up, in_);
        vec3 b = brass() * (0.34 + 0.52 * smoothstep(-1.0, 1.0, lit)) + ink.rgb * 0.42 * pow(max(lit, 0.0), 8.0); o = over(o, b, lineS(d, 0.050)); o = over(o, glass.rgb * 0.4, lineS(d + 0.040, 0.020) * 0.7);
    }
    fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity;
}
