#version 440
// note-bloom.vert - the blossoms of the notification journal's branch, every one a small square of a GridMesh: each opens a little after the light that
// draws the branch has gone by, and closes again as the journal goes. Then as many squares for the gold dust of each. Same uniforms as note-bloom.frag.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 q;          // -1..1 in the square
layout(location = 1) out vec4 what;       // step of opening 0..7, row of the picture (-1: a small light), how much there is of it, light in its heart
layout(location = 2) out float dim;       // behind others
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;
    float kind;        // 0 bough, 1 stem, 2 a side twig, 3 a single one
    float count; float cols;
    float long_; float scroll; float more; float time;
    float clock; float grow; float path; float start;       // as in note-branch.frag
    float open;        // the single one: how far
    float dust;        // 0: none
    mat4  b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11; mat4 b12; mat4 b13; mat4 b14; mat4 b15; mat4 b16;      // x, y, when * 32 + size, view * 1000 + direction + 360
    vec4  mid; vec4 light; vec4 glass; vec4 haze; vec4 gold; vec4 ink;
};
const float TAU = 6.2831853, PERIOD = 880.0;
float h1(float n) { return fract(sin(n * 127.1 + kind * 7.3) * 43758.5453); }
float line_(float y) { float a = TAU * y / PERIOD; return 3.4 * sin(2.0 * a + 0.6) + 2.2 * sin(5.0 * a + 2.0) + 0.9 * sin(13.0 * a + 4.0); }
float due(float s) { return grow * asin(clamp(s / path, 0.0, 1.0)) * 0.63662; }
vec4 flower(float j) {
    int m = int(j / 4.0 + 0.01), c = int(mod(j, 4.0) + 0.01);
    if (m == 0) return b0[c]; if (m == 1) return b1[c]; if (m == 2) return b2[c]; if (m == 3) return b3[c]; if (m == 4) return b4[c]; if (m == 5) return b5[c]; if (m == 6) return b6[c]; if (m == 7) return b7[c]; if (m == 8) return b8[c];
    if (m == 9) return b9[c]; if (m == 10) return b10[c]; if (m == 11) return b11[c]; if (m == 12) return b12[c]; if (m == 13) return b13[c]; if (m == 14) return b14[c]; if (m == 15) return b15[c]; return b16[c];
}
void main() {
    float col = floor(qt_MultiTexCoord0.x * cols + 0.5), i = floor(col / 4.0), k = col - 4.0 * i, y = qt_MultiTexCoord0.y;
    if (k > 2.5) { i += 1.0; k = 0.0; y = 0.0; } else if (k > 1.5) { k = 1.0; y = 0.0; }       // between two squares: lines without width
    q = vec2(k, y) * 2.0 - 1.0; what = vec4(0.0); dim = 0.0; vec2 c = vec2(0.0); float half_ = 0.0, turn = 0.0, cells = cols / 4.0, all_ = dust > 0.5 ? cells * 0.5 : cells;
    bool grain = i >= all_ - 0.5; float n = grain ? i - all_ : i, j = mod(n, count), r = floor(n / count + 0.001); vec4 f = flower(j); float when = floor(f.z / 32.0), size = f.z - 32.0 * when, sort = floor(f.w / 1000.0), ang = radians(f.w - 1000.0 * sort - 360.0), h = h1(n + 3.0), here = 1.0; c = f.xy;
    bool bud = sort > 7.5; if (bud) sort -= 8.0; if (sort > 3.5) { sort -= 4.0; dim = 1.0; }
    float t = clock, up = 1.0;
    if (kind > 2.5) { t = 9.0; up = clock; }
    else if (kind > 1.5) { t = clock - due(start) - when / 210.0; c.x *= res.x / 100.0; }
    else if (kind > 0.5) {
        float Y = f.y + PERIOD * (r + floor(scroll / PERIOD)), yy = Y - scroll; here = smoothstep(0.0, 26.0, yy) * smoothstep(-4.0, mix(16.0, 70.0, more), long_ - yy);
        c = vec2(70.0 + line_(Y) * smoothstep(4.0, 80.0, yy) + f.x + 1.6 * sin(time * 0.55 + yy * 0.006) * smoothstep(60.0, 900.0, yy), yy); t = clock - due(start + yy) - max(when - f.y, 0.0) / 110.0;
    } else { float x = clamp(c.x / res.x, 0.0, 1.0); c.y -= sin(time * 0.55 + x * 5.0) * 1.3 * sin(3.14159 * clamp(x * 1.05, 0.0, 1.0)) * smoothstep(0.98, 0.80, x); t = clock - due(start + when); }
    float lag = 0.26 + 0.24 * h, w = clamp((t - lag) / 0.95, 0.0, 1.0); w = w * w * (3.0 - 2.0 * w); if (kind > 2.5) w = open;
    if (kind < 2.5) up = smoothstep(lag - 0.10, lag + 0.30, t) * here;
    float pop = kind > 2.5 ? 0.0 : sin(clamp((t - lag - 0.25) / 1.1, 0.0, 1.0) * 3.1416) * (bud ? 0.0 : 1.0);
    if (!grain) {
        vec2 dir = vec2(cos(ang), sin(ang)); turn = atan(dir.x, -dir.y); if (sort < 1.5) turn *= 1.0 - 0.55 * w; turn += sin(time * 0.9 + n * 1.7) * (0.02 + 0.03 * w);
        half_ = size * 0.60 * (bud ? 1.0 : mix(0.92, 1.0, w)) * up * (1.0 + 0.10 * pop); what = vec4((bud ? 1.7 : 7.0) * w, sort, min(1.0, up * 1.6), bud ? 0.0 : 0.30 * w + 0.9 * pop);
    } else if (!bud && here > 0.01) {                           // where the light went by, first a star; then a little gold as it opens
        float g = h1(n + 51.0), a = (t - lag - 0.20) / (1.0 + 0.5 * h), d = g * TAU; what.y = -1.0;
        if (t < 0.75) { half_ = 9.0 + 7.0 * h; what.z = smoothstep(0.0, 0.10, t) * smoothstep(0.75, 0.20, t) * here; }
        else if (a > 0.0 && a < 1.0) { c += vec2(cos(d), sin(d)) * (11.0 + 7.0 * h) * (1.0 - exp(-3.0 * a)) + vec2(0.0, -7.0 * a); half_ = 5.0 + 3.5 * h; what.z = (1.0 - a) * (1.0 - a) * 0.9 * here; }
    }
    if (kind > 2.5) { c = res * 0.5; half_ *= mix(1.55, 1.0, w); }
    q *= 1.16; half_ *= 1.16; float cs = cos(turn), sn = sin(turn); vec2 p = c + half_ * vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y) / 1.16; gl_Position = qt_Matrix * vec4(p, 0.0, 1.0);
}
