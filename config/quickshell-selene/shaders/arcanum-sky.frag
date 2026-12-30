#version 440
// arcanum-sky.frag — the living sky behind the window switcher. Nothing in it stands still:
// stars drift at three depths, a ring of fine lines and dust turns round the cloud sea,
// gold orbits made of dust, an aurora along the ring's edge, warm motes.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o arcanum-sky.frag.qsb arcanum-sky.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;       // seconds, never wraps while open
    vec2  res;        // item size in px
    vec2  par;        // pointer parallax, px
    vec4  skyTop;      // sky colours
    vec4  skyLow;
    vec4  haze;       // clouds, ring lines
    vec4  aurA;
    vec4  aurB;
    vec4  gold;
};
const float TAU = 6.2831853;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2  h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = p * 2.03 + 17.0; a *= 0.5; } return v; }

// one star per cell at most, fully inside it; q in px
float stars(vec2 q, float cell, float keep, float size, float seed) {
    vec2 id = floor(q / cell), f = fract(q / cell) * cell;
    float r = h1(id + seed);
    if (r > keep) return 0.0;
    vec2 c = (0.2 + 0.6 * h2(id + seed + 3.7)) * cell;
    float far = length(f - c); if (far > size * 1.4 + 0.7) return 0.0;      // nearly everywhere
    float s = size * (0.6 + 0.8 * h1(id + seed + 9.1));
    float tw = 0.62 + 0.38 * sin(time * (0.8 + 2.4 * h1(id + 5.3)) + r * 200.0);
    return smoothstep(s + 0.7, s - 0.5, far) * tw * (0.45 + 0.55 * h1(id + 1.9));
}

// a gold orbit: a thin trail of dust with gaps that slides along its ellipse
float orbit(vec2 p, vec2 c, vec2 rad, float rot, float speed, float seed, float px) {
    p -= c; float cr = cos(rot), sr = sin(rot); p = vec2(p.x * cr + p.y * sr, -p.x * sr + p.y * cr);
    vec2 e = p / rad; float l = length(e);
    float d = abs(l - 1.0) * l / max(length(e / rad), 1e-4);          // distance to the line
    if (d >= 2.0 * px) return 0.0;
    float a = atan(e.y, e.x) + time * speed;
    float len = a * max(rad.x, rad.y);
    float body = smoothstep(0.30, 0.75, vn(vec2(len * 3.2, seed)));   // where the trail is dense
    float grain = 0.35 + 0.9 * step(0.62, vn(vec2(mod(len / px * 0.45 + 4096.0, 8192.0) - 4096.0, seed + d / px * 0.8)));
    return smoothstep(2.0 * px, 0.4 * px, d) * body * grain;
}

