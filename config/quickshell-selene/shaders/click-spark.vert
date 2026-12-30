#version 440
// click-spark.vert - points of light (overlays/trails/Sparks.qml). A click sends up a breath of star dust: it slows down in the air, sways, and sinks glittering. In summer some come off the shaken
// pointer: they glow like fireflies and drift up a little before they sink. 48 throws, a: x, y, when, seed (and 1: only half as many); b: the way it was going, half its thickness, seconds
// Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 q;          // px from its middle, and the way it went in the last moment
layout(location = 1) out vec4 how;        // how much of it, half its thickness, how it glints, colour
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float each;        // points of one throw
    float up;          // px a second they are thrown with, at most
    float late;        // seconds: they do not all leave at once
    float glow;        // 0 star dust, 1 fireflies
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11;
    vec4  middle; vec4 light; vec4 low; vec4 high; vec4 warm; vec4 gold; vec4 other;
};
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
vec4 A(int i) { int m = i / 4, c = i - 4 * m; return (m < 6 ? (m < 3 ? (m < 1 ? a0[c] : (m < 2 ? a1[c] : a2[c])) : (m < 4 ? a3[c] : (m < 5 ? a4[c] : a5[c]))) : (m < 9 ? (m < 7 ? a6[c] : (m < 8 ? a7[c] : a8[c])) : (m < 10 ? a9[c] : (m < 11 ? a10[c] : a11[c])))); }
vec4 B(int i) { int m = i / 4, c = i - 4 * m; return (m < 6 ? (m < 3 ? (m < 1 ? b0[c] : (m < 2 ? b1[c] : b2[c])) : (m < 4 ? b3[c] : (m < 5 ? b4[c] : b5[c]))) : (m < 9 ? (m < 7 ? b6[c] : (m < 8 ? b7[c] : b8[c])) : (m < 10 ? b9[c] : (m < 11 ? b10[c] : b11[c])))); }
// how far it has come after so many seconds: v the way it was thrown, air how soon the air stops it, sink px a second in the end, sway px from side to side, r its own ways
vec2 gone(float t, vec2 v, float air, float sink, float sway, vec3 r) {
    t = max(t, 0.0); vec2 far = v * air * (1.0 - exp(-t / air)); sway *= 1.0 - exp(-1.6 * t);
    return far + vec2(sway * sin(t * (1.7 + 1.5 * r.x) + 6.283 * r.y + 0.035 * far.y), sink * (t - (1.0 - exp(-1.8 * t)) / 1.8) + 0.3 * sway * cos(2.1 * t + 6.283 * r.z) * min(t, 1.0));
}
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), m = floor(col_ / 4.0), k = col_ - 4.0 * m, y = qt_MultiTexCoord0.y; if (k > 2.5) { m += 1.0; k = 0.0; y = 0.0; } else if (k > 1.5) { k = 1.0; y = 0.0; }      // between two squares: lines without width
    q = how = vec4(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0); float i = floor((m + 0.5) / each), j = m - i * each; if (i > 47.5) return; vec4 a = A(int(i + 0.5)), b = B(int(i + 0.5)); if (a.z < 0.5 || a.w > 1.0 && j > 0.45 * each) return;
    float s = fract(a.w) * 91.7 + j * 1.37, r0 = h1(s), r1 = h1(s + 1.0), r2 = h1(s + 2.0), r3 = h1(s + 3.0), r4 = h1(s + 4.0), r5 = h1(s + 5.0), r6 = h1(s + 6.0), r7 = h1(s + 7.0), r8 = h1(s + 8.0), star = step(0.84, h1(s + 9.0)) * (1.0 - glow);      // one in six is a star, the rest is fine dust
    float t = time - a.z - late * r5, last = b.w * mix(0.55, 1.0, r1), x = t / last; if (t < 0.0 || x > 1.0) return;
    float an = (r3 + r8 - 1.0) * (1.19 - 0.57 * r4), air = mix(0.22 + 0.20 * r0, 0.55, glow), sink = mix(15.0 + 44.0 * r0, 16.0 + 14.0 * r0, glow), sway = mix(3.0 + 9.0 * r1, 9.0, glow); vec2 v = b.xy + vec2(sin(an), -cos(an)) * up * mix(0.2, 1.0, r4);
    vec2 p = gone(t, v, air, sink, sway, vec3(r7, r3, r1)), w = (p - gone(t - 0.018, v, air, sink, sway, vec3(r7, r3, r1))) * (1.0 - glow);
    float beat = 0.5 + 0.5 * sin(t * mix(4.0 + 4.0 * r7, 2.0 + 1.4 * r7, glow) + 40.0 * r0), glint = beat * beat; glint *= glint * glint * star * smoothstep(0.15, 0.45, t);
    float on = mix(smoothstep(0.0, 0.07, x) * (1.0 - smoothstep(0.30, 1.0, x)) * mix(0.30 + 0.70 * beat * beat * beat, 0.55 + 0.55 * beat, star), smoothstep(0.0, 0.12, x) * (1.0 - smoothstep(0.45, 1.0, x)) * (0.5 + 0.7 * beat * beat), glow);
    float size = b.z * mix(mix(0.55 + 0.45 * r2, 1.25 + 0.5 * r2 + 0.35 * glint, star), 0.8 + 1.1 * r2 * r2, glow), r = size * mix(9.0, 20.0, glow) + 0.5 * length(w);
    q = vec4((vec2(k, y) * 2.0 - 1.0) * r, w); how = vec4(min(on, 1.0), size, glint, r6); gl_Position = qt_Matrix * vec4(a.xy + p - 0.5 * w + q.xy, 0.0, 1.0);
}
