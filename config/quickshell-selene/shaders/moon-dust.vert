#version 440
// moon-dust.vert - silver dust round the moon in the middle of a clock (DiscCrown): a slow ring of it, and what leaves its bright side and
// is gone. Every grain is a small square of a GridMesh. Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 q;          // -1..1 in the square
layout(location = 1) out vec2 how;        // how much of it, how blue
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float way;        // radius of the ring the moon lies in
    float there;      // 0..1 while the menu opens
    float phase;      // 0 new, 0.5 full
    float time;
    float cols;       // columns of the mesh
    vec2  mid;
    vec4  ink; vec4 light;
};
const float TAU = 6.2831853;
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), m = floor(col_ / 4.0), k = col_ - 4.0 * m, y = qt_MultiTexCoord0.y;
    if (k > 2.5) { m += 1.0; k = 0.0; y = 0.0; } else if (k > 1.5) { k = 1.0; y = 0.0; }       // between two squares: lines without width
    float h = h1(m + 3.0), g = h1(m + 51.0), b = h1(m + 91.0), full = 0.5 - 0.5 * cos(phase * TAU), side = sin(phase * TAU), u = way / 47.0, r, d, half_, z; vec2 c;
    if (m < 79.5) {
        r = way * (1.13 + 0.62 * h * h); d = g * TAU + time * 0.17 * pow(1.12 * way / r, 1.5) * (1.0 + 0.12 * b); r += 0.9 * u * sin(time * 0.6 + b * 30.0); c = mid + r * vec2(cos(d), sin(d));
        z = smoothstep(0.0, 0.5, there) * (0.30 + 0.70 * pow(0.5 + 0.5 * sin(time * (0.7 + 1.1 * b) + g * 40.0), 2.0)) * (1.0 - 0.45 * h) * (0.45 + 0.55 * full); half_ = (3.6 + 6.0 * b * b * b) * u;
    } else {
        float a = fract(time / (7.0 + 5.0 * h) + g); d = (side < 0.0 ? 4.413 : 1.271) + (b - 0.5) * mix(TAU, 2.5, abs(side)) + 0.35 * a * (g - 0.5); r = way * (0.99 + 0.95 * a * (0.6 + 0.4 * h));
        c = mid + r * vec2(sin(d), -cos(d)) - vec2(0.0, 7.0 * a * a * u); z = pow(sin(3.1416 * a), 0.8) * smoothstep(0.3, 1.0, there) * (0.55 + 0.45 * sin(time * (1.4 + b) + h * 40.0)) * full; half_ = (3.6 + 4.6 * h * h) * u;
    }
    if (m > 111.5) half_ = 0.0;
    q = vec2(k, y) * 2.0 - 1.0; how = vec2(z, b); gl_Position = qt_Matrix * vec4(c + half_ * q, 0.0, 1.0);
}
