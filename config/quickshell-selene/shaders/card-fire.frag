#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// card-fire.frag — fire round the whole card: tall tongues over the top, short licks along the sides, sparks.
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; float seed; float hh; float tall; float power; vec2 org; vec2 span; vec4 deep; vec4 glow; vec4 hot; };
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p), a = i, b = i + 1.0; f = f * f * (3.0 - 2.0 * f);
    if (time + seed * 13.7 > 1000.0) { a -= 16384.0 * floor(a / 16384.0 + 0.5); b -= 16384.0 * floor(b / 16384.0 + 0.5); }      // too long for h1 when the clock has run for an hour: the tongues melted together. Super+Tab never comes past 960 (628 s and 24 seeds): as it was painted
    return mix(mix(h1(a), h1(vec2(b.x, a.y)), f.x), mix(h1(vec2(a.x, b.y)), h1(b), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
// distance to the card outline, in card widths (hh = half height, bevels at 16 % of the height)
float hexa(vec2 p, float hh) { p = abs(p); vec2 n = normalize(vec2(hh * 0.32, 0.5)); return max(p.x - 0.5, dot(p - vec2(0.0, hh), n)); }
void main() {
    vec2 p = qt_TexCoord0 * span - org; float d = hexa(p, hh), t = time + seed * 13.7;     // p in card widths
    if (d <= -0.03) { fragColor = vec4(0.0); return; }                                             // behind the card itself, out1 below
    float edgeTop = -hh + min(abs(p.x), 0.5) * 0.64 * hh;                                          // y of the upper edge at this x
    float rise = edgeTop - p.y, over = smoothstep(-0.12, 0.25, rise);
    float upness = smoothstep(hh * 0.9, -hh, p.y);                                            // sides burn more towards the top
    float lat = 1.0 - smoothstep(0.10, 0.62, abs(p.x));
    float H = mix(0.055 + 0.13 * upness, tall * (0.30 + 0.70 * lat), over);
    float k = mix(max(d, 0.0), max(rise, 0.0), over * (1.0 - smoothstep(0.42, 0.58, abs(p.x)))) / H; k = max(k, max(d, 0.0) / (H * 1.15));
    vec2 f = vec2(p.x * 3.4, p.y * 1.75 + t * 1.55);
    vec2 wp = vec2(fbm(f * 0.9 + vec2(0.0, t * 0.5)), fbm(f * 0.9 + 9.0)) - 0.5;
    f.x += wp.x * (0.7 + 1.5 * clamp(k, 0.0, 1.0)); f.y += wp.y * 0.8;
    float n = fbm(f), v = n * 0.95 - 0.12 - k * 0.78;
    if (v > -0.30) v += 0.42 * fbm(f * vec2(2.3, 1.9) + vec2(3.0, t * 0.9));                       // fine tongues; under that nothing burns, however high they are
    float body = smoothstep(0.12, 0.62, v), core = smoothstep(0.42, 0.88, v);
    float out1 = smoothstep(-0.03, 0.02, d);
    float haze = exp(-max(d, 0.0) * mix(9.0, 4.2, over)) * (0.16 + 0.16 * n);
    vec3 col = deep.rgb * body * 0.55 + glow.rgb * body * (0.55 + 0.7 * v) + mix(glow.rgb, hot.rgb, 0.85) * core * 0.95 + glow.rgb * haze;
    float a = clamp(body * 0.72 + core * 0.3 + haze * 0.6, 0.0, 1.0);
    for (int i = 0; i < 2; i++) { float cs = 0.17 + 0.10 * float(i); vec2 g = p + vec2(sin(t * 1.3 + p.y * 5.0 + float(i) * 2.0) * 0.045, t * (0.34 + 0.16 * float(i)));  // sparks
        vec2 id = floor(g / cs); float r = h1(id + seed + float(i) * 17.0); if (r < 0.62) continue; vec2 o = (0.2 + 0.6 * h2(id + 2.0)) * cs; float sz = 0.007 + 0.007 * h1(id + 6.0);
        float s = smoothstep(sz * 1.7, sz * 0.3, length(fract(g / cs) * cs - o)) * smoothstep(1.35, 0.1, k * 0.62) * (0.5 + 0.5 * sin(t * 7.0 + r * 80.0));
        col += mix(glow.rgb, hot.rgb, 0.65) * s * 1.2; a = max(a, s); }
    vec2 e = min(qt_TexCoord0, 1.0 - qt_TexCoord0) * span; float gu = smoothstep(0.0, 0.16, min(e.x, e.y));
    fragColor = vec4(col, a) * out1 * gu * power * qt_Opacity; }
