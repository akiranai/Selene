#version 440
// trail-petal.vert - what the pointer shakes loose (overlays/trails/Falling.qml): petals, whole blossoms, leaves, snow. Each is a small bent sheet that swings, tilts with its swing
// and turns, every kind in its own way; everything follows from when it was born. a: x, y, when, seed and before the point its kind. b: the way it was going, half its length, how long it lives
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 on_;        // where on the sheet (a petal: across -1..1, base 0 .. tip 1), how far it has dissolved, seed and kind
layout(location = 1) out vec4 n;          // a petal: which way it faces. The others: where the light is, seen from the sheet. w: how much of it
layout(location = 2) out vec4 eye;        // where the eye is, seen from the sheet; how much the sheet is bent
layout(location = 3) out vec4 dice;       // three chances of its own; how much a leaf is twisted, how far a blossom has come apart
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float unit;        // the size of the trail
    vec2  blown;       // px the air has gone since the last piece was let go
    vec2  breath;      // px a second it goes now
    float stir;        // 0 an even wind that takes all alike, 1 a real one: a large piece more than a small one, and each a little late
    float own;         // 1: colours of one's own
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11; mat4 a12; mat4 a13; mat4 a14; mat4 a15;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11; mat4 b12; mat4 b13; mat4 b14; mat4 b15;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm; vec4 gold;
};
const float TAU = 6.2831853;
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
vec4 A(int i) { int m = i / 4, c = i - 4 * m; return (m < 8 ? (m < 4 ? (m < 2 ? (m < 1 ? a0[c] : a1[c]) : (m < 3 ? a2[c] : a3[c])) : (m < 6 ? (m < 5 ? a4[c] : a5[c]) : (m < 7 ? a6[c] : a7[c]))) : (m < 12 ? (m < 10 ? (m < 9 ? a8[c] : a9[c]) : (m < 11 ? a10[c] : a11[c])) : (m < 14 ? (m < 13 ? a12[c] : a13[c]) : (m < 15 ? a14[c] : a15[c])))); }
vec4 B(int i) { int m = i / 4, c = i - 4 * m; return (m < 8 ? (m < 4 ? (m < 2 ? (m < 1 ? b0[c] : b1[c]) : (m < 3 ? b2[c] : b3[c])) : (m < 6 ? (m < 5 ? b4[c] : b5[c]) : (m < 7 ? b6[c] : b7[c]))) : (m < 12 ? (m < 10 ? (m < 9 ? b8[c] : b9[c]) : (m < 11 ? b10[c] : b11[c])) : (m < 14 ? (m < 13 ? b12[c] : b13[c]) : (m < 15 ? b14[c] : b15[c])))); }
mat3 stand(float spin, float tilt, float roll) { float c1 = cos(roll), s1 = sin(roll), c2 = cos(tilt), s2 = sin(tilt), c3 = cos(spin), s3 = sin(spin); return mat3(c3, s3, 0.0, -s3, c3, 0.0, 0.0, 0.0, 1.0) * mat3(1.0, 0.0, 0.0, 0.0, c2, s2, 0.0, -s2, c2) * mat3(c1, 0.0, -s1, 0.0, 1.0, 0.0, s1, 0.0, c1); }
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), i = floor((col_ + 0.5) / 9.0), k = col_ - 9.0 * i, y = qt_MultiTexCoord0.y; if (k > 7.5) { i += 1.0; k = 0.0; y = 0.0; } else if (k > 6.5) { k = 6.0; y = 0.0; }      // seven columns are a piece, two lead to the next one
    on_ = n = eye = dice = vec4(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0); if (i > 63.5) return; vec4 a = A(int(i + 0.5)), b = B(int(i + 0.5)); float t = time - a.z; if (a.z < 0.5 || t < 0.0 || t > b.w) return;
    float kind = floor(a.w), s = fract(a.w) * 91.7, r0 = h1(s), r1 = h1(s + 1.0), r2 = h1(s + 2.0), r3 = h1(s + 3.0), r4 = h1(s + 4.0), r5 = h1(s + 5.0), soft = 1.0 - exp(-t * 1.5), sunk = t - (1.0 - exp(-1.8 * t)) / 1.8;
    float big = clamp((b.z / unit - 5.0) / 6.0, 0.0, 1.0), late = stir * mix(0.30, 0.65, big), u = k / 3.0 - 1.0, v = y - 0.5; vec2 c = a.xy + b.xy * 0.42 * (1.0 - exp(-t / 0.42)) + (1.0 + stir * (0.44 * big - 0.22)) * (blown - breath * late * (1.0 - exp(-t / max(late, 0.01)))); vec3 P; mat3 R;
    if (kind < 0.5) {               // a petal swings, one in three tumbles
        float w = 2.5 + 1.9 * r0, ph = w * t + r1 * TAU, g = (r3 - 0.5) * 0.7; c += vec2(mix(9.0, 21.0, r2) * soft * sin(ph), mix(30.0, 52.0, r3) * sunk - 4.5 * soft * cos(2.0 * ph));
        R = stand(r5 * TAU + (r2 - 0.5) * 1.5 * t + 0.42 * sin(ph), 0.25 + 0.60 * cos(ph + 0.3), r4 > 0.66 ? (2.0 + 2.2 * r0) * t + r1 * TAU : 0.95 * sin(ph + 0.6)); P = vec3(0.80 * u, 2.0 * v, 0.34 * u * u + 0.60 * v * v + g * u * v - 0.15); on_.xy = vec2(u, y); n.xyz = R * normalize(vec3(-(0.68 * u + g * v) / 0.80, -(1.20 * v + g * u) / 2.0, 1.0));
    } else {
        vec2 q = vec2(u, 2.0 * v); float turn = 0.0, bent = 0.0, g = 0.0;
        if (kind < 1.5) {           // a blossom is a small parachute: its heart hangs down, it rocks and turns slowly about itself, and at the end it comes apart
            g = smoothstep(0.36, 0.84, t / b.w);
            float ph = (1.5 + 0.9 * r0) * t + r1 * TAU; c += vec2(mix(7.0, 15.0, r2) * soft * sin(ph), mix(40.0, 60.0, r3) * sunk - 2.0 * soft * cos(2.0 * ph)); q *= 1.5; bent = 0.32 + 0.04 * sin(ph * 1.3); P = vec3(q, bent * dot(q, q) - 0.2);
            turn = r5 * TAU + (r4 < 0.5 ? -1.0 : 1.0) * (0.45 + 0.60 * r0) * t; R = stand((r5 - 0.5) * 1.1 - 0.20 * sin(ph + 0.5) + 0.40 * stir * clamp(breath.x / 110.0, -1.0, 1.0), mix(0.26, 0.78, r3) + 0.14 * cos(ph + 0.4), 0.24 * sin(ph - 0.6));
        } else if (kind > 3.5 && kind < 4.5) {      // snow drifts and hardly turns
            float ph = (0.8 + 0.6 * r0) * t + r1 * TAU; c += vec2(mix(6.0, 15.0, r2) * soft * sin(ph) + 3.0 * soft * sin(2.3 * ph + r4 * TAU), mix(15.0, 27.0, r3) * sunk); q *= 1.3; P = vec3(q, 0.0); turn = r5 * TAU + (r4 - 0.5) * 0.30 * t; R = stand(0.0, 0.42 * sin(ph + r3 * TAU), 0.42 * cos(0.8 * ph + r2 * TAU));
        } else {                    // a leaf glides far from side to side, slows at each end and leans into the way back
            float ph = (1.75 + 0.75 * r0) * t + r1 * TAU, far = mix(17.0, 36.0, r2) * soft; c += vec2(far * sin(ph), mix(34.0, 52.0, r3) * sunk + 0.20 * far * cos(2.0 * ph)); bent = (kind > 4.5 ? 0.42 : 0.24) + 0.05 * sin(ph * 2.0 + 1.0); g = (r3 - 0.5) * 0.5;
            P = vec3(1.12 * q, bent * q.x * q.x + 0.6 * bent * q.y * q.y + g * q.x * q.y - 0.12); R = stand(r5 * TAU + (r4 - 0.5) * 1.1 * t + 0.50 * cos(ph + 0.2), 0.30 + 0.55 * sin(ph + 0.9 + r4), 0.75 * cos(ph + 0.3));
        }
        float ct = cos(turn), st = sin(turn); mat3 M = R * mat3(ct, -st, 0.0, st, ct, 0.0, 0.0, 0.0, 1.0);      // from the drawing on the sheet to the screen
        on_.xy = vec2(ct * q.x - st * q.y, st * q.x + ct * q.y); n.xyz = normalize(vec3(-0.50, -0.62, 0.60)) * M; eye = vec4(vec3(0.0, 0.0, 1.0) * M, bent); dice = vec4(h1(s + 6.0), h1(s + 7.0), h1(s + 8.0), g);
    }
    P = R * P; on_.zw = vec2(smoothstep(kind < 0.5 ? 0.66 : 0.56, 1.0, t / b.w), a.w); n.w = smoothstep(0.0, 0.12, t); gl_Position = qt_Matrix * vec4(c + P.xy * (1.0 + 0.14 * P.z) * b.z * mix(0.35, 1.0, smoothstep(0.0, 0.40, t)), 0.0, 1.0);
}
