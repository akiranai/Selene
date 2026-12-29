#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-dust.vert - star dust the pointer leaves behind (overlays/trails/Puffs.qml). Every grain is a small square of a GridMesh and knows from its puff where and when
// it was born; nothing else is remembered.
// Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 q;          // -1..1 in the square
layout(location = 1) out vec3 how;        // how much of it, colour, 1 a star with rays
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float each;        // grains of one puff
    float life;        // seconds, the longest
    float fall;        // px a second, downwards
    float spread;      // px
    float size;
    float ground;      // how much of what lies behind it a grain covers. From 1 on its glow has the clear colour of the palette, and is seen on white too
    float down;        // 1: it only goes down from where it was born, 0: to all sides
    mat4  a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11;      // 48 puffs: x, y, when, seed (below 0: it does not follow the one before)
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
const float TAU = 6.2831853;
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
vec4 puff(int i) {
    int m = i / 4, c = i - 4 * m; if (m < 6) { if (m < 3) { if (m == 0) return a0[c]; return m == 1 ? a1[c] : a2[c]; } if (m == 3) return a3[c]; return m == 4 ? a4[c] : a5[c]; }
    if (m < 9) { if (m == 6) return a6[c]; return m == 7 ? a7[c] : a8[c]; } if (m == 9) return a9[c]; return m == 10 ? a10[c] : a11[c];
}
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), m = floor(col_ / 4.0), k = col_ - 4.0 * m, y = qt_MultiTexCoord0.y;
    if (k > 2.5) { m += 1.0; k = 0.0; y = 0.0; } else if (k > 1.5) { k = 1.0; y = 0.0; }       // between two squares: lines without width
    q = vec2(k, y) * 2.0 - 1.0; how = vec3(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0); float i = floor((m + 0.5) / each), g = m - i * each; if (i > 47.5) return;
    vec4 a = puff(int(i + 0.5)); if (a.z < 0.5) return; float id = abs(a.w) * 37.0 + g * 1.37, r0 = h1(id), r1 = h1(id + 1.0), r2 = h1(id + 2.0), r3 = h1(id + 3.0), r4 = h1(id + 4.0);
    if (a.w > 0.0 && i < 46.5) { vec4 b = puff(int(i + 1.5)); if (b.z > 0.5) a.xyz = mix(a.xyz, b.xyz, r0); }      // spread over the way between two puffs
    float age = time - a.z, last = life * (0.30 + 0.70 * r1 * r1), t = age / last; if (age < 0.0 || t >= 1.0) return;
    float big = step(0.93, r2), ang = r3 * TAU, out_ = spread * (0.12 + 0.88 * r4 * r4) * (1.0 - exp(-age * 1.9)); vec2 c = a.xy + vec2(cos(ang), mix(sin(ang), abs(sin(ang)), down)) * out_;
    c += vec2(5.0 * sin(age * (1.0 + r1) + r3 * 9.0) * min(age, 1.0), fall * age * (0.4 + r0) * (1.0 - exp(-age * mix(1.2, 4.0, down))) + 3.0 * sin(age * 1.7 + r4 * 9.0) * min(age, 1.0));
    float glim = pow(0.5 + 0.5 * sin(time * (3.0 + 7.0 * r4) + r0 * 40.0), 3.0), on = smoothstep(0.0, 0.10, t) * pow(1.0 - t, 1.2) * mix(0.30 + 0.90 * glim, 0.55 + 0.6 * glim, big);
    float half_ = size * mix(2.6 + 3.4 * r1 * r1 * r1 + 1.6 * r2, 8.0 + 9.0 * r1, big) * (0.7 + 0.5 * on); how = vec3(on, r3, big); gl_Position = qt_Matrix * vec4(c + q * half_, 0.0, 1.0);
}
