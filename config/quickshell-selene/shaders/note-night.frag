#version 440
// note-night.frag - the night behind the notification journal, without a frame: dark where words stand, torn like cloud at its edges, a few stars.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o note-night.frag.qsb note-night.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D greys;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;
    float foot;        // down to where the words go
    float side;        // where the words begin, from the left
    float p;           // 0..1 it comes from the upper right corner
    float time;
    float full;        // how dark
    vec4  glass; vec4 low; vec4 haze; vec4 light;
};
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return textureLod(greys, (mod(i, 256.0) + f + 0.5) / 257.0, 0.0).r; }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void main() {
    vec2 q = qt_TexCoord0 * res; float t = time;
    float n = fbm(q / vec2(210.0, 170.0) + vec2(t * 0.010, -t * 0.006)), m = fbm(q / vec2(74.0, 58.0) + vec2(-t * 0.014, t * 0.009) + 40.0), tear = (n - 0.5) * 190.0 + (m - 0.5) * 70.0;
    // a room whose upper left corner is round like the bend of the branch; it goes on above the screen and to the right. d: how far inside
    float R = 230.0, x0 = side - 40.0, y0 = -70.0, dy = foot + 74.0 - q.y; vec2 e = vec2(x0 + R - q.x, y0 + R - q.y);
    float d = e.x > 0.0 && e.y > 0.0 ? R - length(e) : min(q.x - x0, q.y - y0); d = (d < 0.0 && dy < 0.0 ? -length(vec2(d, dy)) : min(d, dy)) + tear * 0.62;
    float a = smoothstep(-200.0, 46.0, d);
    float far = length(vec2(res.x, foot + 140.0)), r = length(q - vec2(res.x - 60.0, 0.0)) + (n - 0.5) * 160.0, come = p * (far + 460.0); a *= smoothstep(come, come - 430.0, r);
    vec3 c = mix(glass.rgb, low.rgb, 0.20 * smoothstep(0.30, 0.85, fbm(q / vec2(420.0, 330.0) + 3.0))); float rim = a * (1.0 - a) * 4.0; c += haze.rgb * (0.05 * smoothstep(0.42, 0.8, m) + 0.16 * rim * smoothstep(0.40, 0.75, m));
    vec2 id = floor(q / 34.0), f = fract(q / 34.0) * 34.0; float s = h1(id + 3.0); if (s < 0.30 && q.x < side + 40.0) { vec2 o = 4.0 + 26.0 * vec2(h1(id + 7.0), h1(id + 11.0)); float b = 0.4 + 0.6 * pow(h1(id + 19.0), 4.0); c += light.rgb * smoothstep(1.35 * b + 0.3, 0.15, length(f - o)) * (0.20 + 0.5 * b) * (0.6 + 0.4 * sin(t * (0.5 + s * 3.0) + s * 90.0)); }
    c += (h1(q) - 0.5) / 255.0; a *= full; fragColor = vec4(c * a, a) * qt_Opacity;
}
