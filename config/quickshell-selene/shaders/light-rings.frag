#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// light-rings.frag — the wave of light when a card is chosen: one brushed front with light behind it, a fine
// marked ring turning inside, shards and dust thrown outwards.
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float p; vec4 deep; vec4 glow; vec4 hot; };
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
// distance to the card outline, in card widths (hh = half height, bevels at 16 % of the height)
float hexa(vec2 p, float hh) { p = abs(p); vec2 n = normalize(vec2(hh * 0.32, 0.5)); return max(p.x - 0.5, dot(p - vec2(0.0, hh), n)); }
void main() {
    vec2 q = (qt_TexCoord0 - 0.5) * 2.0; float r = length(q), an = atan(q.y, q.x); vec2 u = q / max(r, 1e-3);
    float ex = 1.0 - pow(1.0 - p, 3.0), R = 0.10 + 0.84 * ex, f = pow(1.0 - p, 1.3); vec3 c = vec3(0.0); float a = 0.0;
    float n1 = fbm(u * 2.6 + vec2(p * 1.2, 0.0)), n2 = fbm(u * 9.0 + vec2(r * 7.0, p * 3.0));            // seamless round the circle
    float Rr = R, d = r - Rr, sweep = smoothstep(0.30, 0.72, n1);
    float thick = 0.004 + 0.030 * sweep * (1.0 - ex * 0.6);
    float brush = smoothstep(0.004, -0.001, d) * exp(-max(-d, 0.0) / thick) * (0.35 + 1.0 * n2);                    // hard outside, brushed inside
    float lip = exp(-d * d / 0.000006) * sweep * sweep; float air = exp(-max(d, 0.0) * 28.0) * step(0.0, d) * 0.20 * sweep;
    c += mix(glow.rgb, hot.rgb, clamp(brush * 0.65, 0.0, 1.0)) * brush * sweep * 1.05 + hot.rgb * lip * 0.85 + glow.rgb * air; a += brush * sweep * 0.75 + lip;
    float wake = smoothstep(Rr, Rr * 0.15, r) * 0.0 + smoothstep(0.0, 1.0, r / Rr) * smoothstep(0.0, -0.05, d);                    // light left behind, strongest near the front
    float fog = pow(wake, 3.0) * (0.35 + 0.9 * fbm(q * 4.0 / (0.5 + ex) + 3.0)); c += mix(deep.rgb, glow.rgb, 0.75) * fog * 0.26; a += fog * 0.10;
    float R2 = 0.05 + 0.50 * (1.0 - pow(1.0 - clamp(p * 1.15 - 0.10, 0.0, 1.0), 2.6)), d2 = r - R2, tn = an + p * 1.1;                       // the marked ring
    float mk = smoothstep(0.0022, 0.0008, abs(d2)) * 0.8 + smoothstep(0.0016, 0.0006, abs(d2 + 0.030)) * 0.45
             + smoothstep(0.012, 0.010, abs(d2 + 0.015)) * smoothstep(0.10, 0.05, abs(fract(tn / 6.2831853 * 60.0) - 0.5)) * 0.6
             + smoothstep(0.020, 0.018, abs(d2 + 0.015)) * smoothstep(0.035, 0.015, abs(fract(tn / 6.2831853 * 12.0) - 0.5)) * 0.9;
    mk *= smoothstep(0.02, 0.18, p); c += mix(glow.rgb, hot.rgb, 0.5) * mk; a += mk * 0.8;
    float rn = fbm(u * 7.0 + 11.0), rf = fbm(u * 26.0 + 5.0);                                                       // thin rays, seamless round the circle
    float ray = smoothstep(0.52, 0.80, rn) * smoothstep(0.50, 0.85, rf) * smoothstep(0.02, 0.12, r) * smoothstep(R * 1.12, R * 0.35, r) * pow(1.0 - p, 1.4);
    c += mix(glow.rgb, hot.rgb, 0.4) * ray * 0.8; a += ray * 0.3;
    for (int k = 0; k < 2; k++) { float cs = 0.030 + 0.018 * float(k); vec2 g = q / (0.35 + 0.9 * ex) ; vec2 id = floor(g / cs); float h = h1(id + float(k) * 9.0);  // dust
        vec2 o = (0.2 + 0.6 * h2(id + 3.0)) * cs; float s = step(0.72, h) * smoothstep(0.0042, 0.0008, length(fract(g / cs) * cs - o)) * exp(-abs(d + 0.06) * 9.0) * (0.4 + 0.6 * sin(p * 30.0 + h * 70.0));
        s = max(s, 0.0); c += mix(glow.rgb, hot.rgb, h) * s; a += s; }
    float fl = exp(-r * 5.5) * pow(1.0 - p, 4.0) * 0.9; c += mix(glow.rgb, hot.rgb, 0.5) * fl; a += fl * 0.7;
    fragColor = vec4(c, clamp(a, 0.0, 1.0) * 0.8) * f * smoothstep(1.0, 0.94, r) * qt_Opacity; }
