#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-bloom.vert - what grows on the twig of trail-twig.vert, and what falls from it. 64 knots, a: x, y, when, how far along; b: the way it grew there (as long as 1 + how much grows on it),
// seed and before the point its kind (0 blossoms, 1 frost, 2 green leaves, 3 4 5 red ones of the cherry, the maple, the ginkgo), side times 1 + how many side twigs
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 q;          // -1..1 in the square (a side twig: px across, tone; a leaf: place in the picture), row of the picture (-1 dust, -2 wood, -3 leaf, -4 crystal, -5 glitter), how much of it
layout(location = 1) out vec4 h;          // step of opening, light in its heart, half its thickness, how far it has dissolved (a leaf: light on its two halves, across -1..1)
layout(location = 2) out vec4 more;       // a leaf: its shade, how old, 1 its underside; a crystal: seed, half its size
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float part;        // 0 side twigs, 1 blossoms, gold dust, crystals, 2 leaves behind the wood, 3 leaves in front of it, 4 frost that falls
    float life;        // seconds
    float size;        // 1 = as it was drawn
    float quick;       // how much faster it grows when it has only a short time to stand
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11; mat4 a12; mat4 a13; mat4 a14; mat4 a15;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11; mat4 b12; mat4 b13; mat4 b14; mat4 b15;
    vec4  shade; vec4 middle; vec4 light; vec4 deep; vec4 pale; vec4 warm; vec4 gold;      // three of the wood, two of a blossom, its small lights
    vec4  leaf0; vec4 leaf1; vec4 leaf2; vec4 leaf3;      // a leaf in the shadow, and the shades one can have
};
#include "trail-twig.glsl"
const float TAU = 6.2831853;
float h1(float n) { n = fract(n * 0.1031); n *= n + 33.33; return fract(n * (n + n)); }      // without sin(): there the last bit decides, and a leaf might not find the twig it hangs on
vec4 A(int i) { int m = i / 4, c = i - 4 * m; return (m < 8 ? (m < 4 ? (m < 2 ? (m < 1 ? a0[c] : a1[c]) : (m < 3 ? a2[c] : a3[c])) : (m < 6 ? (m < 5 ? a4[c] : a5[c]) : (m < 7 ? a6[c] : a7[c]))) : (m < 12 ? (m < 10 ? (m < 9 ? a8[c] : a9[c]) : (m < 11 ? a10[c] : a11[c])) : (m < 14 ? (m < 13 ? a12[c] : a13[c]) : (m < 15 ? a14[c] : a15[c])))); }
vec4 B(int i) { int m = i / 4, c = i - 4 * m; return (m < 8 ? (m < 4 ? (m < 2 ? (m < 1 ? b0[c] : b1[c]) : (m < 3 ? b2[c] : b3[c])) : (m < 6 ? (m < 5 ? b4[c] : b5[c]) : (m < 7 ? b6[c] : b7[c]))) : (m < 12 ? (m < 10 ? (m < 9 ? b8[c] : b9[c]) : (m < 11 ? b10[c] : b11[c])) : (m < 14 ? (m < 13 ? b12[c] : b13[c]) : (m < 15 ? b14[c] : b15[c])))); }
vec2 turned(vec2 d, float a) { float c = cos(a), s = sin(a); return vec2(c * d.x - s * d.y, s * d.x + c * d.y); }
// the knot at hand
vec4 a; vec2 d, o; float s, t, grown, many, twigs, side;
vec2 on(float off) { return a.xy + d * off + o * bend(a.w + off, grown); }      // a place on the main twig, so many px from the knot
float has(float rank) { return smoothstep(rank, rank + 0.1, many); }            // what is there from this amount on
float few(float r, float p) { return r < p ? 0.9 * r / p : 1.0 + 0.8 * (r - p) / (1.0 - p); }      // the rank of something that is there in p of all cases when the amount is 1
// one of its two side twigs: three points, two directions, how much of it is there, how far it has grown
vec2 P0, P1, P2, E0, E1; float have, len, g;
void twig(float n) {
    float m = 60.0 * n, r = h1(s + m), hand = side * (1.0 - 2.0 * n), rank = h1(s + 50.0 + n); have = smoothstep(0.0, 0.1, twigs - (n < 0.5 ? 0.9 * rank : 1.0 + 0.95 * rank)); len = mix(11.0, 31.0 - 6.0 * n, r * r) * have * size;
    g = smoothstep(0.10 + 0.15 * n, 1.05 + 0.2 * n, grown); E0 = turned(d, hand * mix(0.65, 1.15, h1(s + m + 1.0))); E1 = normalize(turned(E0, -hand * mix(0.3, 0.9, h1(s + m + 2.0))) + vec2(0.0, -0.22));
    P0 = on(size * (n > 0.5 ? (h1(s + 53.0) < 0.5 ? -1.0 : 1.0) * (7.0 + 9.0 * h1(s + 54.0)) : (1.0 - have) * 22.0 * (h1(s + 53.0) - 0.5))); P1 = P0 + E0 * len * 0.55; P2 = P1 + E1 * len * 0.5;
}
vec2 along(float u) { return mix(mix(P0, P1, u), mix(P1, P2, u), u); }
vec2 goes(float u) { return normalize(mix(E0 * 0.55, E1 * 0.5, u)); }
void leaf_(float j, float k, float y, float kind);
void rime_(float i, float j, float k, float y);
void main() {
    float leafy = step(1.5, part) * step(part, 3.5), each = part < 0.5 ? 14.0 : part < 1.5 ? 11.0 : leafy > 0.5 ? 7.0 : 24.0, wide = 4.0 + leafy, col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), m = floor(col_ / wide), k = col_ - wide * m, y = qt_MultiTexCoord0.y; if (k > wide - 1.5) { m += 1.0; k = 0.0; y = 0.0; } else if (k > wide - 2.5) { k = wide - 3.0; y = 0.0; }
    q = vec4(0.0); h = vec4(0.0); more = vec4(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0); float i = floor((m + 0.5) / each), j = m - i * each; if (i > 63.5) return; a = A(int(i + 0.5)); vec4 b = B(int(i + 0.5)); t = time - a.z; if (a.z < 0.5 || t < 0.0 || t > life + 2.2) return;
    float kind = floor(b.z); many = length(b.xy) - 1.0; twigs = abs(b.w) - 1.0; side = sign(b.w); d = normalize(b.xy); o = vec2(-d.y, d.x); s = fract(b.z) * 61.3; grown = t * quick;
    if (leafy > 0.5) { if (kind > 1.5) leaf_(j, k, y, kind); return; }
    if (part > 3.5) { if (kind == 1.0) rime_(i, j, k, y); return; }
    float r1 = h1(s + 1.0), r2 = h1(s + 2.0), r3 = h1(s + 3.0), r4 = h1(s + 4.0), r5 = h1(s + 5.0), late = 0.50 + 0.55 * r3, tipped = has(0.9 * h1(s + 70.0));
    if (part < 0.5) {                                       // seven pieces of a bent side twig, and of another one
        float n = step(6.5, j); j -= 7.0 * n; twig(n); if (have < 0.01) return; if (n > 0.5) tipped = has(0.9 * h1(s + 79.0));
        float u0 = g * j / 7.0, u1 = g * (j + 1.0) / 7.0, u = mix(u0, u1, k), x = u / max(g, 0.01); vec2 p = along(u), e = goes(u); float w = (mix(1.45, 0.55, u) + 0.95 * exp(-u * 9.0)) * mix(0.5, 1.0, g) * size * (1.0 - 0.8 * x * x * (kind > 1.5 ? 0.45 : kind > 0.5 ? 1.0 : 1.0 - tipped)), v = (y * 2.0 - 1.0) * (w + max(size, 1.0) + (kind == 1.0 ? 2.6 * size : 0.0)); vec2 f = vec2(-e.y, e.x);
        q = vec4(v, dot(f, normalize(vec2(-0.62, -0.78))), -2.0, g > 0.01 ? 1.0 : 0.0); h = vec4(a.w + 20.0 * u, kind == 1.0 ? min(many, 1.6) * smoothstep(1.0, 0.94, x) : 0.0, w, smoothstep(0.72, 1.0, t / life) * 1.32); more = vec4(grown - 0.35 * u, a.w * 1.7 + u * len, 0.0, 0.0); gl_Position = qt_Matrix * vec4(p + f * v, 0.0, 1.0); return;
    }
    twig(j > 8.5 && j < 9.5 ? 1.0 : 0.0);
    vec2 c = vec2(0.0), tip = along(g), dir = goes(g); float half_ = 0.0, turn = 0.0, open_ = smoothstep(0.0, 0.85, grown - late); q = vec4(k * 2.0 - 1.0, y * 2.0 - 1.0, 0.0, 1.0);
    if (j < 2.5 || j > 8.5) {                               // at its tip, at the knot, half way along it; at the tip of the other one, and one more on the main twig
        float big, there = 0.0; if (j < 0.5) { c = tip + o * side * 2.0 * (1.0 - have) * size; big = mix(9.0, 12.5, r4); there = tipped; } else if (j < 1.5) { there = has(few(1.0 - r5, 0.55)); c = on(0.0) - o * side * 1.5 * size; dir = turned(d, -side * mix(1.0, 1.7, r2)); big = mix(7.5, 11.0, r2); open_ = smoothstep(0.0, 0.85, grown - late - 0.18); }
        else if (j < 2.5) { there = has(mix(11.0, 31.0, h1(s) * h1(s)) < 19.0 ? 1.0 + 0.8 * h1(s + 72.0) : 0.9 * h1(s + 72.0)) * step(0.5, have); c = along(0.55 * g); dir = turned(E0, -side * 1.1); big = 6.5; open_ = 0.42 * smoothstep(0.0, 0.8, grown - late + 0.1); c += dir * 2.0 * size; }
        else if (j < 9.5) { there = has(0.9 * h1(s + 79.0)) * have; c = tip; big = mix(7.5, 11.0, h1(s + 74.0)); open_ = smoothstep(0.0, 0.85, grown - late - 0.25); }
        else { there = has(1.0 + h1(s + 73.0)); float off = 14.0 + 8.0 * h1(s + 75.0), f = h1(s + 76.0) < 0.5 ? -1.0 : 1.0; c = on(-off * size) + o * f * 1.5 * size; dir = turned(d, f * mix(0.7, 1.7, h1(s + 77.0))); big = mix(7.0, 10.0, h1(s + 78.0)); open_ = smoothstep(0.0, 0.85, grown - late - 0.1); }
        if (kind == 1.0) {                                  // crystals of frost: they grow out of the tips, a few smaller ones out of the wood
            float r = h1(s + 80.0 + j), small = step(0.5, j) * (1.0 - step(8.5, j) * step(j, 9.5)), R = mix(7.5, 13.0, r) * mix(1.0, 0.62, small) * size * there * (small > 0.5 && r < 0.45 ? 0.0 : 1.0); if (R < 0.5) return; if (small > 0.5) { dir = normalize(dir * 0.5 + vec2(-0.25, -0.90)); if (j > 0.5 && j < 1.5) c = on(0.0) + o * thick(a.w, grown) * 0.6 * sign(dot(o, vec2(-0.62, -0.78))); }
            half_ = R * 0.66; c += dir * half_ * 0.65; turn = atan(dir.x, -dir.y); q.z = -4.0; h = vec4(clamp((grown - 0.65 - 0.40 * r) / 1.20, 0.0, 1.0), 0.0, 0.0, smoothstep(0.72, 0.94, t / life)); more = vec4(floor(r * 97.0), half_, 0.0, 0.0); vec2 e = turned(q.xy, turn); gl_Position = qt_Matrix * vec4(c + e * half_, 0.0, 1.0); return;
        }
        if (kind > 1.5) there *= kind < 2.5 && j > 0.5 && j < 1.5 && h1(s + 71.0) < 0.10 ? 1.0 : 0.0; if (there < 0.01) return;      // green leaves: now and then a blossom is left over
        float row = floor(3.99 * h1(s + 11.0 + j)), up = smoothstep(0.22, 0.60, grown); turn = atan(dir.x, -dir.y); if (row < 1.5) turn *= 1.0 - 0.55 * open_; turn += 0.05 * sin(time * 1.3 + s); half_ = big * size * there * up * (1.0 + 0.10 * sin(3.1416 * clamp((grown - late) / 0.9, 0.0, 1.0)));
        c += dir * half_ * 0.22; q.z = row; q.w = up; h = vec4(open_ * 7.0, 0.35 * open_ + 0.8 * sin(3.1416 * clamp((grown - late) / 1.1, 0.0, 1.0)) * open_, 0.0, smoothstep(0.74 + 0.05 * r1, 0.98, t / life));
    } else if (kind == 1.0) {                               // a little glitter in the frost
        float r = h1(s + 30.0 + j), rr = h1(s + 40.0 + j), glint = pow(0.5 + 0.5 * sin(time * (1.4 + 1.5 * r) + rr * TAU), 14.0) * smoothstep(1.2, 1.9, grown) * smoothstep(0.80, 0.70, t / life) * has(0.9 * r); if (glint < 0.01 || j > 6.5) return;
        if (j < 4.5) c = along(rr * g) + vec2(0.0, -1.0) * size; else c = on((rr - 0.5) * 40.0 * size) + o * thick(a.w, grown) * sign(dot(o, vec2(-0.62, -0.78))); half_ = mix(5.0, 9.0, h1(s + 45.0 + j)) * size; q.z = -5.0; q.w = glint;
    } else if (j < 4.5) {                                   // two petals fall when it goes
        float r = h1(s + 20.0 + j), x = t - life * (0.70 + 0.12 * r), last = 1.5 + 0.7 * r; if (kind > 0.5 || tipped < 0.01 || x < 0.0 || x > last) return; if (j > 3.5 && r5 > 0.6) return;
        c = tip + vec2(7.0 * x + 7.0 * sin(x * 3.0 + r * TAU) * min(x, 1.0), 8.0 * x + 13.0 * x * x - 2.5 * cos(x * 6.0 + r * TAU) * min(x, 1.0)); turn = r * TAU + x * (r - 0.5) * 4.0; half_ = 9.5 * size * tipped; q.z = 4.0; q.w = smoothstep(0.0, 0.1, x) * smoothstep(last, last * 0.6, x); h = vec4(mod(x * (3.0 + 2.0 * r) + r * 8.0, 8.0), 0.0, 0.0, 0.0);
    } else {                                                // gold dust as it opens
        float r = h1(s + 30.0 + j), rr = h1(s + 40.0 + j), x = (grown - late - 0.15 - 0.3 * rr) / (0.9 + 0.8 * r); if (x < 0.0 || x > 1.0 || kind == 1.0 || kind < 0.5 && tipped < 0.01 || kind > 1.5 && (j > 6.5 || has(0.9 * h1(s + 101.0)) < 0.01)) return; float an = rr * TAU; c = tip + vec2(cos(an), sin(an)) * (6.0 + 13.0 * r) * size * (1.0 - exp(-3.0 * x)) + vec2(0.0, -9.0 * x * x); half_ = (4.0 + 3.0 * r) * size; q.z = -1.0; q.w = (1.0 - x) * (1.0 - x) * smoothstep(0.0, 0.1, x);
    }
    vec2 e = turned(q.xy, turn); gl_Position = qt_Matrix * vec4(c + e * half_, 0.0, 1.0);
}
// a leaf: a sheet folded along its middle vein that opens like a book, held by its stalk. When its time has come it lets go and sails down as it hung there
void leaf_(float j, float k, float y, float kind) {
    float z = s + 100.0 + 7.0 * j, r0 = h1(z), r1 = h1(z + 1.0), r2 = h1(z + 2.0), r3 = h1(z + 3.0), r4 = h1(z + 4.0), r5 = h1(z + 5.0), r6 = h1(z + 6.0), red = step(2.5, kind); if ((r0 < 0.42 ? 2.0 : 3.0) != part) return;
    twig(j > 3.5 && j < 5.5 ? 1.0 : 0.0); float u, hand, there, off;      // where it sits: at the tip, twice along the side twig, at the knot, twice on the other side twig, once more on the main twig
    if (j < 0.5) { u = 1.0; hand = 0.0; off = 0.0; there = has(0.9 * r1); } else if (j < 1.5) { u = 0.66; hand = side; off = 9.0; there = has(few(r1, 0.85)); } else if (j < 2.5) { u = 0.34; hand = -side; off = -9.0; there = has(few(r1, 0.55)); }
    else if (j < 3.5) { u = -1.0; hand = -side; off = 0.0; there = has(few(r1, 0.45)); } else if (j < 4.5) { u = 1.0; hand = 0.0; off = 0.0; there = has(0.9 * r1) * have; } else if (j < 5.5) { u = 0.5; hand = side; off = 0.0; there = has(few(r1, 0.5)) * have; } else { u = -1.0; hand = r6 < 0.5 ? -1.0 : 1.0; off = -(14.0 + 8.0 * r5); there = has(1.0 + r1); }
    float late = 0.22 + 0.38 * abs(u) * have + 0.25 * r2, w = clamp((grown - late) / (1.05 + 0.30 * r3), 0.0, 1.0), ease = w * w * (3.0 - 2.0 * w); if (there < 0.01 || w <= 0.0) return;
    vec2 foot = along(u * g), e = goes(u * g); if (u < 0.0) { foot = on(off * size) + o * hand * thick(a.w + off * size, grown) * 0.6; e = d; } else foot = mix(on(off * size), foot, have);
    vec2 dir = turned(e, (hand == 0.0 ? 0.6 * (r4 - 0.5) : hand * mix(0.55, 1.10, r4)) * mix(0.3, 1.0, ease)); dir = normalize(dir + vec2(0.0, 0.10 + 0.22 * r5) * ease);
    // its picture: the end of the stalk, the tip, how wide
    float cell = kind < 3.5 ? 3.0 : kind > 4.5 ? 2.0 : r6 < 0.5 ? 0.0 : 1.0, wide = cell > 2.5 ? 0.235 : cell > 1.5 ? 0.29 : cell > 0.5 ? 0.34 : 0.40; vec2 low = cell > 2.5 ? vec2(0.430, 0.965) : cell > 1.5 ? vec2(0.484, 0.885) : cell > 0.5 ? vec2(0.520, 0.835) : vec2(0.482, 0.915), top = cell > 2.5 ? vec2(0.517, 0.030) : cell > 1.5 ? vec2(0.500, 0.290) : cell > 0.5 ? vec2(0.516, 0.115) : vec2(0.498, 0.070);
    float H = mix(18.0, 36.0, r3 * sqrt(r3)) * (cell > 2.5 ? 1.0 : 0.92) * size * there * mix(0.30, 1.0, ease) * smoothstep(0.0, 0.12, w), x = k - 1.0, L = length(top - low) * H, fold = mix(1.42, 0.25 + 0.30 * r6, smoothstep(0.10, 1.0, w)), bow = mix(1.0, 0.25 + 0.45 * r2, ease);
    // let go
    float from = max(life * (red > 0.5 ? 0.45 + 0.35 * r5 : 0.66 + 0.18 * r5), (late + 1.05 + 0.30 * r3) / quick), pace = sqrt(quick), last = min(2.1 + 0.6 * r6, (life + 2.2 - from) * pace), z_ = r1 * 7.0 + r6, fall = h1(z + 9.0) < (red > 0.5 ? 0.62 : 0.28) ? max(t - from, 0.0) * pace : 0.0; if (fall > last) return;
    float loose = 1.0 - exp(-1.6 * fall * fall), run = fall - (1.0 - exp(-2.5 * fall)) * 0.4, way = 2.3 + 1.0 * r2, ph = way * fall + z_ * TAU, sway = sin(time * 1.3 + z);
    float roll = mix(1.1 * (r5 - 0.5) + 0.10 * sway, r4 > 0.68 ? 3.4 * run : 0.95 * sin(ph + 0.6), loose), pitch = mix(-0.15 + 0.75 * r1, 0.25 + 0.60 * cos(ph + 0.3), loose), spin = 0.05 * sway + loose * (0.55 * cos(ph) + (r2 - 0.5) * 1.3 * run);
    vec2 drift = vec2(mix(-6.0, 24.0, h1(z + 10.0)) * run + mix(9.0, 20.0, r5) * loose * sin(ph), (mix(20.0, 38.0, r3) + 30.0 * h1(z + 11.0)) * run - 4.0 * loose * cos(2.0 * ph)) * mix(1.0, size, 0.5);      // each at its own pace, or the shape of the twig would sink as one
    float c1 = cos(roll), s1 = sin(roll), c2 = cos(pitch), s2 = sin(pitch); mat3 R = mat3(1.0, 0.0, 0.0, 0.0, c2, s2, 0.0, -s2, c2) * mat3(c1, 0.0, -s1, 0.0, 1.0, 0.0, s1, 0.0, c1);
    vec3 P = R * vec3(x * wide * H * cos(fold), L * sin(bow * y) / bow, abs(x) * wide * H * sin(fold) - L * (1.0 - cos(bow * y)) / bow), C = R * vec3(0.0, L * sin(bow * 0.62) / bow, -L * (1.0 - cos(bow * 0.62)) / bow);
    vec2 up = turned(dir, spin), right = vec2(-up.y, up.x), at = foot + vec2(-dir.y, dir.x) * C.x + dir * C.y + drift; P.xy *= 1.0 + 0.12 * P.z / H; vec2 p = at + right * (P.x - C.x) + up * (P.y - C.y);
    float th = bow * y; vec3 lamp = normalize(vec3(dot(vec2(-0.50, -0.62), right), dot(vec2(-0.50, -0.62), up), 0.60)), nl = R * vec3(sin(fold) * cos(th), cos(fold) * sin(th), cos(fold) * cos(th)), nr = R * vec3(-sin(fold) * cos(th), cos(fold) * sin(th), cos(fold) * cos(th));
    q = vec4((cell + clamp(mix(low.x, top.x, y) + x * wide * (r0 * 20.0 - floor(r0 * 20.0) < 0.5 ? -1.0 : 1.0), 0.01, 0.99)) * 0.25, mix(low.y, top.y, y), -3.0, smoothstep(0.0, 0.3, there) * smoothstep(last, last * 0.86, fall)); h = vec4(0.5 + 0.5 * dot(nl, lamp) * sign(nl.z) - 0.10 * (3.0 - part), 0.5 + 0.5 * dot(nr, lamp) * sign(nr.z) - 0.10 * (3.0 - part), x, fall > 0.0 ? smoothstep(0.62, 1.0, fall / last) : smoothstep(0.74 + 0.05 * r1, 0.98, t / life));
    float all_ = cell > 1.5 && cell < 2.5 ? 0.30 : 1.0;      // the ginkgo turns golden as a whole
    more = vec4(r2 * all_, red > 0.5 ? clamp(t / (0.7 * life), 0.0, 1.0) * all_ : ease, step(nl.z + nr.z, 0.0), red); gl_Position = qt_Matrix * vec4(p, 0.0, 1.0);
}
// a grain of the frost: it lay somewhere between this knot and the one before, and falls when the wood under it goes
void rime_(float i, float j, float k, float y) {
    float z = s + 200.0 + 6.0 * j, f = h1(z), r1 = h1(z + 1.0), r2 = h1(z + 2.0), r3 = h1(z + 3.0), r4 = h1(z + 4.0); if (h1(z + 5.0) * 1.6 > many) return;
    vec4 b = i < 62.5 ? A(int(i + 1.5)) : vec4(0.0); vec2 c, n = o; float L = distance(a.xy, b.xy), far, born;
    if (b.z > 0.5 && a.w - b.w - L < 500.0) { vec2 e = normalize(B(int(i + 1.5)).xy); float f2 = f * f, f3 = f2 * f; c = (2.0 * f3 - 3.0 * f2 + 1.0) * b.xy + (3.0 * f2 - 2.0 * f3) * a.xy + L * ((f3 - 2.0 * f2 + f) * e + (f3 - f2) * d); n = normalize(mix(vec2(-e.y, e.x), o, f)); far = mix(b.w, a.w, f); born = mix(b.z, a.z, f); }
    else { far = a.w - 14.0 * size * f; c = a.xy + d * (far - a.w); born = a.z; }
    float x = time - born - life * (0.73 + 0.20 * r1), last = 0.9 + 1.2 * r2 * r2, p = x / last; if (x < 0.0 || p > 1.0) return; float star = step(0.92, r3), glim = pow(0.5 + 0.5 * sin(time * (3.0 + 6.0 * r4) + r2 * 40.0), 3.0);
    c += n * (bend(far, grown) + thick(far, grown) * r4 * sign(dot(n, vec2(-0.62, -0.78)))) + vec2(5.0 * x + 4.0 * sin(x * (1.2 + r2) + f * 9.0) * min(x, 1.0), mix(11.0, 34.0, r3) * (x - (1.0 - exp(-2.2 * x)) / 2.2));
    q = vec4(k * 2.0 - 1.0, y * 2.0 - 1.0, star > 0.5 ? -5.0 : -1.0, smoothstep(0.0, 0.12, p) * pow(1.0 - p, 1.2) * (0.40 + 0.80 * glim)); h.x = 1.0; gl_Position = qt_Matrix * vec4(c + q.xy * size * mix(2.0 + 2.8 * r4 * r4, 6.0 + 5.0 * r2, star), 0.0, 1.0);
}
