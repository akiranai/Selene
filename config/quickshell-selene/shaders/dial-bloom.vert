#version 440
// dial-bloom.vert - the blossoms of a control line, the large one one pulls at, and what drifts about them; every one a small square of a GridMesh.
// Nothing is remembered here: each blossom carries the moment at which it opened (or, below 0, closed). Same uniforms as dial-bloom.frag.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 q;          // -1..1 in the square
layout(location = 1) out vec4 what;       // step of opening 0..7, row of the picture (-1: a small light), how much there is of it, light in its heart
layout(location = 2) out vec4 tone;       // colour of a small light
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float way; float from; float unit; float grown; float v; float lit; float warm; float time;
    float cols;       // columns of the mesh
    float grip;       // 1: there is one to pull at
    float seat;       // how far off the line the wood is where the large one sits
    float drift;      // 0: nothing moves about (reduced motion)
    vec2  mid;
    mat4  b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9;      // where on the line, how far off it, how large, row * 1000 + direction + 360
    mat4  e0; mat4 e1; mat4 e2;                                                                       // when it opened
    vec4  enamel; vec4 glass; vec4 haze; vec4 ink; vec4 tint; vec4 gold; vec4 light;
};
const float TAU = 6.2831853, N = 40.0;
float h1(float n) { return fract(sin(n * 127.1 + from * 7.3) * 43758.5453); }
vec4 flower(float j) {
    int m = int(j / 4.0 + 0.01), c = int(mod(j, 4.0) + 0.01);
    if (m == 0) return b0[c]; if (m == 1) return b1[c]; if (m == 2) return b2[c]; if (m == 3) return b3[c]; if (m == 4) return b4[c];
    if (m == 5) return b5[c]; if (m == 6) return b6[c]; if (m == 7) return b7[c]; if (m == 8) return b8[c]; return b9[c];
}
float event(float j) { int m = int(j / 16.0 + 0.01), c = int(mod(j, 16.0) / 4.0 + 0.01), r = int(mod(j, 4.0) + 0.01); return m == 0 ? e0[c][r] : m == 1 ? e1[c][r] : e2[c][r]; }
float openness(float j, vec4 f) { float e = event(j), t = clamp((time - abs(e)) / 0.62, 0.0, 1.0); t = t * t * (3.0 - 2.0 * t); return (e >= 0.0 ? t : 1.0 - t) * (f.z < 7.6 ? 0.42 : 1.0); }
void frame(float s, out vec2 along, out vec2 out_) { float a = from + s * 349.07 * unit / way; along = vec2(cos(a), sin(a)); out_ = vec2(sin(a), -cos(a)); }
vec2 on(float s, float off) { vec2 t, o; frame(s, t, o); return mid + (way + off * unit) * o; }

