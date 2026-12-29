#version 440
// trail-petal.vert - petals the pointer shakes loose (overlays/trails/Blossom.qml). Each is a small bent sheet that swings, tilts with its swing and turns, one in three tumbles;
// everything follows from when it was born. a: x, y, when, seed. b: the way it was going, half its length, how long it lives
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 on_;        // across -1..1, base 0 .. tip 1, how far it has dissolved, seed
layout(location = 1) out vec4 n;          // which way it faces, how much of it
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
const float TAU = 6.2831853;
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
vec4 A(int i) { int m = i / 4, c = i - 4 * m; return (m < 4 ? (m < 2 ? (m < 1 ? a0[c] : a1[c]) : (m < 3 ? a2[c] : a3[c])) : (m < 6 ? (m < 5 ? a4[c] : a5[c]) : (m < 7 ? a6[c] : a7[c]))); }
vec4 B(int i) { int m = i / 4, c = i - 4 * m; return (m < 4 ? (m < 2 ? (m < 1 ? b0[c] : b1[c]) : (m < 3 ? b2[c] : b3[c])) : (m < 6 ? (m < 5 ? b4[c] : b5[c]) : (m < 7 ? b6[c] : b7[c]))); }
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), i = floor((col_ + 0.5) / 9.0), k = col_ - 9.0 * i, y = qt_MultiTexCoord0.y; if (k > 7.5) { i += 1.0; k = 0.0; y = 0.0; } else if (k > 6.5) { k = 6.0; y = 0.0; }      // seven columns are a petal, two lead to the next one
    on_ = vec4(0.0); n = vec4(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0); if (i > 31.5) return; vec4 a = A(int(i + 0.5)), b = B(int(i + 0.5)); float t = time - a.z; if (a.z < 0.5 || t < 0.0 || t > b.w) return;
    float s = a.w * 91.7, r0 = h1(s), r1 = h1(s + 1.0), r2 = h1(s + 2.0), r3 = h1(s + 3.0), r4 = h1(s + 4.0), r5 = h1(s + 5.0), w = 2.5 + 1.9 * r0, ph = w * t + r1 * TAU, soft = 1.0 - exp(-t * 1.5);
    vec2 c = a.xy + b.xy * 0.42 * (1.0 - exp(-t / 0.42)) + vec2(mix(9.0, 21.0, r2) * soft * sin(ph) + 8.0 * t, mix(30.0, 52.0, r3) * (t - (1.0 - exp(-1.8 * t)) / 1.8) - 4.5 * soft * cos(2.0 * ph));
    float roll = r4 > 0.66 ? (2.0 + 2.2 * r0) * t + r1 * TAU : 0.95 * sin(ph + 0.6), tilt = 0.25 + 0.60 * cos(ph + 0.3), spin = r5 * TAU + (r2 - 0.5) * 1.5 * t + 0.42 * sin(ph), g = (r3 - 0.5) * 0.7;
    float u = k / 3.0 - 1.0, v = y - 0.5; vec3 P = vec3(0.80 * u, 2.0 * v, 0.34 * u * u + 0.60 * v * v + g * u * v - 0.15), N = normalize(vec3(-(0.68 * u + g * v) / 0.80, -(1.20 * v + g * u) / 2.0, 1.0));
    float c1 = cos(roll), s1 = sin(roll), c2 = cos(tilt), s2 = sin(tilt), c3 = cos(spin), s3 = sin(spin); mat3 R = mat3(c3, s3, 0.0, -s3, c3, 0.0, 0.0, 0.0, 1.0) * mat3(1.0, 0.0, 0.0, 0.0, c2, s2, 0.0, -s2, c2) * mat3(c1, 0.0, -s1, 0.0, 1.0, 0.0, s1, 0.0, c1);
    P = R * P; N = R * N; on_ = vec4(u, y, smoothstep(0.66, 1.0, t / b.w), a.w); n = vec4(N, smoothstep(0.0, 0.12, t)); gl_Position = qt_Matrix * vec4(c + P.xy * (1.0 + 0.14 * P.z) * b.z * mix(0.35, 1.0, smoothstep(0.0, 0.40, t)), 0.0, 1.0);
}
