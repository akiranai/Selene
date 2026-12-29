#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-aurora.vert - northern light behind the pointer (overlays/trails/Aurora.qml): the path is the hem, the curtain rises from it and sways.
// Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 at_;        // how far along, 0 hem .. 1 top, age, what is left of it
layout(location = 1) out vec2 lie;        // how much of the curtain is seen from the side, height in px
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float count;       // points of the path
    float unit;        // its size
    mat4  p0;
    mat4  p1;
    mat4  p2;
    mat4  p3;
    mat4  p4;
    mat4  p5;
    mat4  p6;
    mat4  p7;
    mat4  p8;
    mat4  p9;
    mat4  p10;
    mat4  p11;
    mat4  p12;
    mat4  p13;
    mat4  p14;
    mat4  p15;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
#include "trail-path.glsl"
// the place on the path this many px further towards its end, or back towards the pointer (below 0)
float further(float u, float px) {
    float to = sign(px), left = abs(px);
    for (int n = 0; n < 6; n++) {
        float i = to > 0.0 ? floor(u + 0.001) : ceil(u - 0.001) - 1.0; if (i < 0.0 || i > count - 1.5) return clamp(u, 0.0, count - 1.0);
        int k = int(i + 0.5); float l = max(point_(k).w - point_(k + 1).w, 0.5), part = to > 0.0 ? i + 1.0 - u : u - i;
        if (left <= part * l) return u + to * left / l;
        left -= part * l; u = to > 0.0 ? i + 1.0 : i;
    }
    return u;
}
// 1 where the way goes on to one side, or straight up or down; 0 where it folds back to the other side: there the curtain thins out, else its edge would stand in the sky like a wall
float calm(float u) {
    vec4 p; vec2 d; float o, x = 0.0, first = 0.0, all = 0.0;
    for (int n = 0; n < 7; n++) { curve(further(u, float(n - 3) * 16.0), p, d, o); if (n == 0) first = p.x; else all += abs(p.x - x); x = p.x; }
    return smoothstep(0.16, 1.0, (abs(x - first) + 12.0) / (all + 12.0));
}
void main() {
    vec4 p; vec2 d; float open, u = min(qt_MultiTexCoord0.x * 63.0, count - 1.0), v = 1.0 - qt_MultiTexCoord0.y; curve(u, p, d, open); float s = p.w / unit, age = max(time - p.z, 0.0), up = 1.0 - exp(-age * 2.6);
    float tall = (46.0 + 104.0 * wave(vec2(s / 150.0, time * 0.17))) * (0.10 + 0.90 * up);
    float sway = (wave(vec2(s / 190.0, time * 0.23 + 3.0)) - 0.5) * 120.0 * up, fold = (wave(vec2(s / 64.0, time * 0.31 + 9.0)) - 0.5) * 40.0 * up;      // the top drifts more than the hem
    float lean = 22.0 * v * (1.0 - smoothstep(0.15, 0.70, abs(d.x)));      // where the way is steep one would see the curtain from its edge, thinner than a pixel
    vec2 q = p.xy + open * unit * vec2(sway * v * v + fold * v + lean + (wave(vec2(s / 80.0, time * 0.26 + 17.0)) - 0.5) * 16.0 * up, -tall * v - 7.0 * age + (wave(vec2(s / 110.0, time * 0.30 + 5.0)) - 0.5) * 16.0 * up);
    float left = open * calm(u) * (1.0 - smoothstep(0.9, 2.6, age + 0.8 * (wave(vec2(s / 90.0, 31.0)) - 0.5))) * (1.0 - smoothstep(count - 10.0, count - 1.0, u) * step(55.0, count)) * smoothstep(0.0, 26.0, p0[0].w / unit - s + 6.0);
    at_ = vec4(s, v, age, left); lie = vec2(abs(d.x), tall); gl_Position = qt_Matrix * vec4(q, 0.0, 1.0);
}
