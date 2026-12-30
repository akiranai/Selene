#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// card-birth.frag — arrival: a star, liquid light gathering into the card's shape, then the picture melting
// free from the top behind a hot edge. Leaving: a wave sweeps the card and carries it off as dust.
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float birth; float burst; float seed; float hh; vec2 org; vec2 span; vec2 dir; vec4 deep; vec4 glow; vec4 hot; };
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
// distance to the card outline, in card widths (hh = half height, bevels at 16 % of the height)
float hexa(vec2 p, float hh) { p = abs(p); vec2 n = normalize(vec2(hh * 0.32, 0.5)); return max(p.x - 0.5, dot(p - vec2(0.0, hh), n)); }
void main() {
    vec2 uv = qt_TexCoord0, p = uv * span - org; float d = hexa(p, hh);
    vec2 e = min(uv, 1.0 - uv) * span; float gu = smoothstep(0.0, 0.14, min(e.x, e.y));
    vec3 col = vec3(0.0); float a = 0.0;
    if (burst > 0.0) {
        float b = burst, front = dot(p, dir) * 0.30 + (fbm(p * 3.2 + seed) - 0.5) * 0.75 + 0.5;
        float age = b * 1.75 - 0.10 - front;                                           // >0 : the wave has passed
        float stay = smoothstep(0.02, -0.02, age); vec4 c = texture(source, uv);
        col = c.rgb * stay; a = c.a * stay;
        float in0 = smoothstep(0.01, -0.01, d), hotl = exp(-abs(age) * 34.0) * in0, warm = exp(-max(-age, 0.0) * 7.0) * step(age, 0.0) * in0;
        col += glow.rgb * warm * 0.42 + mix(glow.rgb, hot.rgb, 0.75) * hotl; a = max(a, hotl);
        if (age > 0.0) for (int k = 0; k < 3; k++) {                                    // the picture itself, in grains
            float cs = 0.021 + 0.011 * float(k), sp = 0.55 + 0.75 * float(k), ag = min(mix(age, max(b * 1.75 - 0.60 - dot(p, dir) * 0.30, 0.0), smoothstep(0.0, 0.22, age)), 1.2);
            vec2 cu = vec2(vn(p * 1.5 + seed + float(k) * 3.0), vn(p * 1.5 + 21.0 + seed)) - 0.5;
            vec2 s = p - (dir * 0.85 + vec2(0.0, -0.30)) * ag * ag * sp - cu * ag * 0.55; vec2 id = floor(s / cs); vec2 mid = (id + 0.5) * cs;
            float r = h1(id + seed + float(k) * 13.0), in1 = step(hexa(mid, hh), 0.0); vec2 o = (h2(id + 4.0) - 0.5) * 0.5 * cs;
            float sz = max(cs * mix(0.46, 0.26, smoothstep(0.0, 0.12, ag)) * (1.0 - smoothstep(0.10 + 0.4 * r, 0.40 + 0.7 * r, ag)), 1e-5);      // never 0: a grain that was gone filled its whole square
            float g = in1 * step(mix(0.10, 0.62, smoothstep(0.0, 0.30, ag)), h1(id * 1.7 + 5.0)) * smoothstep(sz, sz * 0.35, length(s - mid - o));
            vec3 pc = texture(source, (mid + org) / span).rgb; vec3 gc = mix(pc * 1.3 + glow.rgb * 0.25, mix(glow.rgb, hot.rgb, r), smoothstep(0.0, 0.35, ag));
            col += gc * g * 0.85; a = max(a, g * 0.85); }
        float sm = smoothstep(0.45, 0.8, fbm(p * 2.6 - dir * b * 1.8 + seed)) * smoothstep(0.0, 0.2, age) * smoothstep(0.9, 0.3, age) * exp(-max(d, 0.0) * 7.0);
        col += glow.rgb * sm * 0.26; a = max(a, sm * 0.2);
        fragColor = vec4(col, clamp(a, 0.0, 1.0)) * gu * smoothstep(1.0, 0.82, b) * qt_Opacity; return;
    }
    float q = birth, r = length(p);
    // light drawn in from around, then the star
    float gather = smoothstep(0.0, 0.10, q) * smoothstep(0.40, 0.22, q);
    if (gather > 0.0) {
        float an = atan(p.y, p.x) + 2.2 * r - q * 7.0, arms = pow(0.5 + 0.5 * sin(an * 5.0 + fbm(p * 3.0 + seed) * 5.0), 5.0);
        float in2 = arms * exp(-r * 3.2) * smoothstep(0.02, 0.25, r); col += glow.rgb * in2 * gather * 0.8; a = max(a, in2 * gather * 0.6);
        float s = exp(-abs(p.x) * 62.0) * exp(-abs(p.y) * 4.2) + exp(-abs(p.y) * 62.0) * exp(-abs(p.x) * 5.6) + 0.35 * exp(-abs(abs(p.x) - abs(p.y)) * 60.0) * exp(-r * 13.0) + exp(-r * 9.0) * 0.8 + exp(-r * r * 160.0);
        col += mix(glow.rgb, hot.rgb, clamp(s * 1.2, 0.0, 1.0)) * s * gather; a = max(a, clamp(s * gather, 0.0, 1.0));
    }
    float fill = smoothstep(0.16, 0.40, q), cond = (1.0 - fill) * 0.42;                  // the shape gathers from its middle
    float shape = smoothstep(0.012, -0.012, d + cond + (fbm(p * 4.0 + seed + q * 3.0) - 0.5) * 0.34 * (1.0 - fill));
    float m = smoothstep(0.34, 1.0, q); float y = (p.y + hh) / (2.0 * hh);
    float line = mix(-0.16, 1.16, m) , rag = (fbm(vec2(p.x * 3.6 + seed, p.y * 2.0 - q * 4.0)) - 0.5) * 0.30 + (vn(vec2(p.x * 17.0 + seed, q * 11.0)) - 0.5) * 0.045;
    float s0 = y + rag - line;                                                       // >0 : still light
    float below = mix(smoothstep(-0.004, 0.012, s0), 1.0 - smoothstep(0.55, 1.0, q), smoothstep(-0.005, 0.02, d));
    vec4 c = texture(source, uv) * (1.0 - below) * step(0.34, q);
    float heat = exp(-max(-s0, 0.0) * 9.0) * step(0.34, q);
    col += mix(c.rgb, c.rgb * 0.5 + glow.rgb * c.a, heat * 0.72 * smoothstep(0.02, -0.005, d)); a = max(a, c.a);
    // liquid light: slow folds, deeper colour far from the edge, a bright skin
    vec2 w = vec2(fbm(p * 2.2 + vec2(0.0, -q * 2.4) + seed), fbm(p * 2.2 + 7.0 + seed)); float fold = fbm(p * vec2(2.8, 1.7) + w * 2.4 - vec2(0.0, q * 3.0));
    float skin = exp(-abs(d + cond) * 17.0), nearl = exp(-max(s0, 0.0) * 6.5) * step(0.34, q);
    float v1 = pow(1.0 - abs(fold * 2.0 - 1.0), 9.0), v2 = pow(1.0 - abs(fbm(p * vec2(5.5, 3.2) + w * 3.4 + vec2(3.0, q * 4.0)) * 2.0 - 1.0), 12.0);
    float hotm = smoothstep(0.30, 0.16, m + q * 0.12) * smoothstep(0.9, 0.0, r);
    float L = clamp(0.10 + 0.16 * fold + v1 * 0.50 + v2 * 0.30 + skin * 0.75 + nearl * nearl * 0.85 + hotm * 0.55, 0.0, 1.0);
    vec3 lq = mix(deep.rgb * 0.55, mix(deep.rgb, glow.rgb, 0.75), smoothstep(0.05, 0.40, L)); lq = mix(lq, glow.rgb * 1.08, smoothstep(0.32, 0.62, L)); lq = mix(lq, hot.rgb, smoothstep(0.60, 1.0, L));
    lq = mix(mix(glow.rgb * 0.8, hot.rgb, hotm * 0.5), lq, smoothstep(0.35, 1.0, fill)); float lm = shape * below * fill; col = col * (1.0 - lm * 0.97) + lq * lm * 0.97; a = max(a, lm * 0.97);
    float seam = exp(-abs(s0) * 60.0) * step(0.34, q) * smoothstep(0.012, -0.012, d) * smoothstep(1.0, 0.93, q); col += hot.rgb * seam * 0.9; a = max(a, seam);
    float bloom = (exp(-max(d + cond, 0.0) * 6.0) * 0.50 + exp(-max(d + cond, 0.0) * 22.0) * 0.45) * (1.0 - shape) * fill * smoothstep(-0.35, 0.10, s0) * smoothstep(1.0, 0.8, q);
    col += glow.rgb * bloom; a = max(a, bloom * 0.6);
    for (int k = 0; k < 2; k++) { float cs = 0.085 + 0.05 * float(k);                     // sparks thrown up from the melting edge
        vec2 g = p + vec2(sin(p.y * 7.0 + q * 9.0) * 0.04, q * (1.5 + float(k) * 0.7)); vec2 id = floor(g / cs); float rr = h1(id + seed + float(k) * 5.0);
        vec2 o = (0.25 + 0.5 * h2(id + 1.0)) * cs; float z = 0.006 + 0.008 * h1(id + 8.0);
        float s = step(0.60, rr) * smoothstep(z * 1.8, z * 0.3, length(fract(g / cs) * cs - o)) * exp(-max(-s0, 0.0) * 4.5) * step(s0, 0.0) * exp(-max(d, 0.0) * 9.0) * step(0.36, q) * smoothstep(1.0, 0.85, q);
        col += mix(glow.rgb, hot.rgb, 0.7) * s * 1.2; a = max(a, s); }
    fragColor = vec4(col, clamp(a, 0.0, 1.0)) * mix(gu, 1.0, smoothstep(0.9, 1.0, q)) * qt_Opacity; }
