#version 440
// trail-fly.vert - fireflies (overlays/trails/Fireflies.qml), and the light each draws as on a photograph taken for half a second. h: the last sixteen places of each
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 q;          // -1..1 across, 0..1 along (or -1..1), how bright, how warm
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float part;        // 0 the light they draw, 1 themselves
    float along;       // 0..1: how far on until the next point of the line is kept
    mat4 h0; mat4 h1; mat4 h2; mat4 h3; mat4 h4; mat4 h5; mat4 h6; mat4 h7; mat4 h8; mat4 h9; mat4 h10; mat4 h11; mat4 h12; mat4 h13; mat4 h14; mat4 h15;
    mat4  w0; mat4 w1;      // eight: x, y, how bright, how much of the other colour
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm; vec4 gold; vec4 other;
    float unit;        // its size
    float own;         // 1: in two colours of one's own
};
vec4 H(int i) { int m = i / 4, c = i - 4 * m; return (m < 8 ? (m < 4 ? (m < 2 ? (m < 1 ? h0[c] : h1[c]) : (m < 3 ? h2[c] : h3[c])) : (m < 6 ? (m < 5 ? h4[c] : h5[c]) : (m < 7 ? h6[c] : h7[c]))) : (m < 12 ? (m < 10 ? (m < 9 ? h8[c] : h9[c]) : (m < 11 ? h10[c] : h11[c])) : (m < 14 ? (m < 13 ? h12[c] : h13[c]) : (m < 15 ? h14[c] : h15[c])))); }
vec4 fly(int i) { return i < 4 ? w0[i] : w1[i - 4]; }
vec2 at(int i, float u) { float s = clamp(u, 0.0, 14.99); int k = int(s); vec4 g = H(8 * i + k / 2); vec2 a = k - 2 * (k / 2) == 0 ? g.xy : g.zw; vec4 g2 = H(8 * i + (k + 1) / 2); vec2 b = k - 2 * (k / 2) == 1 ? g2.xy : g2.zw; return mix(a, b, s - float(k)); }
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), y = qt_MultiTexCoord0.y * 2.0 - 1.0; q = vec4(0.0); gl_Position = qt_Matrix * vec4(-99.0, -99.0, 0.0, 1.0);
    if (part < 0.5) {
        float i = floor((col_ + 0.5) / 34.0), k = col_ - 34.0 * i; if (k > 32.5) { i += 1.0; k = 0.0; y = -1.0; } else if (k > 31.5) { k = 31.0; y = -1.0; } if (i > 7.5) return; int j = int(i + 0.5); vec4 f = fly(j); if (f.z < 0.003) return;
        float u = k / 31.0, s = u * 14.0 - along; vec2 a = s < 0.0 ? mix(f.xy, at(j, 0.0), clamp(u * 14.0 / max(along, 0.01), 0.0, 1.0)) : at(j, s), e = 0.5 * (at(j, max(s - 0.8, 0.0)) - at(j, s + 0.8)); a = 0.5 * a + 0.25 * ((s - 0.7 < 0.0 ? mix(f.xy, at(j, 0.0), clamp((s - 0.7 + along) / max(along, 0.01), 0.0, 1.0)) : at(j, s - 0.7)) + at(j, s + 0.7)); if (k < 0.5) a = f.xy;
        vec2 o = vec2(-e.y, e.x) / max(length(e), 0.01); q = vec4(y, u, f.zw); gl_Position = qt_Matrix * vec4(a + o * y * unit * mix(3.4, 1.6, u), 0.0, 1.0); return;
    }
    float i = floor(col_ / 4.0), k = col_ - 4.0 * i; if (k > 2.5) { i += 1.0; k = 0.0; y = -1.0; } else if (k > 1.5) { k = 1.0; y = -1.0; } if (i > 7.5) return; vec4 f = fly(int(i + 0.5)); if (f.z < 0.003) return;
    q = vec4(k * 2.0 - 1.0, y, f.zw); gl_Position = qt_Matrix * vec4(f.xy + q.xy * 34.0 * unit, 0.0, 1.0);
}
