#version 440
// farewell.frag — a picture of something on the lock screen melts into light and rises
// like mist, with a few fine sparks. p = 0 is the picture itself.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o farewell.frag.qsb farewell.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float p;
    float pad;         // empty room round the picture, in pixels
    float seed;
    float whole;       // 1: rises in one piece (the sleeper)
    vec2  size;        // of the whole quad, in pixels
    vec4  tint;
};
float h1(vec2 q) { q = fract(q * vec2(123.34, 456.21)); q += dot(q, q + 45.32); return fract(q.x * q.y); }
float vn(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float gone(vec2 q, vec2 is) {                                       // 0 still there .. 1 gone; wide and soft
    vec2 u = clamp(q / is, 0.0, 1.0);
    float order = whole > 0.5 ? 0.30 * u.y + 0.16 * vn(q / 80.0 + seed) : 0.34 * (1.0 - u.x) + 0.28 * vn(q / 64.0 + seed);
    return clamp((p * 1.55 - order) / 0.93, 0.0, 1.0);
}
vec4 pic(vec2 q, vec2 is) { vec2 u = q / is; return any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0))) ? vec4(0.0) : texture(source, u); }
void main() {
    vec2 is = size - 2.0 * pad, q = qt_TexCoord0 * size - pad, s = q; float l = 0.0;
    vec2 all = vec2(0.0, -0.42 * p * p) * pad * whole;                // the sleeper floats up in one piece
    vec2 sway = vec2(vn(q / 90.0 + seed + p) - 0.4, -0.45 - 0.35 * vn(q / 60.0 + 9.0 + seed)) * pad * mix(0.75, 0.22, whole);
    for (int i = 0; i < 3; i++) { l = gone(s, is); s = q - all - sway * l * l; }
    // melting: softer the further it is, thinner like mist
    float b = 1.0 + 7.0 * l; vec4 c = pic(s, is);
    if (l > 0.02) { c = c * 0.28 + 0.18 * (pic(s + vec2(b, 0.0), is) + pic(s - vec2(b, 0.0), is) + pic(s + vec2(0.0, b), is) + pic(s - vec2(0.0, b), is)); }
    float mist = 0.75 + 0.5 * vn(s / 26.0 + vec2(seed, p * 2.0)), a = pow(1.0 - l, 1.7) * mix(1.0, mist, smoothstep(0.0, 0.4, l)); a = clamp(a, 0.0, 1.0);
    float glow = smoothstep(0.0, 0.30, l) * (1.0 - smoothstep(0.35, 0.95, l));
    vec4 o = c * a; o.rgb += tint.rgb * c.a * a * glow * 0.42;
    // a few fine sparks let go and climb faster than the mist
    for (int k = 0; k < 2; k++) {
        float fk = float(k), cell = 13.0 + 8.0 * fk; vec2 g = q + vec2(sin(p * 5.0 + fk * 2.0 + q.y * 0.03) * 7.0, pad * (0.55 + 0.35 * fk) * p * p), id = floor(g / cell), at = (id + 0.25 + 0.5 * vec2(h1(id + seed), h1(id + seed + 4.0))) * cell;
        if (h1(id + 7.0 * fk + seed) < mix(0.80, 0.90, whole)) continue;
        float al = pic(at, is).a, ll = gone(at, is), r = 0.7 + 0.8 * h1(id + 2.0), dd = length(g - at);
        float sp = al * smoothstep(0.08, 0.30, ll) * (1.0 - smoothstep(0.55, 1.0, ll)) * (exp(-dd * dd / (r * r)) + 0.16 * exp(-dd / (r * 2.4)));
        o += vec4(mix(tint.rgb, vec3(1.0), 0.4), 0.5) * sp;
    }
    fragColor = o * qt_Opacity;
}