// one square: its middle, half its size, how it is turned; returns nothing to see with half = 0
void place(float i, out vec2 c, out float half_, out float turn, out vec4 w, out vec4 col) {
    c = mid; half_ = 0.0; turn = 0.0; w = vec4(0.0); col = vec4(ink.rgb, 1.0); vec2 t, o;
    if (i < N) {                                            // a blossom
        vec4 f = flower(i); if (f.z < 0.1) return; frame(f.x, t, o); float k = openness(i, f), row = floor(f.w / 1000.0), ang = radians(mod(f.w, 1000.0) - 360.0), born = 0.80 * (f.x * 349.07 + 74.0) / 432.0 + 0.05, up = smoothstep(born, born + 0.10, grown * 1.12);
        vec2 dir = cos(ang) * t + sin(ang) * o; turn = atan(dir.x, -dir.y); turn = atan(sin(turn), cos(turn)); if (row < 1.5) turn *= 1.0 - 0.55 * k;
        float sway = sin(time * 0.9 + i * 1.7) * (0.02 + 0.035 * k); c = on(f.x, f.y) + dir * sin(time * 0.7 + i * 2.3) * 0.18; turn += sway;
        float pop = event(i) >= 0.0 ? sin(clamp((time - event(i)) / 0.9, 0.0, 1.0) * 3.1416) : 0.0; half_ = f.z * 0.58 * unit * up * (1.0 + 0.10 * pop); w = vec4(k * 7.0, row, up, 0.35 * k + 0.9 * pop * k); return;
    }
    if (i < N + 2.0) {                                      // the one to pull at, on its light
        if (grip < 0.5) return; frame(v, t, o); float up = smoothstep(0.55, 1.0, grown); c = on(v, seat);
        if (i < N + 1.0) { half_ = (30.0 + 6.0 * warm) * up; w = vec4(0.0, -1.0, (0.40 + 0.22 * warm) * lit, 0.0); col = vec4(tint.rgb, 0.0); return; }
        half_ = (14.6 + 1.6 * warm) * up; turn = v * 2.6 + 0.05 * sin(time * 0.6); w = vec4(mix(3.1, 7.0, lit), 0.0, 1.0, lit * (0.9 + 0.35 * warm)); return;
    }
    // what drifts: gold dust from what is open, and petals when a blossom closes
    if (drift < 0.5) return; float m = i - N - 2.0, a; vec2 up_ = vec2(0.0, -1.0);
    if (m < 93.5) {
        float j = mod(m, N); vec4 f = flower(j); if (f.z < 7.6) return; frame(f.x, t, o); float k = openness(j, f) * lit, h = h1(m + 3.0), g = h1(m + 51.0);
        if (m < N) { float p = 5.0 + 4.0 * h; a = fract(time / p + g); c = on(f.x, f.y) + (o * 0.55 + up_ * 0.60) * (3.0 + 24.0 * pow(a, 0.8)) * unit + t * (9.0 * a + 3.2 * sin(a * 6.0 + h * 6.3)) * unit; w.z = pow(sin(3.1416 * a), 0.7) * k * (0.70 + 0.30 * sin(time * (2.0 + 2.0 * g) + h * 20.0)); half_ = (4.2 + 5.0 * h * h) * unit; }
        else if (m < 2.0 * N) { float e = event(j); if (e < 0.0) return; a = (time - e - 0.16) / (1.2 + 0.7 * h); if (a <= 0.0 || a >= 1.0) return; float d = g * TAU; c = on(f.x, f.y) + vec2(cos(d), sin(d)) * (15.0 + 6.0 * h) * (1.0 - exp(-3.2 * a)) * unit + up_ * 9.0 * a * a * unit; w.z = (1.0 - a) * (1.0 - a) * lit; half_ = (6.0 + 4.0 * h) * unit; }      // a puff as it opens
        else { if (grip < 0.5) return; float d = time * (0.45 + 0.5 * h) * (g > 0.5 ? 1.0 : -1.0) + h * 40.0; c = on(v, seat) + vec2(cos(d), sin(d) * 0.92) * (14.0 + 4.5 * sin(time * 0.7 + g * 9.0)); w.z = lit * (0.30 + 0.60 * warm) * (0.6 + 0.4 * sin(time * 2.3 + g * 30.0)) * smoothstep(0.8, 1.0, grown); half_ = 4.6 + 2.6 * h; }      // about the large one
        w.y = -1.0; col = vec4(mix(gold.rgb * 1.15, ink.rgb, 0.10 + 0.22 * g), 0.30); return;
    }
    m -= 94.0; if (m > 2.0 * N - 0.5) return;               // one or two petals of each blossom that closes
    float j = mod(m, N), h = h1(m + 3.0), g = h1(m + 51.0), e = event(j); vec4 f = flower(j); if (f.z < 7.6 || e >= 0.0 || m >= N && h1(j + 31.0) > 0.60) return;
    a = (time - abs(e) - 0.10 - 0.22 * h) / (3.0 + 1.5 * h); if (a <= 0.0 || a >= 1.0) return;
    float x = a * (3.0 + 1.5 * h); c = on(f.x, f.y) + vec2(9.0 * x + 6.5 * sin(x * 2.4 + g * 6.3) * min(x, 1.0), 3.5 * x + 4.6 * x * x + 2.4 * sin(x * 3.0 + h * 6.3)) * unit; turn = g * TAU + x * (1.0 + h) * (g > 0.5 ? 1.0 : -1.0);
    w = vec4(mod(x * (2.6 + 2.2 * h) + h * 8.0, 8.0), 4.0, smoothstep(0.0, 0.05, a) * smoothstep(1.0, 0.66, a), 0.0); half_ = (0.50 * f.z + 3.4) * (0.80 + 0.45 * g) * unit;
}
void main() {
    float col_ = floor(qt_MultiTexCoord0.x * cols + 0.5), i = floor(col_ / 4.0), k = col_ - 4.0 * i, y = qt_MultiTexCoord0.y;
    if (k > 2.5) { i += 1.0; k = 0.0; y = 0.0; } else if (k > 1.5) { k = 1.0; y = 0.0; }       // between two squares: lines without width
    vec2 c; float half_, turn; place(i, c, half_, turn, what, tone); q = vec2(k, y) * 2.0 - 1.0;
    float cs = cos(turn), sn = sin(turn); vec2 p = c + half_ * vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y); gl_Position = qt_Matrix * vec4(p, 0.0, 1.0);
}
