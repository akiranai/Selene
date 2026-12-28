#version 440
// lock-slip.frag — a paper slip hanging from the tree, one day's moon drawn on it in ink.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lock-slip.frag.qsb lock-slip.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D paper;      // grey painting with alpha
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float phase;        // 0 new .. 0.5 full .. 1 new
    float turn;         // -1..1 how far it is turned to the moonlight
    float inkR;         // radius of the drawn moon, in widths
    float inkY;         // its middle, in widths from the top
    float kind;         // 0 clear, 1 some cloud, 2 cloud, 3 rain, 4 snow, 5 storm
    vec2  size;
    vec4  shade;
    vec4  mid;
    vec4  light;
};
float cloud(vec2 p) { float d = length(p - vec2(-0.52, 0.10)) - 0.36; d = min(d, length(p - vec2(0.02, -0.14)) - 0.50); d = min(d, length(p - vec2(0.56, 0.08)) - 0.38); vec2 b = abs(p - vec2(0.02, 0.24)) - vec2(0.62, 0.0); return min(d, length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - 0.22); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
void main() {
    vec4 t = texture(paper, qt_TexCoord0); float a = t.a, g = a > 0.001 ? t.r / a : 0.0;
    vec3 c = mix(mix(shade.rgb, mid.rgb, 0.55), light.rgb, smoothstep(0.05, 0.98, g) * 0.86);
    c *= 0.86 + 0.12 * turn + 0.10 * (1.0 - qt_TexCoord0.x) - 0.10 * qt_TexCoord0.y;          // the moon stands to the upper left
    vec2 p = (vec2(qt_TexCoord0.x, qt_TexCoord0.y * size.y / size.x) - vec2(0.5, inkY)) / inkR;
    float px = 1.4 / (size.x * inkR), r = length(p), limb = sqrt(max(0.0, 1.0 - p.y * p.y)), k = cos(6.28318 * phase) * limb;
    float lit = phase < 0.5 ? smoothstep(k - px, k + px, p.x) : smoothstep(-k + px, -k - px, p.x);
    float disc = smoothstep(1.0 + px, 1.0 - px, r), line = smoothstep(0.07 + px, 0.07, abs(r - 1.0));
    vec3 ink = mix(shade.rgb, mid.rgb, 0.22);
    c = mix(c, ink, max(disc * (1.0 - lit) * 0.80, line * 0.75) * (0.86 + 0.14 * g));
    if (kind > 0.5) {      // a small ink cloud before the moon, and what falls from it
        vec2 q = (p - vec2(kind < 1.5 ? 0.42 : 0.05, kind < 1.5 ? 0.55 : kind < 2.5 ? 0.35 : 0.10)) / (kind < 1.5 ? 0.80 : 1.10); float d = cloud(q), bare = smoothstep(px, -px, d); vec3 pap = mix(mix(shade.rgb, mid.rgb, 0.55), light.rgb, 0.80);
        c = mix(c, mix(pap, ink, kind > 2.5 ? 0.42 * smoothstep(-0.5, 0.5, q.y) + 0.14 : 0.10 + 0.25 * smoothstep(-0.3, 0.5, q.y)), bare); c = mix(c, ink, smoothstep(0.055 + px, 0.055 - px * 0.5, abs(d)) * 0.88);
        float f = 9.0; if (kind > 2.5) for (int i = 0; i < 4; i++) { float x = -0.62 + 0.42 * float(i), y = 0.70 + 0.16 * mod(float(i), 2.0); f = min(f, kind < 3.5 || kind > 4.5 ? seg(q, vec2(x + 0.06, y), vec2(x - 0.06, y + 0.30)) : length(q - vec2(x, y + 0.12)) - 0.055); }
        if (kind > 4.5) { f = min(seg(q, vec2(-0.56, 0.72), vec2(-0.68, 1.02)), seg(q, vec2(0.62, 0.72), vec2(0.50, 1.02))); f = min(f, min(seg(q, vec2(0.10, 0.62), vec2(-0.10, 0.90)), min(seg(q, vec2(-0.10, 0.90), vec2(0.10, 0.90)), seg(q, vec2(0.10, 0.90), vec2(-0.08, 1.22))))); }      // lightning
        c = mix(c, ink, smoothstep(0.050 + px, 0.050 - px * 0.5, f) * 0.88);
    }
    fragColor = vec4(c * a, a) * qt_Opacity;
}
