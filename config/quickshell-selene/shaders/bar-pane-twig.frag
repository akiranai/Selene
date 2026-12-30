#version 440
// bar-pane-twig.frag - a piece of the twigs on the bar's three panes (scripts/build-bar-pane.py: r tone, g petal, b gold; under it its wood alone), coloured by the
// palette. It lies on the rim of its pane (bar-pane.frag) and is as long as that; what hangs from it swings a little.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o bar-pane-twig.frag.qsb bar-pane-twig.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;         // of this piece
    float from;        // where its left edge lies, from the middle of the bar
    float root;        // where it grows from (0..1 of its own width)
    float time;
    float flash;       // 0..1: news, a light runs out from the moon
    float far;         // how far that light goes
    float grown;       // 0..1 while the bar comes
    float reach;       // so far from where it grows its wood goes, there it is as thin as the rim and gone (0: the blossoms before the moon, on no rim)
    float rich;        // so far there are blossoms, after that only wood
    vec2  rims;        // how high the upper and the lower rim lie
    vec4  shade; vec4 mid; vec4 light; vec4 glass; vec4 haze; vec4 gold; vec4 ink; vec4 news;
};
void main() {
    vec2 u = qt_TexCoord0; float x = from + u.x * res.x, away = abs(u.x - root) * res.x; if (away > grown * res.x * 1.06) discard;
    vec4 s; if (reach > 0.0) {      // a pane is slimmer between its ends: how much so in the picture, and here, where it may be shorter
        float drawn = smoothstep(0.0, 44.0, abs(root - 0.5) < 0.1 ? 102.0 - away : away - 34.0), here = min(drawn, smoothstep(0.0, 44.0, reach + 8.0 - away));
        float end = min(reach, grown * res.x), py = u.y * res.y, up = py < (rims.x + rims.y) * 0.5 ? 1.0 : -1.0, line = (up > 0.0 ? rims.x : rims.y) + up * 1.5 * drawn; py += up * 1.5 * (drawn - here); if (away > end) discard;
        // the wood lies on the rim, what hangs from it swings a little; towards its end there is only wood, and that grows as thin as the rim
        // (both readings are made at every point: inside an "if" the small chip takes the size of the picture from points that did not read it, and single ones flicker)
        float last = min(rich, end - 14.0), hang = clamp((py - rims.y - 1.0) / 14.0, 0.0, 1.0), late = smoothstep(last - 12.0, last, away), to = (py - line) / mix(1.0, 0.35, smoothstep(end - 34.0, end, away));
        s = texture(source, vec2(u.x + (sin(time * 0.83 + away * 0.045) * 0.8 + sin(time * 0.47 + 1.0) * 0.6) * hang * hang / res.x, py / res.y * 0.5), -0.4) * (1.0 - late);
        s += texture(source, vec2(u.x, (line + to) / res.y * 0.5 + 0.5), -0.4) * late * step(abs(to), 9.0); s *= 1.0 - smoothstep(end - 9.0, end, away); }
    else { float sway = away / 340.0; u.y += (sin(time * 0.62 + away * 0.011) * 0.7 + sin(time * 0.39 + 2.0) * 0.5) * sway * sway * 2.6 / res.y; s = texture(source, u, -0.4); }
    if (s.a < 0.004) discard; vec3 v = s.rgb / s.a; float ev = sin(3.14159 * clamp(flash, 0.0, 1.0));
    vec3 grey = mix(haze.rgb, ink.rgb, 0.45), bark = mix(glass.rgb, mix(shade.rgb, grey, 0.42), smoothstep(0.05, 0.42, v.r)); bark = mix(bark, grey * 0.96, smoothstep(0.36, 0.84, v.r));
    vec3 petal = mix(mix(mid.rgb, haze.rgb, 0.35), light.rgb, smoothstep(0.10, 0.62, v.r)); petal = mix(petal, mix(light.rgb, vec3(1.0), 0.75), smoothstep(0.58, 0.95, v.r));
    vec3 c = mix(bark, petal, v.g); c = mix(c, mix(gold.rgb, ink.rgb, 0.18), v.b * 0.9);
    float gleam = exp(-pow((abs(x) - flash * far) / 80.0, 2.0)) * ev * smoothstep(1.0, 0.75, flash), slow = exp(-pow((abs(x) - mod(time * 22.0, far + 700.0)) / 55.0, 2.0)) * 0.20;
    c = c * (1.0 + slow + 0.25 * gleam) + news.rgb * gleam * mix(0.22, 0.42, v.g); fragColor = vec4(c, 1.0) * s.a * qt_Opacity;
}