void main() {
    vec2  uv = qt_TexCoord0;
    float px = 1.0 / res.y;
    vec2  p  = vec2((uv.x - 0.5) * res.x / res.y, uv.y);              // height = 1, centred
    vec2  q  = uv * res;
    vec2  pp = par * px;

    vec3 col = mix(skyTop.rgb, skyLow.rgb, smoothstep(0.05, 0.95, uv.y));
    // two sheets of thin cloud sliding over each other
    float c1 = fbm(p * vec2(2.1, 3.4) + vec2(time * 0.012, 0.0) + pp * 0.4);
    float c2 = fbm(p * vec2(3.6, 5.2) - vec2(time * 0.019, time * 0.004) + c1);
    col += haze.rgb * smoothstep(0.42, 0.86, c1 * 0.65 + c2 * 0.45) * (0.10 + 0.26 * uv.y);

    // the ring round the cloud sea, seen almost flat
    vec2  rc = vec2(0.02, 1.04) + pp * 0.5;
    float rt = -0.13; vec2 rp = p - rc; rp = vec2(rp.x * cos(rt) + rp.y * sin(rt), -rp.x * sin(rt) + rp.y * cos(rt));
    vec2  re = rp / vec2(1.0, 0.54);
    float r  = length(re), an = atan(re.y, re.x);
    float band = smoothstep(0.90, 1.0, r) * smoothstep(1.36, 1.20, r);

    // aurora: hangs from the outer edge of the ring, on the right
    float side = smoothstep(0.02, 0.45, p.x) * smoothstep(1.35, 0.75, p.x);
    float up   = (r - 1.24) / 0.55;
    if (side > 0.0 && up > -0.03) {
        float rays = vn(vec2(an * 17.0 + time * 0.10, time * 0.12)) * 0.65 + vn(vec2(an * 46.0 - time * 0.22, 3.0 + time * 0.2)) * 0.45;
        float aur  = smoothstep(-0.03, 0.05, up) * exp(-max(up, 0.0) * 3.4) * smoothstep(0.30, 0.95, rays) * side;
        col += mix(aurA.rgb, aurB.rgb, clamp(up * 1.6 + 0.35 * sin(an * 6.0 + time * 0.2), 0.0, 1.0)) * aur * 0.85;
    }

    // stars at three depths
    float s = stars(q + vec2(time *  3.5, 0.0) + par * 0.5, 46.0, 0.34, 0.7, 11.0) * 0.55
            + stars(q + vec2(time *  8.0, time * 0.8) + par * 1.3, 92.0, 0.42, 1.05, 23.0) * 0.85
            + stars(q + vec2(time * 17.0, time * 2.0) + par * 3.0, 210.0, 0.38, 1.5, 37.0);
    col += vec3(0.86, 0.91, 1.0) * s;

    if (r > 0.86 && r < 1.40) {
        float turn = an + time * 0.020;
        // fine lines, each brighter in some places than others
        float ln = 0.0;
        for (int i = 0; i < 7; i++) {
            float fi = float(i), ri = 0.955 + fi * 0.041 + 0.012 * sin(fi * 4.7) + 0.004 * sin(an * 3.0 + fi);
            float w = abs(r - ri) / (px * 1.5);
            if (w < 1.3) ln += smoothstep(1.3, 0.1, w) * smoothstep(0.35, 0.9, vn(vec2(turn * 5.0 + fi * 9.0, fi))) * (0.5 + 0.5 * h1(vec2(fi, 2.0)));
        }
        col += mix(haze.rgb, aurA.rgb, 0.35) * ln * 0.62;
        // dust: inner lanes run faster
        if (band > 0.0) for (int k = 0; k < 2; k++) {
            float fk = float(k), lanes = 62.0 + fk * 40.0;
            float lane = floor(r * lanes);
            float cells = 520.0 + fk * 300.0;
            float ta = (an / TAU + 0.5) + time * (0.0052 - 0.0022 * (r > 0.0 ? lane / lanes - 0.9 : 0.0) * 2.0) + h1(vec2(lane, fk)) ;
            float cellA = floor(ta * cells);
            vec2  id = vec2(mod(cellA, cells), lane + fk * 300.0);
            float own = h1(id); if (own >= 0.42) continue;      // never denser than that, see below
            vec2 o = 0.25 + 0.5 * h2(id + 4.0);
            vec2 g = vec2((fract(ta * cells) - o.x) / cells * TAU * r, (fract(r * lanes) - o.y) / lanes);
            g.y *= mix(1.0, 0.54, abs(sin(an)));
            float far = length(g); if (far >= 1.55 * px) continue;
            // clumps and gaps, denser towards the inner lanes
            float dens = smoothstep(0.30, 0.85, vn(vec2(turn * 9.0, r * 16.0 + fk * 5.0))) * mix(0.42, 0.14, smoothstep(0.95, 1.3, r));
            if (own < dens) {
                float tw = 0.55 + 0.45 * sin(time * (1.0 + 3.0 * h1(id + 8.0)) + own * 90.0);
                col += mix(vec3(0.88, 0.93, 1.0), gold.rgb, step(0.82, h1(id + 6.0))) * smoothstep(1.55 * px, 0.4 * px, far) * tw * band * (0.35 + 0.65 * h1(id + 2.0));
            }
        }
    }

    // gold orbits, sweeping far beyond the screen
    float o = orbit(p, vec2( 0.55, 1.45) + pp * 1.2, vec2(1.75, 1.18), -0.62,  0.010, 3.0, px)
            + orbit(p, vec2(-0.95, 0.95) + pp * 0.9, vec2(1.55, 0.98), -0.80, -0.008, 8.0, px) * 0.75
            + orbit(p, vec2( 0.10, 0.10) + pp * 1.5, vec2(1.42, 1.60),  0.30,  0.007, 15.0, px) * 0.6;
    col += gold.rgb * o * 0.55;

    // warm motes, close and soft
    vec2 mq = q + vec2(time * 26.0, -time * 7.0) + par * 5.0; float mc = 430.0;
    vec2 mi = floor(mq / mc); float mr = h1(mi + 71.0);
    if (mr < 0.5) {
        vec2 c = (0.2 + 0.6 * h2(mi + 73.0)) * mc; float d = length(fract(mq / mc) * mc - c);
        float b = 0.45 + 0.55 * sin(time * (0.5 + mr * 2.0) + mr * 60.0);
        col += (gold.rgb * (exp(-d * d / 160.0) * 0.45 + exp(-d * 0.055) * 0.16) + vec3(1.0, 0.95, 0.8) * smoothstep(2.4, 0.8, d)) * max(b, 0.0);
    }
    // darker corners; a grain of noise against banding
    vec2 v = uv - 0.5; col *= 1.0 - dot(v, v) * 0.55;
    col += (h1(q + fract(time)) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
