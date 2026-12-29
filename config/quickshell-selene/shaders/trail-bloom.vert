#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-bloom.vert - side twigs, blossoms, falling petals of the twig of trail-twig.vert. 48 knots, a: x, y, when, how far along; b: the way it grew there, seed, side
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 q;          // -1..1 in the square (a side twig: px across, tone), row of the picture (-1 dust, -2 wood), how much of it
layout(location = 1) out vec4 h;          // step of opening, light in its heart, half its thickness, how far it has dissolved
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float part;        // 0 the side twigs, 1 blossoms, petals and gold dust
    float life;        // seconds
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
#include "trail-twig.glsl"
const float TAU = 6.2831853;
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
vec4 A(int i) { int m = i / 4, c = i - 4 * m; return (m < 6 ? (m < 3 ? (m < 1 ? a0[c] : (m < 2 ? a1[c] : a2[c])) : (m < 4 ? a3[c] : (m < 5 ? a4[c] : a5[c]))) : (m < 9 ? (m < 7 ? a6[c] : (m < 8 ? a7[c] : a8[c])) : (m < 10 ? a9[c] : (m < 11 ? a10[c] : a11[c])))); }
vec4 B(int i) { int m = i / 4, c = i - 4 * m; return (m < 6 ? (m < 3 ? (m < 1 ? b0[c] : (m < 2 ? b1[c] : b2[c])) : (m < 4 ? b3[c] : (m < 5 ? b4[c] : b5[c]))) : (m < 9 ? (m < 7 ? b6[c] : (m < 8 ? b7[c] : b8[c])) : (m < 10 ? b9[c] : (m < 11 ? b10[c] : b11[c])))); }
vec2 turned(vec2 d, float a) { float c = cos(a), s = sin(a); return vec2(c * d.x - s * d.y, s * d.x + c * d.y); }
void main() {
    float each = part < 0.5 ? 7.0 : 9.0, col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), m = floor(col_ / 4.0), k = col_ - 4.0 * m, y = qt_MultiTexCoord0.y; if (k > 2.5) { m += 1.0; k = 0.0; y = 0.0; } else if (k > 1.5) { k = 1.0; y = 0.0; }
    q = vec4(0.0); h = vec4(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0); float i = floor((m + 0.5) / each), j = m - i * each; if (i > 47.5) return; vec4 a = A(int(i + 0.5)), b = B(int(i + 0.5)); float t = time - a.z; if (a.z < 0.5 || t < 0.0 || t > life + 2.2) return;
    float s = b.z * 61.3, r0 = h1(s), r1 = h1(s + 1.0), r2 = h1(s + 2.0), r3 = h1(s + 3.0), r4 = h1(s + 4.0), r5 = h1(s + 5.0), g = smoothstep(0.10, 1.05, t), len = mix(11.0, 31.0, r0 * r0), end = smoothstep(0.72, 1.0, t / life);
    vec2 d = b.xy, o = vec2(-d.y, d.x), p0 = a.xy + o * bend(a.w, t), d0 = turned(d, b.w * mix(0.65, 1.15, r1)), d1 = turned(d0, -b.w * mix(0.3, 0.9, r2)) + vec2(0.0, -0.22), p1 = p0 + d0 * len * 0.55, p2 = p1 + normalize(d1) * len * 0.5;
    if (part < 0.5) {                                       // seven pieces of a bent side twig
        float u0 = g * j / 7.0, u1 = g * (j + 1.0) / 7.0, u = mix(u0, u1, k); vec2 p = mix(mix(p0, p1, u), mix(p1, p2, u), u), e = normalize(mix(p1 - p0, p2 - p1, u)); float w = (mix(1.45, 0.55, u) + 0.95 * exp(-u * 9.0)) * mix(0.5, 1.0, g), v = (y * 2.0 - 1.0) * (w + 1.0); vec2 n = vec2(-e.y, e.x);
        q = vec4(v, dot(n, normalize(vec2(-0.62, -0.78))), -2.0, g > 0.01 ? 1.0 : 0.0); h = vec4(a.w + 20.0 * u, 0.0, w, end * 1.32); gl_Position = qt_Matrix * vec4(p + n * v, 0.0, 1.0); return;
    }
    vec2 c = vec2(0.0), tip = mix(mix(p0, p1, g), mix(p1, p2, g), g), dir = normalize(mix(p1 - p0, p2 - p1, g)); float half_ = 0.0, turn = 0.0, late = 0.50 + 0.55 * r3, open_ = smoothstep(0.0, 0.85, t - late); q = vec4(k * 2.0 - 1.0, y * 2.0 - 1.0, 0.0, 1.0);
    if (j < 2.5) {                                          // at its tip, at the knot, half way along it
        float size = 0.0; if (j < 0.5) { c = tip; size = mix(9.0, 12.5, r4); } else if (j < 1.5) { if (r5 < 0.45) return; c = p0 - o * b.w * 1.5; dir = turned(d, -b.w * mix(1.0, 1.7, r2)); size = mix(7.5, 11.0, r2); open_ = smoothstep(0.0, 0.85, t - late - 0.18); }
        else { if (len < 19.0) return; float u = 0.55 * g; c = mix(mix(p0, p1, u), mix(p1, p2, u), u); dir = turned(d0, -b.w * 1.1); size = 6.5; open_ = 0.42 * smoothstep(0.0, 0.8, t - late + 0.1); c += dir * 2.0; }
        float row = floor(3.99 * h1(s + 11.0 + j)), up = smoothstep(0.22, 0.60, t); turn = atan(dir.x, -dir.y); if (row < 1.5) turn *= 1.0 - 0.55 * open_; turn += 0.05 * sin(time * 1.3 + s); half_ = size * up * (1.0 + 0.10 * sin(3.1416 * clamp((t - late) / 0.9, 0.0, 1.0)));
        c += dir * half_ * 0.22; q.z = row; q.w = up; h = vec4(open_ * 7.0, 0.35 * open_ + 0.8 * sin(3.1416 * clamp((t - late) / 1.1, 0.0, 1.0)) * open_, 0.0, smoothstep(0.74 + 0.05 * r1, 0.98, t / life));
    } else if (j < 4.5) {                                   // two petals fall when it goes
        float r = h1(s + 20.0 + j), x = t - life * (0.70 + 0.12 * r), last = 1.5 + 0.7 * r; if (x < 0.0 || x > last) return; if (j > 3.5 && r5 > 0.6) return;
        c = tip + vec2(7.0 * x + 7.0 * sin(x * 3.0 + r * TAU) * min(x, 1.0), 8.0 * x + 13.0 * x * x - 2.5 * cos(x * 6.0 + r * TAU) * min(x, 1.0)); turn = r * TAU + x * (r - 0.5) * 4.0; half_ = 9.5; q.z = 4.0; q.w = smoothstep(0.0, 0.1, x) * smoothstep(last, last * 0.6, x); h = vec4(mod(x * (3.0 + 2.0 * r) + r * 8.0, 8.0), 0.0, 0.0, 0.0);
    } else {                                                // gold dust as it opens
        float r = h1(s + 30.0 + j), rr = h1(s + 40.0 + j), x = (t - late - 0.15 - 0.3 * rr) / (0.9 + 0.8 * r); if (x < 0.0 || x > 1.0) return; float an = rr * TAU; c = tip + vec2(cos(an), sin(an)) * (6.0 + 13.0 * r) * (1.0 - exp(-3.0 * x)) + vec2(0.0, -9.0 * x * x); half_ = 4.0 + 3.0 * r; q.z = -1.0; q.w = (1.0 - x) * (1.0 - x) * smoothstep(0.0, 0.1, x);
    }
    vec2 e = turned(q.xy, turn); gl_Position = qt_Matrix * vec4(c + e * half_, 0.0, 1.0);
}
