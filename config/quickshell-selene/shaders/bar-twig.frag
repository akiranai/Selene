#version 440
// bar-twig.frag - a piece of the bar's blossoming twig (scripts/build-bar-twig.py: r tone, g petal, b gold), coloured by the palette; it sways a little, more the further from where it grows, and rests where its end lies on the line of the bar
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o bar-twig.frag.qsb bar-twig.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;         // of this piece
    float from;        // where its left edge lies, from the middle of the bar
    float dir;         // 1, or -1: mirrored
    float root;        // where it grows from (0..1 of its own width)
    float time;
    float flash;       // 0..1: news, a light runs out from the moon
    float far;         // how far that light goes
    float grown;       // 0..1 while the bar comes
    float tip;         // from here on it lies on the line of the bar and does not sway
    vec4  shade; vec4 mid; vec4 light; vec4 glass; vec4 haze; vec4 gold; vec4 ink; vec4 news;
};
void main() {
    vec2 u = qt_TexCoord0; float x = from + u.x * res.x; if (dir < 0.0) u.x = 1.0 - u.x; float away = abs(u.x - root) * res.x; if (away > grown * res.x * 1.06) discard;
    float sway = away / 340.0 * sqrt(1.0 - smoothstep(tip - 120.0, tip, away)); u.y += (sin(time * 0.62 + away * 0.011) * 0.7 + sin(time * 0.39 + 2.0) * 0.5) * sway * sway * 2.6 / res.y;
    vec4 s = texture(source, u, -0.4); if (s.a < 0.004) discard; vec3 v = s.rgb / s.a; float ev = sin(3.14159 * clamp(flash, 0.0, 1.0));
    vec3 grey = mix(haze.rgb, ink.rgb, 0.45), bark = mix(glass.rgb, mix(shade.rgb, grey, 0.42), smoothstep(0.05, 0.42, v.r)); bark = mix(bark, grey * 0.96, smoothstep(0.36, 0.84, v.r));
    vec3 petal = mix(mix(mid.rgb, haze.rgb, 0.35), light.rgb, smoothstep(0.10, 0.62, v.r)); petal = mix(petal, mix(light.rgb, vec3(1.0), 0.75), smoothstep(0.58, 0.95, v.r));
    vec3 c = mix(bark, petal, v.g); c = mix(c, mix(gold.rgb, ink.rgb, 0.18), v.b * 0.9);
    float gleam = exp(-pow((abs(x) - flash * far) / 80.0, 2.0)) * ev * smoothstep(1.0, 0.75, flash), slow = exp(-pow((abs(x) - mod(time * 22.0, far + 700.0)) / 55.0, 2.0)) * 0.20;
    c = c * (1.0 + slow + 0.25 * gleam) + news.rgb * gleam * mix(0.22, 0.42, v.g); fragColor = vec4(c, 1.0) * s.a * qt_Opacity;
}
