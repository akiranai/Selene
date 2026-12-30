#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-twig.vert - a twig that grows after the pointer (overlays/trails/Twig.qml): thin where it is young, thicker behind
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 at_;        // px across, age in seconds, how far along, half its thickness
layout(location = 1) out vec2 out_;       // to its side
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float count;       // points of the path
    float life;        // seconds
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
    vec4  shade; vec4 middle; vec4 light; vec4 gold; vec4 deep; vec4 pale;      // the wood, the thread of light it grows out of, its frost
    float size;        // 1 = as it was drawn
    float quick;       // how much faster it grows when it has only a short time to stand
    float frost;       // 0..1.6
};
#include "trail-path.glsl"
#include "trail-twig.glsl"
void main() {
    vec4 p; vec2 d; float open; curve(min(qt_MultiTexCoord0.x * 63.0, count - 1.0), p, d, open); float a = max(time - p.z, 0.0), g = a * quick, w = thick(p.w, g) * open, y = (qt_MultiTexCoord0.y * 2.0 - 1.0) * open * (thick(p.w, g) + max(size, 1.0) * 1.2 + size * max(2.6 * (1.0 - smoothstep(0.25, 0.75, g)), 3.6 * min(frost, 1.0)));
    vec2 o = vec2(-d.y, d.x); at_ = vec4(y, a, p.w, w); out_ = o; gl_Position = qt_Matrix * vec4(p.xy + o * (bend(p.w, g) + y), 0.0, 1.0);
}
