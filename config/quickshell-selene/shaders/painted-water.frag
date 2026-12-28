#version 440
// painted-water.frag — painted GREY water behind a card's glass, coloured live by three tones.
// Two copies drift and sway at different speeds; the card's own mask cuts the shape.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o painted-water.frag.qsb painted-water.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D maskTex;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;         // phase seconds
    float seed;         // per card
    float strength;
    vec4  shade;
    vec4  mid;
    vec4  light;
};
vec2 mirror(vec2 p) { return 1.0 - abs(1.0 - mod(p, 2.0)); }     // no seam when it drifts out
void main() {
    vec2 uv = qt_TexCoord0;
    float m = texture(maskTex, uv).a;
    float t = time * 0.1 + seed * 3.7;                           // whole turns of the 200*pi clock
    vec2 sway = vec2(sin(uv.y * 7.0 + t * 6.0), cos(uv.x * 6.0 + t * 5.0)) * 0.014;
    float a = texture(source, mirror(uv * 0.8 + sway + vec2(sin(t) * 0.12 + seed * 0.31, seed * 0.17 + cos(t * 0.7) * 0.10))).r;
    float b = texture(source, mirror(vec2(1.0 - uv.x, uv.y) * 0.62 - sway * 1.6 + vec2(cos(t * 0.8) * 0.16, sin(t * 0.6) * 0.18 + seed * 0.23))).r;
    float v = clamp(a * 0.75 + b * 0.5, 0.0, 1.0);
    vec3 c = v < 0.45 ? mix(shade.rgb, mid.rgb, v / 0.45) : mix(mid.rgb, light.rgb, (v - 0.45) / 0.55);
    float k = m * strength;
    fragColor = vec4(c * k, k) * qt_Opacity;
}
