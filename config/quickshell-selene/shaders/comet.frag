#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// comet.frag — one comet on a bent path: hot head with a glint, tapering trail, dust that falls out of it.
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float p; float seed; float time; vec2 res; vec2 a; vec2 c; vec2 b; vec4 glow; vec4 hot; vec4 far; };
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
// distance to the card outline, in card widths (hh = half height, bevels at 16 % of the height)
float hexa(vec2 p, float hh) { p = abs(p); vec2 n = normalize(vec2(hh * 0.32, 0.5)); return max(p.x - 0.5, dot(p - vec2(0.0, hh), n)); }
vec2 bez(float t) { float s = 1.0 - t; return a * s * s + c * 2.0 * s * t + b * t * t; }
float ease(float x) { x = clamp(x, 0.0, 1.0); return 1.0 - pow(1.0 - x, 1.7); }
void main() {
    vec2 q = qt_TexCoord0 * res; float hu = ease(p), tu = ease(p - 0.52), life = smoothstep(1.55, 1.05, p);
    float best = 1e9, bu = 0.0; vec2 prev = bez(tu); vec2 tan0 = vec2(0.0, -1.0);
    for (int i = 1; i <= 26; i++) { float u = mix(tu, hu, float(i) / 26.0); vec2 x = bez(u), e = x - prev;
        float k = clamp(dot(q - prev, e) / max(dot(e, e), 1e-3), 0.0, 1.0); float d = length(q - prev - e * k);
        if (d < best) { best = d; bu = mix(tu, hu, (float(i) - 1.0 + k) / 26.0); tan0 = e / max(length(e), 1e-3); } prev = x; }
    float along = clamp((bu - tu) / max(hu - tu, 1e-3), 0.0, 1.0);                      // 1 at the head
    float w = mix(0.4, 4.6, pow(along, 1.8)) * (0.8 + 0.4 * vn(vec2(bu * 40.0, time * 3.0 + seed)));
    float core = exp(-best * best / (w * w)) * pow(along, 1.25), veil = exp(-best / (5.0 + 20.0 * along)) * pow(along, 1.6) * 0.42;
    float sm = fbm(vec2(bu * 22.0 - time * 1.5, best * 0.09 + seed)); veil *= 0.45 + 1.1 * sm;
    vec3 tc = mix(far.rgb, mix(glow.rgb, hot.rgb, smoothstep(0.55, 1.0, along)), smoothstep(0.0, 0.5, along));
    vec3 col = tc * veil + mix(tc, hot.rgb, 0.6) * core; float al = clamp(core + veil * 0.8, 0.0, 1.0);
    for (int k = 0; k < 2; k++) { float cs = 13.0 + 9.0 * float(k); vec2 dq = q - vec2(0.0, (1.0 - along) * 26.0);       // dust
        vec2 id = floor(dq / cs); float r = h1(id + seed * 3.0 + float(k) * 31.0); vec2 o = (0.2 + 0.6 * h2(id + 3.0)) * cs;
        float spread = 5.0 + (1.0 - along) * 34.0; float s = step(0.60, r) * exp(-best * best / (spread * spread)) * smoothstep(1.9, 0.4, length(fract(dq / cs) * cs - o));
        s *= smoothstep(0.0, 0.25, along) * (0.4 + 0.6 * sin(time * 14.0 + r * 90.0)); s = max(s, 0.0); col += mix(glow.rgb, hot.rgb, r) * s; al = max(al, s); }
    vec2 h = q - bez(hu); float hd = length(h), on = smoothstep(1.08, 0.98, p) * smoothstep(0.0, 0.08, p);
    float head = exp(-hd * hd / 16.0) * 1.3 + exp(-hd / 13.0) * 0.55 + (exp(-abs(h.x) / 1.3) * exp(-abs(h.y) / 15.0) + exp(-abs(h.y) / 1.3) * exp(-abs(h.x) / 15.0)) * 0.55;
    col += mix(glow.rgb, hot.rgb, clamp(head, 0.0, 1.0)) * head * on; al = max(al, clamp(head * on, 0.0, 1.0));
    vec2 ed = min(q, res - q); float g = life * smoothstep(0.0, 24.0, min(ed.x, ed.y));
    fragColor = vec4(col, al) * g * qt_Opacity; }
