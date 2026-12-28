#version 440
// sixty fireflies in one draw: corners 2n and 2n+1 of the mesh are the sides of firefly n (LockLife.qml)
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 at;
layout(location = 1) out vec2 who;      // number, brightness
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; float gather; float beat; vec2 size; vec2 tree; float k; vec4 warm; };
float h(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void main() {
    float asp = size.x / size.y, c = floor(qt_MultiTexCoord0.x * 119.0 + 0.5), i = floor(c * 0.5), n = i + 1.0, a = h(n), l = h(n + 71.0), m = h(n + 133.0);
    at = vec2(mod(c, 2.0) * 2.0 - 1.0, qt_MultiTexCoord0.y * 2.0 - 1.0);
    // at rest: low over the shore and the water, only a third of them lit
    vec2 home = vec2(asp * (0.05 + 0.92 * a), 0.50 + 0.38 * l) + 0.03 * vec2(sin(time * 0.31 + n), cos(time * 0.27 + n * 2.0));
    float an = time * (0.22 + 0.25 * l) * (mod(n, 2.0) < 0.5 ? 1.0 : -1.0) + a * 6.283, r = (0.16 + 0.30 * m) * k;
    vec2 orb = vec2(tree.x * asp, tree.y) + vec2(cos(an) * r * 1.35, sin(an) * r * 0.42 + 0.05 * sin(time * 0.7 + n) - 0.10 * (l - 0.5));
    float g = smoothstep(0.0, 1.0, clamp(gather * 1.7 - 0.7 * a, 0.0, 1.0)); vec2 p = mix(home, orb, g) + vec2(0.0, -0.10 * sin(3.1416 * g) * (l - 0.2));
    float tw = pow(0.5 + 0.5 * sin(time * (0.8 + a) + n * 9.0), 2.0) * mix(0.55, 0.45, g) + g * (0.55 + 0.80 * beat * step(0.45, m)); if (n > 22.0) tw *= g;
    who = vec2(i, tw); p += at * 46.0 / 1080.0;
    gl_Position = qt_Matrix * vec4(p * size.y, 0.0, 1.0);
}
