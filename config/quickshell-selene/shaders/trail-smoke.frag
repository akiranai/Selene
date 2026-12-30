#version 440
// trail-smoke.frag - the mist, one step: the air of trail-flow.frag carries it, some is added along the way of the pointer. x: how much, y: its colour (times how much), z: how fresh
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D last;
layout(binding = 2) uniform sampler2D flow;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float dt;
    float time;
    float wide;        // cells
    float stay;        // how long it stays, 1 = as it was made
    float calm;        // 1: laid evenly, for nothing stirs it afterwards
    float give;        // how much is added
    float grain;       // how large a cell is: 1 = 3 px
    vec2  size;        // cells
    vec2  air;         // cells of the air
    vec2  from; vec2 to;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
float off(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; float k = clamp(dot(p - a, d) / max(dot(d, d), 0.0001), 0.0, 1.0); return distance(p, a + d * k); }
// a picture between its dots, sharp: Catmull-Rom with five looks
vec4 sharp(sampler2D t, vec2 at, vec2 size) {
    vec2 p = at * size - 0.5, f = fract(p), i = floor(p) + 0.5, w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f), w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f), m = w1 + w2;
    vec2 a = (i - 1.0) / size, b = (i + w2 / m) / size, c = (i + 2.0) / size; float s = m.x * w0.y + w0.x * m.y + m.x * m.y + w3.x * m.y + m.x * w3.y;
    return (texture(t, vec2(b.x, a.y)) * m.x * w0.y + texture(t, vec2(a.x, b.y)) * w0.x * m.y + texture(t, b) * m.x * m.y + texture(t, vec2(c.x, b.y)) * w3.x * m.y + texture(t, vec2(b.x, c.y)) * m.x * w3.y) / s;
}
void main() {
    vec2 uv = qt_TexCoord0, p = uv * size; vec4 c = max(sharp(last, uv - texture(flow, uv).xy / air, size), 0.0);
    c.xy *= exp(-dt * 0.72 / stay); c.xy = max(c.xy - dt * 0.016 / stay * vec2(1.0, c.y / max(c.x, 0.001)), 0.0); c.z *= exp(-dt * 3.2);
    float d = off(p, from, to), n = mix(wave(p * 0.105 * grain + vec2(time * 1.1, -time * 0.8)), 0.5, 0.8 * calm), k = exp(-pow(d / (wide * (0.55 + 0.9 * n)), 2.0)) * give * (0.35 + 1.1 * n); float hue = 0.5 + 0.5 * sin(time * 0.9 + 0.012 * grain * (p.x + p.y));
    fragColor = vec4(c.x + k, c.y + k * hue, c.z + k * 1.4, 1.0);
}
