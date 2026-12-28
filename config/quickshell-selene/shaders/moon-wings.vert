#version 440
// moon-wings.vert - a butterfly of light over the menu lake (overlays/MoonWings.qml): a petal on the water wakes, flies a while and falls apart into light.
// Its flight, its bending wings, its dust, its light and its image in the water. Everything is a function of the time, nothing is remembered: dust lies where a wing was a moment ago.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o moon-wings.vert.qsb moon-wings.vert
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out vec4 a;       // wings: facing, light from the moon, beat, distance from the root. Others: see main
layout(location = 2) out vec4 b;
layout(location = 3) out vec2 scr;     // where on the screen, in heights
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;        // seconds, 0..1200, then it starts again without a seam
    float part;        // 0 its light on the water, 1 its image in the water, 2 wings, 3 dust, 4 the petal it was and its heart
    float who;
    vec2  res;
    float span;        // half span, in screen heights
    float tall;        // the painting: height in half spans
    float root;        // where the wings grow, 0..1 of its height
    float grains;
    float show;        // 0..1 with the lake
    float turn;        // seconds a whole round would take
    float wave;        // the lake's own time, for the branches
    vec2  lean;        // pointer, as in the lake
    vec4  light;
    vec4  warm;
    vec4  low;
    vec4  high;
    vec4  shade;
};
const float TAU = 6.2831853, LOOP = 1200.0, LIFE = 30.0, SE = 0.866, CE = 0.5;      // the lake is seen from 60 degrees above
float hs(float n) { n = fract(mod(n, 997.0) * 0.1031); n *= n + 33.33; n *= n + n; return fract(n); }
float S(float n, float t, float p) { return sin(TAU * (n * t / LOOP + p)); }      // n whole: no seam
float sm(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }

vec2 life(float t) { float k = t / LIFE + who * 0.27 + 0.13, i = floor(k); return vec2(mod(i, LOOP / LIFE) + who * 41.0, (k - i) * LIFE); }      // x the number of this life, y seconds in it
float rate() { return 1.15 + floor(hs(who + 3.0) * 6.0) * 0.05; }
// how it beats: angle of the wings, how much it beats (0 sailing), phase of the stroke, climb
vec4 rhythm(float t) {
    float T = 7.5, k = t / T + who * 0.37, i = floor(k), f = (k - i) * T, n = 3.0 + floor(3.0 * hs(mod(i, 160.0) + who * 17.0)), fr = rate(), en = n / fr, y = life(t).y;
    float on = max(smoothstep(0.0, 0.55, f) * (1.0 - smoothstep(en - 0.45, en + 0.55, f)), smoothstep(2.2, 3.0, y) * (1.0 - smoothstep(6.0, 7.2, y)));      // it needs a few strong beats to leave the water
    float ph = TAU * fract(fr * t + who * 0.3), w = ph + 0.42 * (1.0 - cos(ph));      // down faster than up
    float sail = 0.26 + 0.09 * S(211.0, t, who * 0.4) + 0.05 * S(389.0, t, who * 0.7), ang = mix(1.42, mix(sail, 0.34 + 0.86 * cos(w), on), smoothstep(1.2, 2.6, y));      // born with closed wings
    return vec4(ang, on, w, smoothstep(0.0, en, f) - smoothstep(en, T, f));
}
// where it is: x and y on the screen of the point of the water under it, z height over the water (all in screen heights).
// Its way is a piece of a round about the clock, on the left or on the right: above and below the clock stand words
vec3 way(float t) {
    float asp = res.x / res.y, dir = mod(who, 2.0) < 0.5 ? 1.0 : -1.0; vec4 r = rhythm(t); vec2 l = life(t);
    float gone = TAU * (l.y - 2.0) / turn * smoothstep(0.6, 6.0, l.y), an = (mod(l.x, 2.0) < 0.5 ? 3.14159265 : 0.0) + (hs(l.x + 2.0) - 0.5) * 0.50 + dir * (gone - 0.5 * TAU * (LIFE - 2.0) / turn);
    float x = asp * 0.365 * (1.0 + 0.10 * S(23.0, t, who * 0.31) + 0.05 * S(61.0, t, who * 0.77)) * (0.92 + 0.16 * hs(l.x + 7.0)), y = 0.375 * (1.0 + 0.13 * S(31.0, t, who * 0.53) + 0.05 * S(73.0, t, who * 0.19)) * (0.92 + 0.20 * hs(l.x + 8.0));
    float z = (0.056 + 0.022 * S(37.0, t, who * 0.61) + 0.026 * r.w) * smoothstep(2.4, 7.5, l.y) - sin(r.z) * r.y * span * 0.16;
    return vec3(asp * 0.5 + cos(an) * x, 0.52 + sin(an) * y, z);
}
vec3 world(vec3 w) { return vec3(w.x, -w.y / SE, w.z); }                              // x right, y away from us, z up
vec2 seen(vec3 p) { return vec2(p.x, -(p.y * SE + p.z * CE)); }
struct Pose { vec3 P, f, r, u; };
Pose pose(float t) {
    Pose o; vec3 A = world(way(t - 0.45)), B = world(way(t)), C = world(way(t + 0.45)); vec3 d0 = B - A, d1 = C - B, f = C - A; f.z = 0.0; f = normalize(f + vec3(1e-6, 0.0, 0.0)); o.P = B;
    float yaw = clamp((d0.x * d1.y - d0.y * d1.x) / max(length(d0.xy) * length(d1.xy), 1e-6), -0.6, 0.6); vec4 r = rhythm(t);
    float pitch = 0.20 + 0.16 * r.y + 0.12 * r.y * sin(r.z + 0.6), roll = yaw * 2.6 + 0.07 * S(97.0, t, who * 0.23);
    vec3 side = vec3(f.y, -f.x, 0.0), up = vec3(0.0, 0.0, 1.0); o.f = f * cos(pitch) + up * sin(pitch); vec3 u = up * cos(pitch) - f * sin(pitch); o.r = side * cos(roll) + u * sin(roll); o.u = u * cos(roll) - side * sin(roll); return o;
}
float grown(float t) { return sm((life(t).y - 1.0) / 2.2); }
// a point of a wing: s out from the body, c forward from the root, both in half spans. The edge follows the root, the tail follows the edge
vec3 wing(float t, float s, float c, float side, out vec3 n) {
    Pose o = pose(t); float fr = rate(), x = 0.0, z = 0.0, ds = s / 7.0, al = 0.0, back = max(-c, 0.0);
    for (int i = 0; i < 7; i++) { float q = (float(i) + 0.5) * ds; al = rhythm(t - (0.10 * q + 0.13 * back) / fr).x * smoothstep(0.0, 0.07, q); x += cos(al) * ds; z += sin(al) * ds; }
    float far = smoothstep(0.35, 1.45, back); z += far * 0.13 * sin(TAU * t * 0.55 - back * 4.2 + side * 0.7 + who); x += far * 0.10 * sin(TAU * t * 0.40 - back * 3.4 + side * 1.9 + who * 2.0);
    vec4 r = rhythm(t); float cs = c + s * 0.07 * cos(r.z) * r.y; n = o.u * cos(al) - o.r * side * sin(al);
    return o.P + (o.f * cs + o.r * side * x + o.u * z) * span * (0.90 + 0.22 * hs(who + 11.0)) * grown(t);
}
void main() {
    uv = qt_MultiTexCoord0; a = vec4(0.0); b = vec4(0.0); vec2 q = vec2(-9.0); float t = time; vec3 n; vec3 V = vec3(0.0, -CE, SE), L = normalize(vec3(-0.62, 0.30, 0.72));
    if (part < 0.5) { vec3 g = way(t); vec2 e = (uv - 0.5) * 2.0 * vec2(5.2, 4.4); q = g.xy + e * span; a = vec4(e, g.z / span, grown(t)); b = vec4(life(t).y, 0.0, g.xy); }
    else if (part < 2.5) {
        float side = uv.x < 0.5 ? -1.0 : 1.0, s = abs(uv.x * 2.0 - 1.0), c = (root - uv.y) * tall; vec3 p = wing(t, s, c, side, n);
        a = vec4(abs(dot(n, V)), dot(n, L), 0.0, length(vec2(s, c))); b = vec4(s, uv.y, 0.0, side);
        if (part < 1.5) { p.z = -p.z; q = seen(p); q.x += 0.0060 * sin(q.y * 95.0 + t * 1.7) + 0.0035 * sin(q.y * 41.0 - t * 1.1); }
        else { vec3 P = world(way(t)); q = seen(p); vec2 q0 = seen(P); q = q0 + (q - q0) / max(1.0 - dot(p - P, V) * 1.6, 0.4); }
    } else if (part < 3.5) {                                                         // dust: quads strung on one row, the ways between them are not drawn
        float cols = 2.0 * grains - 1.0, j = floor(uv.x * cols + 0.5), k = floor(j * 0.5), cx = mod(j, 2.0) * 2.0 - 1.0, cy = uv.y * 2.0 - 1.0, every = 5.0 / grains, m = floor(t / every) - k, born = m * every, old = t - born, id = mod(m, LOOP / every) + who * 71.0;
        float last = 2.2 + 2.8 * hs(id), s = 0.25 + 0.65 * pow(hs(id + 1.0), 0.7), c = 0.35 - 1.0 * hs(id + 2.0); vec3 p = wing(born, s, c * (0.4 + 0.6 * s), hs(id + 3.0) < 0.5 ? -1.0 : 1.0, n);
        p += vec3(hs(id + 4.0) - 0.5, hs(id + 5.0) - 0.5, 0.25 * hs(id + 6.0)) * span * 0.80 * (1.0 - exp(-old * 1.1)); p.z = max(p.z - span * 0.035 * old * old, 0.0); p.x += span * 0.10 * sin(old * 1.3 + id);
        float big = hs(id + 7.0), sz = (big > 0.94 ? 4.2 : 0.9 + 1.2 * big * big) / 1080.0, k0 = smoothstep(0.0, 0.25, old) * (1.0 - smoothstep(last * 0.45, last, old)), tw = 0.55 + 0.45 * sin(t * (2.0 + 4.0 * hs(id + 8.0)) + id * 2.0);
        q = seen(p) + vec2(cx, cy) * sz * 4.0; a = vec4(cx, cy, k0 * tw * mix(0.45, 1.0, rhythm(born).y), k); b = vec4(big, hs(id + 9.0), life(born).x != life(t).x ? 0.0 : grown(born), 0.0);
    } else { vec2 e = (uv - 0.5) * 2.0; Pose o = pose(t); q = seen(o.P + o.f * span * 0.05 * grown(t)) + e * span * 1.25; a = vec4(e, 0.0, grown(t)); b = vec4(life(t), 0.0, 0.0); }
    scr = q; gl_Position = qt_Matrix * vec4(q * res.y, 0.0, 1.0);
}
