#version 440
// menu-lake.frag - the lake of the lock screen seen from above, behind every menu: what is in the sky lies in the water.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o menu-lake.frag.qsb menu-lake.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D branchA;    // r tone, g blossom or wood, a alpha
layout(binding = 2) uniform sampler2D branchB;
layout(binding = 3) uniform sampler2D moonTex;    // grey painting on black
layout(binding = 4) uniform sampler2D greys;      // 257 x 257 random greys, last row and column = first: one look-up instead of four hashes ("noise" is a reserved word: the baker renames it and it stays black)
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float phase;        // the moon: 0 new .. 0.5 full
    float aurora;       // 0..1
    float gain;
    vec2  res;
    float flood;        // opening and closing: 0 dry .. 1 the lake is everywhere
    vec2  lean;         // pointer, -1..1
    vec4  calm;         // the disc: centre x in widths, y in heights, radius in heights, how dark
    vec4  touch;        // a ring that runs out: x in heights, y in heights, 0..1, strength
    vec4  skyTop;
    vec4  skyLow;
    vec4  haze;
    vec4  shade;
    vec4  mid;
    vec4  light;
    vec4  warm;
    vec4  auroraLow;
    vec4  auroraHigh;
};
const float TAU = 6.2831853;
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2  h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return textureLod(greys, (mod(i, 256.0) + f + 0.5) / 257.0, 0.0).r; }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
float glint(vec2 p, float t) { vec2 b = vec2(fbm(p * 3.0 + t * 0.10), fbm(p * 3.0 + 9.0 - t * 0.08)) - 0.5; vec2 q = p + b * vec2(0.10, 0.035); float a = sin(q.y * 210.0 + 5.0 * vn(q * vec2(7.0, 11.0) + t * 0.3)) * 0.5 + 0.5, m = fbm(q * vec2(5.0, 24.0) + vec2(t * 0.05, -t * 0.16)); return pow(a, 3.0) * smoothstep(0.42, 0.72, m); }
float rays(float a, float wob, float fi) { return 0.62 * pow(vn(vec2(a * 22.0 + wob * 9.0, time * 0.14 + fi * 4.0)), 1.5) + 0.30 * vn(vec2(a * 57.0 - wob * 12.0, time * 0.22)); }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }

float stars(vec2 q, float cell, float keep, float size, float seed) {
    vec2 id = floor(q / cell), f = fract(q / cell) * cell; float r = h1(id + seed); if (r > keep) return 0.0;
    vec2 c = (0.2 + 0.6 * h2(id + seed + 3.7)) * cell; float big = pow(h1(id + seed + 9.1), 5.0), s = size * (0.50 + 1.05 * big);
    float tw = 0.55 + 0.45 * sin(time * (0.4 + 1.1 * h1(id + 5.3)) + r * 200.0), d = length(f - c);
    return (smoothstep(s + 0.7, s - 0.6, d) + 0.25 * big * exp(-d / (s * 2.6))) * tw * (0.25 + 0.75 * big);
}
// one petal seen from any side: soft = out of focus
float petal(vec2 d, float sz, float soft) { float yy = abs(d.y) / (sz * 0.55), xx = d.x / sz, sh = 1.0 - xx * xx - yy * yy * (1.35 - 0.6 * clamp(xx, -1.0, 1.0)) - 0.55 * smoothstep(0.25, 0.0, yy) * smoothstep(0.62, 1.0, xx); return smoothstep(-soft, 0.28 + soft, sh); }

