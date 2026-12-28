#version 440
// vision-star.frag: Vision, one colour of a palette as a star. The colour itself stands flat in the middle, so that it is seen as it is.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o vision-star.frag.qsb vision-star.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float size;         // width of the quad in pixels
    float disc;         // radius of the colour, 0..1 of half the quad
    float on;           // 1 the chosen one: a fine ring and rays; more: it flares
    float time;
    float seed;
    vec4 colour; vec4 light;
};
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0; float r = length(p), px = 2.0 / size, o = min(on, 1.0), more = max(on - 1.0, 0.0);
    float body = smoothstep(disc + px, disc - px, r), rim = smoothstep(2.2 * px, 0.4 * px, abs(r - disc)), lum = dot(colour.rgb, vec3(0.30, 0.55, 0.15));
    float out_ = max(r - disc, 0.0) / (1.0 - disc), breath = 0.85 + 0.15 * sin(time * 1.4 + seed * 2.3);
    vec3 shine = mix(light.rgb, colour.rgb, smoothstep(0.10, 0.35, lum));             // a dark colour shines with the light of the night, else nobody would find it
    float halo = exp(-out_ * mix(6.0, 4.2, o)) * smoothstep(1.0, 0.6, r) * mix(0.30, 0.55, o) * breath * (1.0 + 1.6 * more);
    float ray = (exp(-abs(p.x) * 34.0) * exp(-abs(p.y) * 3.0) + exp(-abs(p.y) * 34.0) * exp(-abs(p.x) * 3.0)) * smoothstep(1.0, 0.55, r) * (0.45 * o + 0.9 * more);
    float ring = smoothstep(2.0 * px, 0.5 * px, abs(r - disc - 0.13)) * o * 0.75;
    vec3 c = shine * halo + light.rgb * (ray * 0.6 + ring); float a = clamp(halo * 0.7 + ray * 0.4 + ring, 0.0, 1.0);
    c = mix(c, colour.rgb, body); a = mix(a, 1.0, body); c = mix(c, light.rgb, rim * 0.55); a = max(a, rim * 0.55);
    fragColor = vec4(c, a) * qt_Opacity;
}
