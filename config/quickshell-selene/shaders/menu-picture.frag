#version 440
// menu-picture.frag: a picture of the user's own behind the menus, in the place of the lake. It fills the screen, is held down as far as the
// words on it need (a day turns into night), darker still under and round the clock, and spreads from the clock and goes back into it as the
// water of the lake does.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o menu-picture.frag.qsb menu-picture.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D greys;      // 257 x 257 random greys, last row and column = first
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float there;        // 0 while it is being read: only the dark ground
    float flood;        // opening and closing: 0 nothing .. 1 it is everywhere
    float gain;
    vec2  res;
    vec2  lean;         // pointer, -1..1
    vec2  crop;         // share of the picture that is shown
    vec4  coarse;       // a small copy of the picture: columns, rows, its level
    vec4  calm;         // the clock: centre x in widths, y in heights, radius in heights, how dark
    vec4  skyTop;
    vec4  skyLow;
    vec4  light;
    vec4  auroraLow;
};
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return textureLod(greys, (mod(i, 256.0) + f + 0.5) / 257.0, 0.0).r; }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
// how bright the picture is round this place, a sixth of the screen wide. Read softly (cubic B-spline): straight from so small a copy its
// squares would show, as a grey stain in a bright moon.
float around(vec2 uv) {
    vec2 s = uv * coarse.xy - 0.5, i = floor(s), f = s - i, a = 1.0 - f, w0 = a * a * a / 6.0, w3 = f * f * f / 6.0, w1 = 2.0 / 3.0 - 0.5 * f * f * (2.0 - f), w2 = 1.0 - w0 - w1 - w3;
    vec2 g = w2 + w3, lo = (i - 0.5 + w1 / (w0 + w1)) / coarse.xy, hi = (i + 1.5 + w3 / g) / coarse.xy; vec3 k = vec3(0.2126, 0.7152, 0.0722);
    return mix(mix(dot(textureLod(source, lo, coarse.z).rgb, k), dot(textureLod(source, vec2(hi.x, lo.y), coarse.z).rgb, k), g.x),
               mix(dot(textureLod(source, vec2(lo.x, hi.y), coarse.z).rgb, k), dot(textureLod(source, hi, coarse.z).rgb, k), g.x), g.y);
}
void main() {
    float asp = res.x / res.y; vec2 p = vec2(qt_TexCoord0.x * asp, qt_TexCoord0.y), C = vec2(calm.x * asp, calm.y), v = qt_TexCoord0 - 0.5;
    float rc = length(p - C);
    vec3 ground = mix(skyTop.rgb, skyLow.rgb, 0.22);
    // a little larger than the screen, so that it can lean without showing an edge
    vec4 t = texture(source, 0.5 + (v * 0.985 + lean * vec2(0.0035, 0.0060)) * crop);
    // a snow field is held down, a night stays as it is; what is held down takes on the blue of the night instead of going grey
    float all = dot(textureLod(source, vec2(0.5), 12.0).rgb, vec3(0.2126, 0.7152, 0.0722)), hold = min(1.0, 0.30 / max(mix(all, around(0.5 + v * crop), 0.5), 0.05)) * gain;
    vec3 c = (t.rgb + ground * (1.0 - t.a)) * hold * mix(vec3(1.0), skyLow.rgb / max(max(skyLow.r, skyLow.g), max(skyLow.b, 0.05)), 0.42 * clamp(1.0 - hold, 0.0, 1.0));
    float m = max(c.r, max(c.g, c.b)); c *= m > 0.60 ? (0.60 + 0.22 * (1.0 - exp((0.60 - m) / 0.22))) / m : 1.0;      // and nothing glares
    c = mix(ground, c, there);
    // the clock has to be read
    c = mix(c, ground, calm.w * (0.80 * smoothstep(calm.z * 1.06, calm.z * 0.90, rc) + 0.34 * exp(-pow(max(rc - calm.z, 0.0) / (calm.z * 0.55), 2.0)) * smoothstep(calm.z * 0.90, calm.z, rc)));
    c *= 1.0 - 0.30 * pow(length(v * vec2(1.05, 1.0)) * 1.28, 3.0); c += (h1(p * res.y) - 0.5) / 255.0;
    float al = 1.0;
    if (flood < 1.0) { float reach = length(vec2(max(C.x, asp - C.x), max(C.y, 1.0 - C.y))) + 0.35, e = rc + (fbm(p * 3.4 + 7.0) - 0.5) * 0.26 + (vn(p * 17.0) - 0.5) * 0.030, edge = flood * reach - 0.12;
        al = smoothstep(edge + 0.015, edge - 0.055, e); float rim = exp(-pow((e - edge + 0.050) / 0.022, 2.0)) + 0.40 * exp(-pow((e - edge + 0.13) / 0.020, 2.0)); c += mix(auroraLow.rgb, light.rgb, 0.65) * rim * 0.50 * smoothstep(0.0, 0.08, flood) * (1.0 - flood * 0.5); }
    fragColor = vec4(c * al, al) * qt_Opacity;
}
