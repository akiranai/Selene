#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// cloud-heart.frag — the heart of the clouds: a well of light the comets rise from.
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; float flare; float ratio; vec4 deep; vec4 mid; vec4 light; vec4 glow; vec4 hot; };
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
// distance to the card outline, in card widths (hh = half height, bevels at 16 % of the height)
float hexa(vec2 p, float hh) { p = abs(p); vec2 n = normalize(vec2(hh * 0.32, 0.5)); return max(p.x - 0.5, dot(p - vec2(0.0, hh), n)); }
void main() {
    vec2 p = (qt_TexCoord0 - vec2(0.5, 0.62)) * vec2(2.0, 2.0 / ratio); vec3 c = vec3(0.0); float a = 0.0;      // width = 2
    vec2 f = vec2(p.x, p.y / 0.36); float r = length(f), an = atan(f.y, f.x), br = 0.85 + 0.15 * sin(time * 0.7), fl = flare;
    vec2 e = min(qt_TexCoord0, 1.0 - qt_TexCoord0); float gu = smoothstep(0.0, 0.12, min(e.x, e.y));
    float swirl = fbm(vec2(an * 1.2 + log(r + 0.12) * 2.4 - time * 0.13, r * 2.4)) ; float seam = smoothstep(3.14, 2.7, abs(an)); swirl = mix(0.5, swirl, seam);
    float pool = exp(-r * 2.6) * (0.55 + 0.8 * swirl) * (0.62 + 0.8 * fl) * br;
        c += mix(glow.rgb, hot.rgb, clamp(pool * 1.1, 0.0, 1.0)) * pool; a = pool * 0.7;
            float up = max(-p.y, 0.0), wd = 0.055 + up * 0.20, beam = exp(-p.x * p.x / (wd * wd)) * exp(-up * (3.0 - 1.4 * fl)) * smoothstep(0.03, -0.03, p.y);
            beam *= 0.35 + 0.75 * fbm(vec2(p.x * 9.0 / (0.4 + up), p.y * 2.0 + time * 0.55)); c += mix(glow.rgb, hot.rgb, 0.35) * beam * (0.75 + 0.6 * fl); a = max(a, beam * 0.6);
            float eye = exp(-r * r * 90.0); c += hot.rgb * eye * 0.9; a = max(a, eye * 0.8);
        for (int k = 0; k < 2; k++) { float cs = 0.10 + 0.05 * float(k); vec2 g = vec2(p.x + sin(p.y * 9.0 + time) * 0.02, p.y + time * (0.050 + 0.03 * float(k))); vec2 id = floor(g / cs); float h = h1(id + float(k) * 7.0);
            vec2 o = (0.2 + 0.6 * h2(id)) * cs; float s = step(0.66, h) * smoothstep(0.008, 0.002, length(fract(g / cs) * cs - o)) * exp(-abs(p.x) * 5.0) * smoothstep(0.12, -0.05, p.y) * (0.5 + 0.5 * sin(time * 2.0 + h * 60.0)); c += mix(glow.rgb, hot.rgb, 0.7) * s; a = max(a, s); }
    fragColor = vec4(c, clamp(a, 0.0, 1.0)) * gu * qt_Opacity; }
