#version 440
// click-ring.frag - a drop falls on still water where one clicks (overlays/trails/Touch.qml): three ripples run out, the fine one ahead, each wider and weaker the further it has come.
// What lies behind cannot be seen from here, so light and shade alone make the wave: its slopes are lit from the upper left, and small glints stand where the water leans towards the moon
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float gone;        // how much of its time, 0..1
    float half_;       // half the square, in px of a ring at size 1
    float seed;        // 0..1
    float tint;        // how much of the two colours is in the light, 0..1
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
// one ripple and the hollow behind it, added to water.x (how high) and water.y (how steep, outwards)
void ripple(float r, float far, float late, float wide, float much, inout vec2 water) {
    float t = clamp(gone - late, 0.0, 1.0), at = far * (1.0 - pow(1.0 - t, 1.35)), w = wide * (0.55 + 0.9 * sqrt(t)), a = much * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.42, 1.0, gone)) / sqrt(1.0 + at / 30.0);
    float q = (r - at) / w, g = a * exp(-q * q), p = (r - at + 1.9 * w) / (1.25 * w), h = 0.55 * a * exp(-p * p); water += vec2(g - h, (2.0 * p * h / 1.25 - 2.0 * q * g) * 7.0 / w);
}
void main() {
    vec2 p = (qt_TexCoord0 * 2.0 - 1.0) * half_; float r = length(p) + 0.0001; if (r > half_) { fragColor = vec4(0.0); return; } vec2 e = p / r, moon = vec2(-0.622, -0.783), s = vec2(seed * 17.3, seed * 5.1);
    float bent = wave(e * 1.1 + s) - 0.5, far = 0.92 + 0.2 * fract(seed * 7.31), x = r * (1.0 + 0.05 * bent + 0.02 * (wave(e * 2.3 + s.yx + 7.0) - 0.5)); vec2 water = vec2(0.0);      // no compass drew it
    ripple(x, 146.0 * far, 0.0, 5.2, 0.42, water); ripple(x, 122.0 * far, 0.036, 6.8, 1.0, water); ripple(x, 94.0 * far, 0.104, 9.8, 0.62, water); water.y *= smoothstep(0.0, 14.0, r);
    vec2 u = p * 0.16 + vec2(seed * 50.0, gone * 1.9); float n = wave(u); vec2 rough = (vec2(wave(u + vec2(0.096, 0.0)), wave(u + vec2(0.0, 0.096))) - n) * 1.04 * min(abs(water.y) * 2.2, 1.0), lean = rough - water.y * e;      // which way the face of the water looks
    float lit = (dot(lean, moon) + 0.14 * water.x) * (0.57 + 0.75 * wave(e * 1.7 + vec2(seed * 31.0, 3.0 * gone))), up = clamp(lit, 0.0, 1.0); vec2 g = lean - moon * 0.46;
    float glint = 0.9 * exp(-dot(g, g) / 0.012), a = min(up * 0.95, 0.80), b = min(max(-lit, 0.0) * 0.9, 0.62);
    vec3 c = mix(light.rgb, mix(low.rgb, high.rgb, clamp(0.5 + 0.4 * e.x - 0.3 * e.y + bent, 0.0, 1.0)), tint * (1.0 - min(up, 1.0))) * a + mix(middle.rgb, shade.rgb, 0.45) * b; a += b;
    fragColor = vec4(mix(c, vec3(1.0), glint), a + glint * (1.0 - a)) * qt_Opacity;
}
