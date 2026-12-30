#version 440
// trail-flow.frag - the air the pointer stirs (overlays/trails/Mist.qml), one step: it is carried along by itself, pushed from where it is dense to where it is thin, and
// keeps its eddies. After Guay, Colin and Egli, "Simple and fast fluids" (2011). x y: which way it goes, in cells a step; z: how much denser than usual; w: how it turns.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D last;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float dt;
    float time;
    float wide;        // cells
    float curl;        // how much its eddies are kept alive
    float air;         // a breath of wind
    float rise;
    vec2  size;        // cells
    vec2  from; vec2 to; vec2 push;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
float off(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; float k = clamp(dot(p - a, d) / max(dot(d, d), 0.0001), 0.0, 1.0); return distance(p, a + d * k); }
void main() {
    vec2 uv = qt_TexCoord0, e = 1.0 / size, p = uv * size; vec4 c = texture(last, uv), l = texture(last, uv - vec2(e.x, 0.0)), r = texture(last, uv + vec2(e.x, 0.0)), b = texture(last, uv - vec2(0.0, e.y)), t = texture(last, uv + vec2(0.0, e.y));
    float div = 0.5 * (r.x - l.x + t.y - b.y), turn = 0.5 * (r.y - l.y - t.x + b.x); vec2 dense = 0.5 * vec2(r.z - l.z, t.z - b.z); vec4 was = texture(last, uv - c.xy * e);
    vec2 v = was.xy - 0.34 * dense + 0.06 * (l.xy + r.xy + b.xy + t.xy - 4.0 * c.xy); float z = was.z - 0.34 * div * (1.0 + 0.3 * was.z);
    vec2 g = vec2(abs(r.w) - abs(l.w), abs(t.w) - abs(b.w)); v += curl * turn * vec2(g.y, -g.x) / (length(g) + 0.02);                                          // eddies stay alive
    float k = exp(-pow(off(p, from, to) / wide, 2.0)); v = mix(v, push, k * 0.55 * step(0.0001, dot(push, push)));
    float a = 6.2831853 * wave(vec2(p.x * 0.050 + time * 0.10, p.y * 0.050 - time * 0.07)) * 2.0; v += air * vec2(cos(a), sin(a)) - vec2(0.0, rise);
    float rim = smoothstep(0.0, 3.0, min(min(p.x, p.y), min(size.x - p.x, size.y - p.y))); v *= exp(-dt * 0.42) * rim; z *= exp(-dt * 0.9);
    fragColor = vec4(clamp(v, -6.0, 6.0), clamp(z, -0.8, 2.0), turn);
}
