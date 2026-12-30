#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-veil.vert - northern light made of single rays (overlays/trails/Veil.qml). A ray is three columns of the mesh: left edge, middle, right edge.
// Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 at_;        // 1 in the middle of the ray and 0 at its edges, 0 hem .. 1 top, how high its light reaches, how much of it
layout(location = 1) out vec3 more;       // -1 far behind .. 1 in front, how soft its lower end is (part of its height), 0 seen from the edge .. 1 from the front
layout(location = 2) out vec3 hair;       // how far along the way: the same for every ray that covers a pixel, so fine lines stay fine. How much one sees of the fine and of the finest ones
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float drift;       // the clock of what glimmers in it
    float count;       // points of the hem
    float cols;        // columns of the mesh
    float unit;        // its size
    float tall;        // how high it stands, 1 = as it was made
    float life;        // seconds until a piece of it has gone out
    float quick;       // how much faster than usual it grows
    float reach;       // how much higher than usual its lower colour reaches, part of the height
    mat4 p0; mat4 p1; mat4 p2; mat4 p3; mat4 p4; mat4 p5; mat4 p6; mat4 p7;
    mat4 p8; mat4 p9; mat4 p10; mat4 p11; mat4 p12; mat4 p13; mat4 p14; mat4 p15;
    mat4 p16; mat4 p17; mat4 p18; mat4 p19; mat4 p20; mat4 p21; mat4 p22; mat4 p23;
    mat4 p24; mat4 p25; mat4 p26; mat4 p27; mat4 p28; mat4 p29; mat4 p30; mat4 p31;
    mat4 q0; mat4 q1; mat4 q2; mat4 q3; mat4 q4; mat4 q5; mat4 q6; mat4 q7;
    mat4 q8; mat4 q9; mat4 q10; mat4 q11; mat4 q12; mat4 q13; mat4 q14; mat4 q15;
    mat4 q16; mat4 q17; mat4 q18; mat4 q19; mat4 q20; mat4 q21; mat4 q22; mat4 q23;
    mat4 q24; mat4 q25; mat4 q26; mat4 q27; mat4 q28; mat4 q29; mat4 q30; mat4 q31;
    vec4  low; vec4 high; vec4 fresh; vec4 rose; vec4 clear;
};
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
// the points, newest first. hem: x, y, when, how far along the way (px of size 1 on the floor); top: x, y seen from the hem, how bright, how far in front
vec4 hem(int i) { int m = i / 4, c = i - 4 * m; if (m < 16) { if (m < 8) { if (m < 4) { if (m < 2) { return m == 0 ? p0[c] : p1[c]; } return m == 2 ? p2[c] : p3[c]; } if (m < 6) { return m == 4 ? p4[c] : p5[c]; } return m == 6 ? p6[c] : p7[c]; } if (m < 12) { if (m < 10) { return m == 8 ? p8[c] : p9[c]; } return m == 10 ? p10[c] : p11[c]; } if (m < 14) { return m == 12 ? p12[c] : p13[c]; } return m == 14 ? p14[c] : p15[c]; } if (m < 24) { if (m < 20) { if (m < 18) { return m == 16 ? p16[c] : p17[c]; } return m == 18 ? p18[c] : p19[c]; } if (m < 22) { return m == 20 ? p20[c] : p21[c]; } return m == 22 ? p22[c] : p23[c]; } if (m < 28) { if (m < 26) { return m == 24 ? p24[c] : p25[c]; } return m == 26 ? p26[c] : p27[c]; } if (m < 30) { return m == 28 ? p28[c] : p29[c]; } return m == 30 ? p30[c] : p31[c]; }
vec4 top(int i) { int m = i / 4, c = i - 4 * m; if (m < 16) { if (m < 8) { if (m < 4) { if (m < 2) { return m == 0 ? q0[c] : q1[c]; } return m == 2 ? q2[c] : q3[c]; } if (m < 6) { return m == 4 ? q4[c] : q5[c]; } return m == 6 ? q6[c] : q7[c]; } if (m < 12) { if (m < 10) { return m == 8 ? q8[c] : q9[c]; } return m == 10 ? q10[c] : q11[c]; } if (m < 14) { return m == 12 ? q12[c] : q13[c]; } return m == 14 ? q14[c] : q15[c]; } if (m < 24) { if (m < 20) { if (m < 18) { return m == 16 ? q16[c] : q17[c]; } return m == 18 ? q18[c] : q19[c]; } if (m < 22) { return m == 20 ? q20[c] : q21[c]; } return m == 22 ? q22[c] : q23[c]; } if (m < 28) { if (m < 26) { return m == 24 ? q24[c] : q25[c]; } return m == 26 ? q26[c] : q27[c]; } if (m < 30) { return m == 28 ? q28[c] : q29[c]; } return m == 30 ? q30[c] : q31[c]; }
bool joined(vec4 p, vec4 q) { return p.w >= q.w; }      // "how far" only falls where the pointer was put somewhere else
void main() {
    // seven rays between two points, on a curve that is rounder than a line through them
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), r = floor(col_ / 3.0), side = col_ - 3.0 * r - 1.0, k_ = floor(r / 7.0), y = 1.0 - qt_MultiTexCoord0.y;
    float f = (r - 7.0 * k_ + 0.5) / 7.0, g = 1.0 - f, f2 = f * f, f3 = f2 * f; int k = int(min(k_, count - 2.0) + 0.5), z = int(count - 0.5); bool past = k_ > count - 1.5;
    vec4 b = hem(k), c = hem(k + 1), a = b, d = c, qb = top(k), qc = top(k + 1), qa = qb, qd = qc, t; at_ = vec4(0.0); more = hair = vec3(0.0);
    if (past || !joined(b, c)) { gl_Position = qt_Matrix * vec4(past || f > 0.5 ? c.xy : b.xy, 0.0, 1.0); return; }      // no ray here: a point without size, nothing of it is drawn
    if (k > 0) { t = hem(k - 1); if (joined(t, b)) { a = t; qa = top(k - 1); } }
    if (k + 2 <= z) { t = hem(k + 2); if (joined(c, t)) { d = t; qd = top(k + 2); } }
    vec4 w = vec4(g * g * g, 4.0 - 6.0 * f2 + 3.0 * f3, 1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3, f3) / 6.0, p = w.x * a + w.y * b + w.z * c + w.w * d, q = w.x * qa + w.y * qb + w.z * qc + w.w * qd;
    vec2 run = (-g * g * a.xy + (3.0 * f2 - 4.0 * f) * b.xy + (1.0 + 2.0 * f - 3.0 * f2) * c.xy + f2 * d.xy) / 14.0;      // from this ray to the next, px
    float s = p.w / 0.8, age = max(time - p.z, 0.0), has = (b.w - c.w) * unit / 5.6, flat_ = abs(run.x) / max(length(vec2(run.x, run.y / 0.4)), 0.001), dense = has / unit / max(abs(run.x), 0.01);
    q.y = min(q.y, -4.0 * abs(run.y) - 1.0); float up = -q.y, grown = smoothstep(6.0 * tall, 46.0 * tall, up) * smoothstep(-0.05, 0.30, flat_);      // where the hem is steep the lower ends lie apart: they must run into one another
    float half_ = max(3.2 * unit, abs(run.x)) + 4.0 * unit * (1.0 - flat_);      // a curtain is a little thick: seen from its edge it is a soft band, not a line
    float broad = wave(vec2(s / 26.0, drift * 0.55)), ray = mix(0.66, 0.28 + 0.95 * broad * broad + 0.28 * broad, grown), high_ = 0.51 + 0.75 * wave(vec2(s / 34.0, drift * 0.4 + 21.0));
    float left = 1.0 - smoothstep(life * 0.34, life, age + 0.8 * life / 2.6 * (wave(vec2(s / 90.0, 31.0)) - 0.5)), seen = min(1.0, 1.5 * flat_ + 0.05);      // it is brighter seen from the edge, but not without end
    float much = ray * q.z * left * seen * has / half_ * (1.0 + 0.32 * q.w); if (much < 0.0005) { gl_Position = qt_Matrix * vec4(p.xy, 0.0, 1.0); return; }      // less than a screen can show
    hair = vec3(s - side * half_ * sign(run.x) * dense, grown * (1.0 - smoothstep(vec2(2.0, 1.1), vec2(5.0, 2.2), vec2(dense * unit))) * smoothstep(vec2(0.1, 0.4), vec2(0.8, 1.4), vec2(age * quick)));      // they come out as the curtain grows calm
    float slope = run.x * run.y / max(run.x * run.x + 0.5 * run.y * run.y, 0.0001) * abs(run.x) / half_, soft = max(0.035, 1.3 * abs(run.y - slope * run.x) / up), low_ = 0.02 + 2.2 * soft, v = mix(-low_, 1.0, y * (0.45 + 0.55 * y)); vec2 at = p.xy + vec2(q.x * pow(max(v, 0.0), 1.5), q.y * v);
    at_ = vec4(1.0 - abs(side), v, high_, much); more = vec3(q.w, soft, flat_); gl_Position = qt_Matrix * vec4(at + side * half_ * vec2(1.0, slope), 0.0, 1.0);      // the lower edge follows the hem
}
