#version 440
// vision-light.frag: Vision, one palette of the list: a small light just over the water and its broken streak below.
// The quad is twice as high as wide, the light stands at a quarter of its height.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o vision-light.frag.qsb vision-light.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float on;           // 0 one of the others, 1 the chosen one, more: it flares
    float time;
    float seed;
    float empty;        // 1: only a ring, the place for a new one
    vec4 mid; vec4 light;
};
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + 1.0), f.x), f.y); }
void main() {
    vec2 p = (qt_TexCoord0 - vec2(0.5, 0.25)) * vec2(2.0, 4.0); float r = length(p), o = min(on, 1.0), more = max(on - 1.0, 0.0);
    if (empty > 0.5) { float ring = smoothstep(0.026, 0.006, abs(r - 0.21)) * (0.5 + 0.5 * o); fragColor = vec4(light.rgb * ring, ring) * qt_Opacity; return; }
    float breath = 0.90 + 0.10 * sin(time * 1.3 + seed * 2.1) + 0.03 * sin(time * 3.7 + seed), R = mix(0.17, 0.25, o) * (1.0 + 0.25 * more);
    float core = exp(-pow(r / R, 2.0) * 1.3), aura = exp(-r * mix(4.6, 3.0, o)) * smoothstep(1.0, 0.5, r) * (1.0 + more);
    float ray = (exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 3.4) + exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 3.4)) * smoothstep(1.0, 0.6, r) * o * (1.0 + more);
    float air = step(p.y, 0.62), y = p.y - 0.62;                                      // the water begins a little below the light
    vec3 c = (light.rgb * core + mix(mid.rgb, light.rgb, 0.35) * aura * 0.75 + light.rgb * ray * 0.30) * mix(0.62, 1.0, o) * breath;
    float a = clamp(core + aura * 0.55 + ray * 0.2, 0.0, 1.0) * mix(0.62, 1.0, o) * breath;
    float wob = (vn(vec2(y * 7.0 - time * 1.1, seed * 9.0)) - 0.5) * 0.20 * (0.3 + y), len = mix(1.15, 1.9, o), w = mix(0.10, 0.15, o) * (0.55 + 0.75 * vn(vec2(y * 11.0 - time * 1.6, seed * 5.0 + 3.0)));
    float streak = exp(-pow((p.x + wob) / max(w, 0.001), 2.0)) * smoothstep(0.0, 0.10, y) * exp(-max(y, 0.0) * 2.3 / len) * (0.35 + 0.65 * smoothstep(0.30, 0.62, vn(vec2(p.x * 2.0, y * 15.0 - time * 1.5) + seed))) * smoothstep(2.35, 1.6, y) * (1.0 + 0.6 * more);
    vec3 below = mix(mid.rgb, light.rgb, 0.55) * streak * 0.75 + mix(mid.rgb, light.rgb, 0.35) * aura * 0.55;
    c = mix(below, c, air); a = mix(streak * 0.45 + aura * 0.30, a, air);
    fragColor = vec4(c, clamp(a, 0.0, 1.0)) * qt_Opacity;
}