// a branch over the water. at: its place, size in heights, u0: 0..1 inside its picture
vec4 branch(sampler2D t, vec2 u, float lod) { if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return vec4(0.0); return texture(t, u, lod); }
vec2 swayed(vec2 u, vec2 root, float sp) { if (any(lessThan(u, vec2(-0.06))) || any(greaterThan(u, vec2(1.08)))) return u;      // neither the branch nor its shadow
    float far = clamp(length(u - root) - 0.10, 0.0, 1.0);
    return u + vec2(sin(time * 0.42 * sp + u.y * 4.0), 0.7 * sin(time * 0.33 * sp + u.x * 5.0 + 1.0)) * far * far * 0.011 + (vec2(vn(u * 30.0 + time * 0.4), vn(u * 30.0 + 30.0 - time * 0.35)) - 0.5) * far * 0.0025; }
vec2 atA(vec2 p, float asp) { float hh = 0.70, ww = hh * 1.3333; return (p - vec2(asp - ww * 0.80, -hh * 0.17) - lean * 0.010) / vec2(ww, hh); }
vec2 atB(vec2 p, float asp) { float hh = 0.70, ww = hh * 1.3333; return (p - vec2(-ww * 0.30, 0.635) + lean * -0.014) / vec2(ww, hh); }
vec3 wear(vec3 c, vec4 h, float edge, float glow) {
    float al = max(h.a, 0.02), t = clamp(h.r / al, 0.0, 1.0), bl = clamp(h.g / al, 0.0, 1.0);
    vec3 bloom = mix(mix(shade.rgb, mid.rgb, 0.70), mix(light.rgb, warm.rgb, 0.10), smoothstep(0.38, 1.0, t)) * (0.34 + 0.60 * glow);
    vec3 wood = mix(shade.rgb * 0.45, mix(mid.rgb, haze.rgb, 0.4) * 0.6, t * 1.4) + mix(haze.rgb, light.rgb, 0.5) * edge * 0.45 * glow;
    return mix(c, mix(wood, bloom, bl), h.a);
}
void main() {
    float asp = res.x / res.y; vec2 p = vec2(qt_TexCoord0.x * asp, qt_TexCoord0.y), C = vec2(calm.x * asp, calm.y);
    vec2 dc = p - C; float rc = length(dc), out_ = smoothstep(calm.z * 0.95, calm.z * 2.1, rc);
    // the water: long slow swell, a little ripple, rings from the disc and from what was chosen
    vec2 swell = vec2(vn(p * 2.6 + vec2(time * 0.09, -time * 0.05)), vn(p * 2.6 + vec2(40.0 - time * 0.06, time * 0.08))) - 0.5;
    vec2 rip = vec2(vn(p * vec2(9.0, 15.0) + vec2(time * 0.22, time * 0.13)), vn(p * vec2(9.0, 15.0) + vec2(-time * 0.17, 20.0 + time * 0.20))) - 0.5;
    float line = 0.0, bend = 0.0;
    for (int i = 0; i < 3; i++) { float f = fract(time / 15.0 + float(i) / 3.0), rr = calm.z * 1.02 + 0.80 * f, w = (rc - rr) / (0.0035 + 0.0055 * f); if (abs(w) > 4.0) continue; float k = (1.0 - f) * (1.0 - f) * smoothstep(0.0, 0.10, f) * (0.55 + 0.45 * vn(dc / max(rc, 1e-4) * 1.9 + vec2(float(i) * 9.0, time * 0.1))); line += exp(-w * w) * k; bend += -w * exp(-w * w) * k; }
    vec2 dt = p - touch.xy; float rt = length(dt), tb = 0.0;
    if (touch.z > 0.0 && touch.z < 1.0) for (int i = 0; i < 3; i++) { float f = clamp(touch.z * 1.25 - 0.12 * float(i), 0.0, 1.0), w = (rt - 0.62 * f) / (0.004 + 0.008 * f), k = pow(1.0 - f, 1.6) * smoothstep(0.0, 0.05, f) * touch.w * (1.0 - 0.25 * float(i)); line += 1.5 * exp(-w * w) * k; tb += -w * exp(-w * w) * k; }
    vec2 s = p + swell * 0.050 + rip * 0.012 + dc / max(rc, 0.01) * bend * 0.012 + dt / max(rt, 0.01) * tb * 0.012 - lean * 0.006;

    // the sky lying in it
    float far = length((qt_TexCoord0 - vec2(0.5)) * vec2(1.0, 0.85)) * 1.6, deep = fbm(s * 1.1 + vec2(time * 0.006, 3.0));
    vec3 c = mix(skyTop.rgb, skyLow.rgb, clamp(0.10 + 0.75 * far * far * (0.45 + deep), 0.0, 1.0)); c += haze.rgb * 0.10 * far * smoothstep(0.35, 0.8, deep);
    vec2 cq = s * vec2(1.25, 2.3) + vec2(time * 0.012, time * 0.004); vec2 cw = vec2(fbm(cq + 5.0), fbm(cq + 11.0)) - 0.5; float cl = 0.80 * fbm(cq + cw * 0.7) + 0.20 * fbm(cq * 4.0 + cw * 2.0 + 31.0), body = smoothstep(0.40, 0.78, cl);
    float up = body > 0.0 ? smoothstep(0.46, 0.76, fbm(cq + cw * 0.7 + vec2(-0.05, 0.11))) : 0.0;      // light from the moon's side
    c = mix(c, mix(mix(shade.rgb, mid.rgb, 0.45), mix(mid.rgb, haze.rgb, 0.55), clamp(body - up * 0.6, 0.0, 1.0)), body * 0.50 * (0.25 + 0.75 * out_));
    float st = stars(s * 1080.0, 46.0, 0.42, 0.9, 1.0) * 0.8 + stars(s * 1080.0, 150.0, 0.55, 1.6, 2.0); c += mix(light.rgb, vec3(1.0), 0.4) * st * (1.0 - 0.75 * body) * (0.35 + 0.65 * out_);

    // tonight's moon, further down; the glitter of its path is that of the aurora too, and it is dear: once, and only where one of them is
    vec2 M = vec2(0.165 * asp, 0.235), dm = p - lean * 0.004 - M; float R = 0.082, r = length(dm) / R, illum = 0.35 + 0.65 * (0.5 - 0.5 * cos(phase * TAU));
    float path = exp(-length((p - M) * vec2(3.4, 1.5)) * 2.4) * 0.42 * illum * smoothstep(0.95, 1.15, r), shine = path > 0.002 ? glint(p, time) : -1.0;

    // aurora: a torn crown round the disc, its foot sharp, its light running outwards in rays, cut by the ripple
    if (aurora > 0.0) { vec2 da = s - C; da.y *= 1.12; float ra = length(da), an = atan(da.y, da.x); vec3 au = vec3(0.0);
        for (int i = 0; i < 2; i++) { float fi = float(i); vec2 dir = vec2(cos(an), sin(an)); float wob = fbm(dir * (1.3 + 0.5 * fi) + vec2(time * 0.020 + fi * 9.0, -time * 0.014));
            float foot = calm.z * (1.16 + 0.40 * fi) + (wob - 0.42) * 0.70, v = (ra - foot) / (0.42 + 0.25 * wob); if (v <= -0.16) continue;
            float part = smoothstep(0.36, 0.74, 0.55 * fbm(dir * 0.95 + vec2(fi * 5.0 - time * 0.012, time * 0.010 + 2.0)) + 0.45 * (0.5 + 0.5 * cos(2.0 * an + 1.6 + fi * 1.3 - time * 0.021 + 3.0 * (wob - 0.5))));     // two wandering bands, never none
            if (part <= 0.0) continue;
            float bendy = an + 0.10 * wob + 0.05 * v, ray = 0.62 + rays(bendy, wob, fi); if (an > 2.94) ray = mix(ray, 0.62 + rays(bendy - TAU, wob, fi), smoothstep(2.94, 0.5 * TAU, an));      // the angle starts over at the left: no cut there
            float g = smoothstep(-0.16, 0.10, v) * exp(-max(v, 0.0) * 1.75); vec3 k = mix(auroraLow.rgb, mix(auroraHigh.rgb, haze.rgb, 0.45) * 1.25, smoothstep(0.08, 0.70, v)); au += (k * ray + light.rgb * 0.20 * exp(-pow((v - 0.02) / 0.09, 2.0))) * g * part * (1.0 - 0.30 * fi); }
        if (au.r + au.g + au.b > 0.002) { if (shine < 0.0) shine = glint(p, time); c += au * aurora * (0.60 + 0.42 * shine) * (1.0 - 0.45 * body); } }

    // it lies perfectly still, only its path of light glitters
    c += (light.rgb * 0.22 * exp(-max(r - 1.0, 0.0) * 1.5) + haze.rgb * 0.20 * exp(-max(r - 1.0, 0.0) * 0.45)) * illum;
    if (r < 1.08) { vec2 q = dm / R; float z = sqrt(max(1.0 - r * r, 0.0)), an = phase * TAU, sun = q.x * sin(an) - z * cos(an), lit = smoothstep(-0.05, 0.30, sun), t = texture(moonTex, 0.5 + q * 0.4925).r; vec3 mc = mix(light.rgb * 0.62, mix(light.rgb, vec3(1.0, 0.985, 0.95), 0.6), smoothstep(0.25, 0.97, t)); c = mix(c, mc, smoothstep(1.008, 0.985, r) * lit * 0.96); }
    if (path > 0.002) c += mix(haze.rgb, light.rgb, 0.7) * shine * path;

    c += mix(haze.rgb, light.rgb, 0.6) * line * 0.24;

    // petals resting on the water, turning round the disc with it, each with its shadow
    for (int i = 0; i < 3; i++) { float fi = float(i), cell = 0.088 + 0.034 * fi; vec2 w = rot(time * (0.0042 - 0.0008 * fi) + fi) * (dc + swell * 0.020) / cell + fi * 17.3, id = floor(w); float k = h1(id + fi * 9.0); if (k > 0.45) continue;
        vec2 d = (fract(w) - 0.5 - 0.34 * (h2(id) - 0.5) - 0.05 * vec2(sin(time * 0.3 + k * 50.0), cos(time * 0.24 + k * 70.0))) * cell * 1080.0; if (dot(d, d) > 576.0) continue;      // neither it nor its shadow
        float dense = 0.03 + 0.42 * smoothstep(0.50, 0.74, fbm(id * 0.17 + 3.0 + fi)); if (k > dense) continue;
        float an = h1(id + 3.0) * TAU + 0.25 * sin(time * 0.22 + k * 90.0), sz = 3.0 + 6.5 * pow(h1(id + 2.0), 1.8); mat2 m = rot(an); float keep = smoothstep(calm.z * 0.93, calm.z * 1.18, rc);
        c *= 1.0 - 0.20 * petal(m * (d - vec2(1.5, 3.0)), sz * 1.5, 0.9) * keep; vec2 e = m * d; float lit = 0.62 + 0.34 * smoothstep(-0.9, 0.9, e.x / sz) + 0.20 * (h1(id + 8.0) - 0.5);
        c = mix(c, mix(mix(mid.rgb, light.rgb, 0.45), mix(light.rgb, warm.rgb, 0.16), lit) * (0.52 + 0.42 * exp(-length(p - M) * 0.9)), petal(e, sz, 0.02) * 0.94 * keep); }

    // the branches above: first their shadow on the water, then they themselves
    vec2 ua = swayed(atA(p, asp), vec2(1.0, 0.1), 1.0), ub = swayed(atB(p, asp), vec2(0.0, 0.6), 0.85), sh = vec2(0.045, -0.060);
    float dark = max(branch(branchA, ua + sh, 3.6).a, branch(branchB, ub + sh, 3.8).a); c = mix(c, shade.rgb * 0.30, dark * 0.50);
    vec4 hb = branch(branchB, ub, 0.0), ha = branch(branchA, ua, 0.0); vec2 toM = normalize(M - p) * 0.0035;
    float ga = 0.42 + 0.75 * exp(-length(p - vec2(asp * 0.80, 0.10)) * 1.5), gb = 0.42 + 0.75 * exp(-length(p - vec2(asp * 0.06, 0.62)) * 1.6);
    c = wear(c, hb, clamp(hb.a - branch(branchB, ub + toM, 0.0).a, 0.0, 1.0), gb); c = wear(c, ha, clamp(ha.a - branch(branchA, ua + toM, 0.0).a, 0.0, 1.0), ga);

    // fireflies over the edges, a few petals falling close by
    for (int i = 0; i < 2; i++) { float fi = float(i), cell = 0.20 - 0.05 * fi; vec2 q = p / cell + vec2(sin(time * 0.05 + fi) * 0.5, -time * 0.012 * (1.0 + fi)) + fi * 13.7, id = floor(q); float k = h1(id + fi * 3.0); if (k < 0.74) continue; vec2 o = 0.5 + 0.30 * vec2(sin(time * 0.33 + k * 70.0), cos(time * 0.27 + k * 50.0)); float d = length(fract(q) - o) * cell * 1080.0, tw = pow(0.5 + 0.5 * sin(time * (0.5 + k) + k * 90.0), 2.0); c += warm.rgb * tw * (exp(-d * d / 3.6) + 0.20 * exp(-d / 8.0)) * out_ * 0.85; }
    { float cell = 0.46; vec2 q = (p + vec2(time * 0.016 + 0.02 * sin(time * 0.4), -time * 0.030)) / cell, id = floor(q); float k = h1(id + 4.0); if (k < 0.42) { vec2 d = (fract(q) - 0.5 - 0.25 * (h2(id) - 0.5)) * cell * 1080.0; float an = time * (0.3 + k) + k * 30.0, turn = 0.35 + 0.65 * abs(sin(time * 0.5 + k * 20.0)); d = rot(an) * d; d.y /= turn; c = mix(c, mix(mid.rgb, light.rgb, 0.80), petal(d, 15.0, 0.80) * 0.34 * out_); } }

    // the disc has to be read: the water under and around it is dark and quiet
    c = mix(c, mix(skyTop.rgb, skyLow.rgb, 0.22), calm.w * (0.74 * smoothstep(calm.z * 1.06, calm.z * 0.90, rc) + 0.28 * exp(-pow(max(rc - calm.z, 0.0) / (calm.z * 0.55), 2.0)) * smoothstep(calm.z * 0.90, calm.z, rc)));      // a hard step here drew a thin circle inside the clock
    c *= (1.0 - 0.30 * pow(length((qt_TexCoord0 - 0.5) * vec2(1.05, 1.0)) * 1.28, 3.0)) * gain; c += (h1(p * res.y + fract(time)) - 0.5) / 255.0;
    // the water spreads from the disc and flows back into it, with a bright wet edge
    float al = 1.0;
    if (flood < 1.0) { float reach = length(vec2(max(C.x, asp - C.x), max(C.y, 1.0 - C.y))) + 0.35, e = rc + (fbm(p * 3.4 + 7.0) - 0.5) * 0.26 + (vn(p * 17.0) - 0.5) * 0.030, edge = flood * reach - 0.12;
        al = smoothstep(edge + 0.015, edge - 0.055, e); float rim = exp(-pow((e - edge + 0.050) / 0.022, 2.0)) + 0.40 * exp(-pow((e - edge + 0.13) / 0.020, 2.0)); c += mix(auroraLow.rgb, light.rgb, 0.65) * rim * 0.50 * smoothstep(0.0, 0.08, flood) * (1.0 - flood * 0.5); }
    fragColor = vec4(c * al, al) * qt_Opacity;
}
