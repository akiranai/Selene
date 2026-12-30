#version 440
// idle-orbits.frag - the two orbits of the screensaver "Your windows": golden dust with gaps, as in the sky of Super+Tab, brighter behind a card that
// has just gone by. side 0: the half behind the moon, 1: the half before it. Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix; float qt_Opacity; float high; float time; float side; float grow; float squash; float wake;      // grow 0..1: how far they are drawn; wake 0..1: the glow behind the cards
    vec4  rect;       // where this picture lies (heights)
    vec4  a; vec4 b;  // middle x, y, radius, how it leans
    vec4  gone;       // where the cards are: first angle and how many, for a and for b
    vec4  gold; vec4 light;
};
const float TAU = 6.2831853;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
vec4 ring(vec2 p, vec4 r, vec2 who, float seed) {
    if (r.z < 0.01) return vec4(0.0); p -= r.xy; float c = cos(r.w), s = sin(r.w), px = 1.0 / high; p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c); vec2 rad = vec2(r.z, r.z * squash), e = p / rad; float l = length(e), d = (l - 1.0) * l / max(length(e / rad), 1e-4); if (abs(d) > 0.065) return vec4(0.0); e = (p - normalize(e / rad) * d) / rad; float an = atan(e.y, e.x), sp = length(vec2(sin(an), squash * cos(an)));      // from the nearest place on the line, or the grains lean
    if (side < 0.5 ? an > 0.0 : an <= 0.0) return vec4(0.0);
    float near = 0.62 + 0.38 * sin(an), drawn = smoothstep(0.0, 0.10, grow * 1.12 - abs(mod(an + 1.5707963, TAU) - 3.14159265) / 3.14159265);
    float k = fract((an - who.x) / TAU * who.y), trail = who.y > 0.5 ? wake * pow(1.0 - k, 2.4) : 0.0;                  // k: how long ago somebody was here
    float len = (an + time * 0.012) * r.z, fine = 0.0, wide = (1.6 + 5.0 * near) * px * high / 1080.0;
    float body = smoothstep(0.26, 0.72, vn(vec2(len * 5.0, seed))), line = smoothstep(1.5 * px, 0.2 * px, abs(d)) * (0.30 + 0.70 * body);
    for (int i = 0; i < 3; i++) { float fi = float(i), cell = (3.2 + 1.9 * fi) * px * high / 1080.0; vec2 g = vec2((an + time * (0.010 + 0.004 * fi)) * r.z, d) / cell + fi * 11.3, id = floor(g); id.x = mod(id.x + 1024.0, 2048.0) - 1024.0; float w = h1(id + seed), y = (id.y + 0.5 - fi * 11.3) * cell;
        vec2 o = 0.5 + 0.30 * vec2(h1(id + 3.0) - 0.5, h1(id + 5.0) - 0.5); float here = exp(-y * y / (wide * wide * (2.0 + 5.0 * trail))); fine += step(1.0 - 0.36 * here * (0.35 + 0.8 * body + trail), w) * smoothstep(0.34, 0.06, length((fract(g) - o) * vec2(sp, 1.0))) * (0.45 + 0.55 * sin(time * (0.8 + 2.0 * w) + w * 90.0)); }
    float glowy = exp(-d * d / (wide * wide * 10.0)) * trail * 0.16; vec3 col = mix(gold.rgb, light.rgb, 0.25 + 0.45 * trail); float v = (line * (0.32 + 0.45 * trail) + fine * (0.55 + 0.6 * trail) + glowy) * near * drawn;
    return vec4(col * v, v * 0.6);
}
void main() {
    vec2 p = rect.xy + qt_TexCoord0 * rect.zw; vec4 c = ring(p, a, gone.xy, 3.0) + ring(p, b, gone.zw, 9.0); fragColor = min(c, vec4(1.0)) * qt_Opacity;
}
