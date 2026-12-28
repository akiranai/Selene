#version 440
// painted-sea.frag — a painted GREY cloud sea (seen flat, turning round `centre`) coloured live by
// three tones and set in motion. The turn is a flow: two copies of the picture each twist a little
// and fade into one another as they start again, so it moves for ever and never leaves its frame.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o painted-sea.frag.qsb painted-sea.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float phase;        // 0..1, loops
    float twist;        // how far a copy turns before it starts again
    float squash;       // height / width of the swirl on the picture
    float strength;
    vec2  centre;
    vec4  shade;
    vec4  mid;
    vec4  light;
};
float tone(vec2 uv, float p) {
    vec2 d = (uv - centre) / vec2(1.0, squash);
    float r = length(d);
    float a = (p - 0.5) * twist / (0.35 + 2.2 * r);
    float c = cos(a), s = sin(a);
    vec2 q = centre + vec2(d.x * c - d.y * s, d.x * s + d.y * c) * vec2(1.0, squash);
    return texture(source, clamp(q, vec2(0.002), vec2(0.998))).r;
}
void main() {
    vec2 uv = qt_TexCoord0;
    float p0 = fract(phase), p1 = fract(phase + 0.5);
    float t = mix(tone(uv, p0), tone(uv, p1), abs(1.0 - 2.0 * p0));
    vec3 c = t < 0.5 ? mix(shade.rgb, mid.rgb, t * 2.0) : mix(mid.rgb, light.rgb, (t - 0.5) * 2.0);
    float a = smoothstep(0.03, 0.42, t) * smoothstep(0.12, 0.52, uv.y);
    a *= smoothstep(0.0, 0.05, uv.x) * smoothstep(1.0, 0.95, uv.x) * strength;
    fragColor = vec4(c * a, a) * qt_Opacity;
}
