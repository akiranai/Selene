#version 440
// dial-twig.vert - lays a straight painted twig (assets/painted/dial-twig.png) round a clock: from nothing per cent on along the line, and before
// that its root, which bends away outwards until it is behind the rim. Same uniforms as dial-twig.frag.
// Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out vec3 at_;        // where on the line (0..1, its root below 0), its place seen from the middle of the clock
layout(location = 2) out vec2 along;      // the way it grows here
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float way;        // radius of the line
    float from;       // the angle at which it starts, 0 at the top, clockwise
    float unit;       // size: 1 on the control lines
    float row;        // which of the painted twigs
    float grown;      // 0..1
    float v;          // the level
    float lit;        // 0: muted
    float rim;        // the twig comes out from behind a rim of this radius; below 0: from behind an upright edge so far before its start; 0: there is none
    float curl;       // how strongly the root bends: 1 / its radius, 0: straight on
    vec2  mid;        // the middle of the clock
    vec4  enamel; vec4 glass; vec4 haze; vec4 ink; vec4 tint;
};
void main() {
    float x = (qt_MultiTexCoord0.x * 432.0 - 74.0) * unit, y = (36.0 - qt_MultiTexCoord0.y * 60.0) * unit, a = from + max(x, 0.0) / way, back = max(-x, 0.0), f = back * curl;
    vec2 t = vec2(cos(a), sin(a)), o = vec2(sin(a), -cos(a)), p = way * o;
    if (back > 0.0) { p += f < 0.001 ? -back * t : (o * (1.0 - cos(f)) - t * sin(f)) / curl; vec2 t0 = t; t = t0 * cos(f) - o * sin(f); o = o * cos(f) + t0 * sin(f); }
    p += y * o; uv = vec2(qt_MultiTexCoord0.x, (row + qt_MultiTexCoord0.y) / 3.0); at_ = vec3((qt_MultiTexCoord0.x * 432.0 - 74.0) / 349.07, p); along = t;
    gl_Position = qt_Matrix * vec4(mid + p, 0.0, 1.0);
}
