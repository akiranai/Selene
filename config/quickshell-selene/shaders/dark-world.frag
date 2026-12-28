#version 440
// dark-world.frag — a small solid planet: a surface that turns, lit from one side, with a thin
// shell of air. kind 0 = cloud bands, 1 = rock with craters; ring > 0 puts a ring round it.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o dark-world.frag.qsb dark-world.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float sz;        // item size, px (the globe fills 1/ext of it)
    float ext;
    float turn;      // radians
    float seed;
    float kind;
    float ring;
    float tilt;
    float dist;      // 0 near .. 1 far: far ones sink into the sky's colour
    vec4 deep;       // night side / sky
    vec4 body;
    vec4 lit;
    vec4 glow;       // light coming up from the clouds
};
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
    vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fb(vec3 p) { return n3(p) * 0.55 + n3(p * 2.1 + 5.0) * 0.28 + n3(p * 4.3 + 9.0) * 0.17; }
float craters(vec3 p) {                       // bowls with a raised edge
    float v = 0.0; vec3 i = floor(p);
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
        vec3 c = i + vec3(x, y, z); float k = h3(c + 1.7); if (k > 0.55) continue;
        vec3 o = c + 0.5 + 0.35 * (vec3(h3(c + 3.1), h3(c + 5.3), h3(c + 7.7)) - 0.5);
        float d = length(p - o) / (0.22 + 0.5 * k);
        v += smoothstep(1.25, 1.0, d) * smoothstep(0.72, 1.0, d) * 0.55 - smoothstep(0.95, 0.35, d) * 0.45;
    }
    return v;
}
float surface(vec3 n) {
    if (kind < 0.5) {
        float w = fb(n * vec3(2.4, 5.0, 2.4) + seed) - 0.5;
        float b = sin((n.y + w * 0.16) * 15.0 + seed * 3.0) * 0.5 + 0.5;
        float c = sin((n.y + w * 0.10) * 31.0 + seed) * 0.5 + 0.5;
        return 0.24 + 0.46 * b * b + 0.16 * c + 0.34 * w;
    }
    return 0.46 + (fb(n * 2.6 + seed) - 0.5) * 0.9 + craters(n * 2.7 + seed) * 0.42 + craters(n * 6.0 + seed) * 0.2;
}
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0 * ext; float r = length(p), e = 2.0 * ext / sz;
    float ct = cos(tilt), st = sin(tilt);
    vec3 L = normalize(vec3(0.62, -0.62, 0.42));                     // key light: up right, from the aurora
    vec3 col = vec3(0.0); float a = 0.0;
    float disc = smoothstep(1.0 + e * 0.5, 1.0 - e, r);
    if (r < 1.0 + e) {
        vec3 n = vec3(p, sqrt(max(0.0, 1.0 - r * r)));
        vec3 m = vec3(n.x * ct + n.y * st, -n.x * st + n.y * ct, n.z);
        float cu = cos(turn), su = sin(turn);
        vec3 g = vec3(m.x * cu + m.z * su, m.y, -m.x * su + m.z * cu);
        float s = fb(g * 2.2 + seed) + 0.5 * fb(g * 5.0 + seed);
        float d = dot(n, L);
        // quiet: a dark, solid body, barely a surface, one thin crescent of light
        float day = smoothstep(-0.10, 1.0, d);
        vec3 base = mix(deep.rgb * 0.9, body.rgb * 0.34, 0.45 + 0.55 * day);
        col = base * (0.90 + 0.22 * s);
        col += glow.rgb * pow(clamp(n.y, 0.0, 1.0), 2.4) * 0.10;
        float air = pow(1.0 - n.z, 5.0);
        col += mix(glow.rgb, lit.rgb, 0.55) * air * smoothstep(0.0, 0.8, d) * 1.7 + glow.rgb * pow(1.0 - n.z, 2.0) * 0.16 * day;
        col = mix(col, deep.rgb, dist * 0.45);
        a = disc; col *= disc;
    }
    // a breath of air outside the edge, only on the lit side
    float out1 = max(r - 1.0, 0.0);
    float halo = exp(-out1 * 16.0) * (1.0 - disc) * smoothstep(-0.2, 0.9, dot(p / max(r, 1e-3), L.xy)) * 0.20 * (1.0 - dist * 0.6);
    halo *= smoothstep(ext, ext * 0.9, max(abs(p.x), abs(p.y)));
    col += glow.rgb * halo; a = max(a, halo * 0.5);
    if (ring > 0.0) {
        vec2 q = vec2(p.x * ct + p.y * st, (-p.x * st + p.y * ct) / 0.24); float rr = length(q);
        float lanes = 0.45 + 0.55 * n3(vec3(rr * 26.0, seed, 0.0));
        float k = smoothstep(1.32, 1.38, rr) * smoothstep(2.02, 1.90, rr) * lanes * (1.0 - 0.85 * smoothstep(0.03, 0.0, abs(rr - 1.74)));
        float front = step(0.0, q.y);
        k *= mix(1.0 - disc, 1.0, front) * ring;
        float sh = (r < 1.0 || dot(p, L.xy) > -0.55) ? 1.0 : 0.35;   // the globe's shadow on the ring
        vec3 rc = mix(body.rgb, lit.rgb, 0.55 + 0.3 * lanes) * sh;
        col = mix(col, rc, k * 0.85); a = mix(a, 1.0, k * 0.85);
    }
    fragColor = vec4(col, a) * qt_Opacity;
}
