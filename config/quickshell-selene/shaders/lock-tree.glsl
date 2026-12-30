// The night of the lock screen, baked twice from here: lock-tree.frag as it was painted, lock-tree-light.frag (LIGHT 1) for battery and
// "Lighter scenes". The light one leaves out what nobody can see and reads the soft noise from a table. After a change bake both.
// lock-tree.frag — an old blossoming tree before the moon, mirrored in still water.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lock-tree.frag.qsb lock-tree.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D clouds;     // grey painting on black
layout(binding = 2) uniform sampler2D hills;      // the tree: r tone, g blossom or wood, b how thick the crown is there, a alpha
layout(binding = 3) uniform sampler2D moonTex;    // grey painting on black
layout(binding = 4) uniform sampler2D farHills;   // grey painting with real alpha
#if LIGHT
layout(binding = 5) uniform sampler2D greys;      // 257 x 257 random greys: one look-up instead of four hashes (see menu-lake.frag)
#endif
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float moonR;        // radius, in heights
    float phase;        // 0 new .. 0.5 full
    float dawn;         // unlocking: the light swells
    float moonFit;      // share of the moon picture the disc fills
    float open;         // unlocking: 0..1 the scene parts and lets the desktop through
    float gain;         // brightness from the settings, 1 = as painted
    vec2  res;
    vec2  moonAt;       // x in widths, y in heights
    vec2  seat;         // where the sleeper floats: x in widths, y in heights
    vec4  skyTop;
    vec4  skyLow;
    vec4  haze;
    vec4  shade;
    vec4  mid;
    vec4  light;
    vec4  warm;
    vec4  air;          // rain, snow, season, next season (0 blossom, 1 summer, 2 autumn, 3 winter; share of the next in more.w)
    vec4  more;         // shooting star 0..1, asleep 0..1 (nothing falls any more), free, share of the next season
    vec4  mood;         // fog, wind 0..1, how far the wind has carried the petals (heights), cloud
    float rainTime;     // seconds, starts over every ten minutes: fast things need the digits
    vec4  beats;        // music: four rings on their way out, 0..1 each (1 = gone)
};
const float TAU = 6.2831853;
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2  h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
#if LIGHT
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return textureLod(greys, (mod(i, 256.0) + f + 0.5) / 257.0, 0.0).r; }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 3; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.875; }
float fbm2(vec2 p) { return (vn(p) + 0.5 * vn(mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0)) / 1.5; }      // for what only bends something else
#else
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
#define fbm2 fbm
#endif

vec3 seasonLo(float k) { return k < 0.5 ? mix(shade.rgb, mid.rgb, 0.62) : k < 1.5 ? vec3(0.025, 0.125, 0.125) : k < 2.5 ? vec3(0.23, 0.045, 0.07) : mix(shade.rgb, mid.rgb, 0.80); }
vec3 seasonHi(float k) { return k < 0.5 ? mix(light.rgb, warm.rgb, 0.16) : k < 1.5 ? vec3(0.50, 0.80, 0.58) : k < 2.5 ? vec3(1.0, 0.52, 0.27) : vec3(0.93, 0.96, 1.0); }
float winter() { return max(air.y, mix(step(2.5, air.z), step(2.5, air.w), more.w)); }
float stars(vec2 q, float cell, float keep, float size, float seed) {
    vec2 id = floor(q / cell), f = fract(q / cell) * cell; float r = h1(id + seed);
    if (r > keep) return 0.0;
    vec2 c = (0.2 + 0.6 * h2(id + seed + 3.7)) * cell; float big = pow(h1(id + seed + 9.1), 5.0), s = size * (0.50 + 1.05 * big);
    float tw = 0.60 + 0.40 * sin(time * (0.4 + 1.3 * h1(id + 5.3)) + r * 200.0), d = length(f - c);
    return (smoothstep(s + 0.7, s - 0.6, d) + 0.22 * big * exp(-d / (s * 2.4))) * tw * (0.22 + 0.78 * big + 0.25 * h1(id + 1.9));
}

// four points that lie together share the steps of their textures: where one of them needs a picture all four have to read it, or single points come out wrong (other ones on every chip)
float four(float need) { need = max(need, abs(dFdx(need))); return max(need, abs(dFdy(need))); }

// sky, stars and moon, shared by the three places. rise: how low the haze sits
vec3 sky(vec2 p, float hz) {
    float asp = res.x / res.y, up = clamp(p.y / hz, 0.0, 1.0); vec2 m = vec2(moonAt.x * asp, moonAt.y), dm = p - m; float r = length(dm) / moonR;
    float illum = 0.5 - 0.5 * cos(phase * TAU), pow1 = 0.35 + 0.65 * illum;
    vec3 c = mix(skyTop.rgb, skyLow.rgb, pow(up, 1.5)); c += haze.rgb * 0.40 * pow(up, 5.0);
    // milky way: a wide quiet band
    float band = dot(p - vec2(asp * 0.30, 0.18), normalize(vec2(0.52, 1.0)));
    float mw = exp(-band * band * 34.0) * (abs(band) < (LIGHT == 1 ? 0.40 : 0.50) ? smoothstep(0.30, 0.78, fbm(p * vec2(3.0, 3.6) + 4.0)) : 0.0);
    // thin mist on the night wind: it drifts the way the petals fly, and changes its shape on the way
    if (abs(band) < 0.90) {
        vec2 bend = vec2(fbm2(p * 1.7 + vec2(time * 0.016, 3.0)), fbm2(p * 1.7 + vec2(9.0, -time * 0.013))) - 0.5;
        float mist = smoothstep(0.42, 0.86, fbm(p * vec2(2.3, 3.1) + bend * 1.9 + vec2(time * 0.042, time * 0.007) + 4.0)) * exp(-band * band * 7.0);
        c += mix(haze.rgb, light.rgb, 0.25) * mist * 0.21 * (1.0 - up * 0.7);
    }
    float st = stars(p * res.y, 41.0, 0.50, 0.80, 1.0) * 0.75 + stars(p * res.y, 150.0, 0.50, 1.35, 2.0);
    if (mw > 0.001) st += stars(p * res.y, 26.0, 0.30, 0.6, 3.0) * mw * 1.4;
    c += mix(light.rgb, vec3(1.0), 0.4) * st * (1.0 - pow(up, 5.0)) * smoothstep(1.02, 2.4, r);
    if (more.x > 0.0 && more.x < 1.0) {
        vec2 a0 = vec2(asp * 0.10, 0.07), b0 = vec2(asp * 0.37, 0.36), dir = normalize(b0 - a0), hd = mix(a0, b0, 1.0 - pow(1.0 - more.x, 1.6)), w = p - hd; float al_ = dot(w, dir), ac = abs(dot(w, vec2(-dir.y, dir.x))), len = 0.24 * smoothstep(0.0, 0.35, more.x);
        float tail = al_ < 0.0 ? exp(al_ / max(len * 0.4, 0.001)) : 0.0; c += mix(light.rgb, vec3(1.0), 0.6) * smoothstep(0.0, 0.08, more.x) * smoothstep(1.0, 0.6, more.x) * (tail * exp(-pow(ac / 0.0016, 2.0)) + 0.30 * tail * exp(-ac / 0.006) + 1.3 * exp(-dot(w, w) / 0.000012) + 0.25 * exp(-length(w) / 0.010));
    }
    // moonlight in the air
    float o = max(r - 1.0, 0.0);
    c += (light.rgb * 0.30 * exp(-o * 2.6) + mix(haze.rgb, light.rgb, 0.35) * 0.26 * exp(-o * 0.55)) * pow1 * (1.0 + 1.1 * dawn);
    // the moon
    if (four(step(r, 1.03)) > 0.0) {
        vec2 q = dm / moonR; float z = sqrt(max(1.0 - r * r, 0.0)), an = phase * TAU, cs = cos(0.34), sn = sin(0.34);
        vec2 k = vec2(q.x * cs - q.y * sn, q.x * sn + q.y * cs);
        float sun = k.x * sin(an) - z * cos(an), lit = smoothstep(-0.05, 0.30, sun);
        float t = texture(moonTex, 0.5 + q * 0.5 * moonFit).r;
        vec3 mc = mix(mix(light.rgb * 0.70, vec3(0.70, 0.69, 0.70), 0.45), mix(light.rgb, vec3(1.0, 0.985, 0.95), 0.60), smoothstep(0.25, 0.97, t));
        mc *= 0.80 + 0.20 * z;
        float e = smoothstep(1.0 + 1.2 / (moonR * res.y), 1.0 - 1.2 / (moonR * res.y), r);
        c = mix(c, mc * (1.0 + 0.22 * dawn), e * lit);                            // the dark side is the sky itself
        c += mid.rgb * 0.035 * e * (1.0 - lit) * t;
    }
    return c;
}
vec3 bank(vec3 c, vec2 p, float hz, float wide, float tall, float sp, float str) {      // painted clouds standing on hz
    float asp = res.x / res.y, u = abs(fract((p.x / wide + 0.15 + time * sp) * 0.5) * 2.0 - 1.0), v = 1.0 - (hz - p.y) / tall, in_ = step(0.0, v) * step(v, 1.0); if (four(in_) <= 0.0) return c;
    vec2 go = p + vec2(time * sp * wide, 0.0);                                    // the billows travel with their cloud and slowly turn over
    vec2 wb = (vec2(fbm2(go * 5.0 + vec2(0.0, time * 0.016)), fbm2(go * 5.0 + vec2(31.0, 31.0 - time * 0.013))) - 0.5) * vec2(0.045, 0.15) + (vec2(vn(go * 46.0), vn(go * 46.0 + 9.0)) - 0.5) * vec2(0.005, 0.035); float t = texture(clouds, clamp(vec2(u, v * 0.98) + wb, vec2(0.004), vec2(0.996)), 1.0).r, a = in_ * smoothstep(0.03, 0.40, t) * smoothstep(0.0, 0.18, v) * str * (1.0 - 0.6 * smoothstep(0.45, 1.0, v)), near = exp(-abs(p.x - moonAt.x * asp) * 1.5);
    vec3 k = mix(shade.rgb, mid.rgb, smoothstep(0.05, 0.55, t)); k = mix(k, light.rgb, smoothstep(0.45, 1.0, t) * (0.12 + 0.5 * near)); return mix(c, mix(k, skyLow.rgb + haze.rgb * 0.2, 0.2), a);
}
vec3 ridge(vec3 c, vec2 p, float hz, float x0, float wide, float tall, float fog) {
    float u = (p.x - x0) / wide, v = 1.0 - (hz - p.y) / tall; if (u < 0.0 || u > 1.0 || v < 0.0 || v > 1.0) return c;
    vec4 h = texture(farHills, vec2(u, v)); float t = h.a > 0.02 ? h.r / h.a : 0.0, a = h.a * smoothstep(0.0, 0.1, u) * smoothstep(1.0, 0.9, u);
    return mix(c, mix(mix(shade.rgb, mix(mid.rgb, haze.rgb, 0.5), t * 0.7), skyLow.rgb + haze.rgb * 0.35, fog), a);
}
vec3 fireflies(vec2 p, float lo, float hi, float n) {
    vec3 c = vec3(0.0); for (int i = 0; i < 3; i++) { float fi = float(i), cell = 0.17 - 0.035 * fi; vec2 q = p / cell + vec2(sin(time * 0.05 + fi) * 0.5, -time * 0.014 * (1.0 + fi)) + fi * 13.7, id = floor(q); float k = h1(id + fi * 3.0); if (k < n) continue;
        vec2 o = 0.5 + 0.30 * vec2(sin(time * 0.33 + k * 70.0), cos(time * 0.27 + k * 50.0)); float d = length(fract(q) - o) * cell * 1080.0, tw = pow(0.5 + 0.5 * sin(time * (0.5 + k) + k * 90.0), 2.0);
        c += warm.rgb * tw * (exp(-d * d / 3.4) + 0.20 * exp(-d / 7.0)); }
    return c * smoothstep(lo, lo + 0.12, p.y) * smoothstep(hi, hi - 0.05, p.y);
}
const float TALL = 0.94, ASP = 1.2, GROUND = 0.922;
// the tree stands at the right edge on every screen shape; on a narrow one it shrinks with its moon (PaintedNight.qml)
float fit() { return min(1.0, res.x / res.y / 1.50); }
vec2 treeAt(vec2 p) { float asp = res.x / res.y, tall = TALL * fit(), wide = tall * ASP; return vec2((p.x - (asp - wide + 0.02 * fit())) / wide, (p.y - GROUND + tall) / tall); }
vec2 sway(vec2 u) {                                                              // branches move more the further they are from the trunk
#if LIGHT
    if (any(lessThan(u, vec2(-0.03))) || any(greaterThan(u, vec2(1.03)))) return u;
#endif
    float push = 1.0 + 1.6 * mood.y, gust = 0.55 + 0.45 * sin(time * 0.35) * sin(time * 0.13 + 1.0), far = clamp(length((u - vec2(0.70, 0.60)) * vec2(1.0, 0.8)) - 0.12, 0.0, 1.0) * smoothstep(0.80, 0.55, u.y);
    return u + vec2(sin(time * 0.62 + u.y * 5.0 + u.x * 3.0), 0.6 * sin(time * 0.48 + u.x * 7.0)) * far * 0.0060 * push * (0.6 + gust) + (vec2(vn(u * 40.0 + time * 0.7), vn(u * 40.0 + 30.0 - time * 0.6)) - 0.5) * far * 0.0030;
}
float crown(vec2 u, float lod) { return any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0))) ? 0.0 : texture(hills, u, lod).a; }

vec3 behind(vec2 p, float mir) {      // all that lies behind the tree
    float asp = res.x / res.y; vec2 m = vec2(moonAt.x * asp, moonAt.y); float md = length(p - m), illum = 0.35 + 0.65 * (0.5 - 0.5 * cos(phase * TAU));
    vec3 c = sky(p, 0.92);
    c = bank(c, p, 0.80, 2.1, 0.30, 0.0026, 0.62); c = ridge(c, p, 0.90, -0.12, 1.05 * max(1.0, asp / 1.9), 0.25, 0.38); c = bank(c, p, 0.94, 1.5, 0.16, 0.0052, 0.78);
    if (abs(p.y - 0.895) < 0.14) c = mix(c, haze.rgb * 0.8 + light.rgb * 0.12, 0.60 * exp(-pow((p.y - 0.895) / 0.050, 2.0)) * (0.5 + 0.7 * fbm(vec2(p.x * 1.5 + time * 0.022, p.y * 7.0 + time * 0.010))));
    float veil = max(air.x, mood.w);
    if (veil > 0.0) { float cl = fbm(p * vec2(1.3, 2.6) + vec2(time * 0.05, 0.0) + 20.0); c = mix(c, mix(shade.rgb, haze.rgb, 0.14 + 0.28 * cl), veil * (0.42 + 0.35 * smoothstep(0.35, 0.75, cl)) * smoothstep(0.95, 0.1, p.y)); }
    if (mood.x > 0.0) { float f = fbm(vec2(p.x * 1.3 - time * 0.020, p.y * 4.5) + 40.0); c = mix(c, mix(haze.rgb, light.rgb, 0.34) * 0.62, mood.x * smoothstep(0.30, 0.86, p.y) * (0.62 + 0.38 * f)); }
    // light in the air, cut into rays by the crown
    if (mir < 0.5) {
        const int N = LIGHT == 1 ? 5 : 10; vec2 d = (m - p) / float(N), q = p; float open_ = 0.0, w = 0.0, jit = 0.5;
        for (int i = 0; i < N; i++) { float k = 1.0 - float(i) * 0.5 / float(N); open_ += (1.0 - 0.95 * crown(treeAt(q + d * jit), LIGHT == 1 ? 5.2 : 4.6)) * k; w += k; q += d; }
        open_ /= w; float ray = pow(open_, 2.2) * exp(-md * 1.75) * illum; c += mix(haze.rgb, light.rgb, 0.45) * ray * 0.36 * smoothstep(0.75, 1.5, md / moonR);
    }
    return c;
}
vec3 scene(vec2 p, float mir) {
    float asp = res.x / res.y; vec2 m = vec2(moonAt.x * asp, moonAt.y); float md = length(p - m), illum = 0.35 + 0.65 * (0.5 - 0.5 * cos(phase * TAU));
    vec2 u0 = treeAt(p), u = sway(u0); vec3 c = vec3(0.0);
    // nobody sees the sky behind the trunk
    if (four(step(crown(u, 0.0) * smoothstep(0.0, 0.015, u.x) * smoothstep(1.0, 0.985, u.y), LIGHT == 1 ? 0.99 : 0.9995)) > 0.0) c = behind(p, mir);
    // the tree
    if (u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0) {
        vec4 h = texture(hills, u); float al = max(h.a, 0.02), t = clamp(h.r / al, 0.0, 1.0), bl = clamp(h.g / al, 0.0, 1.0), th = clamp(h.b / al, 0.0, 1.0), a = h.a * smoothstep(0.0, 0.015, u.x) * smoothstep(1.0, 0.985, u.y);
        vec2 to = normalize(m - p); to.x /= ASP; float side = clamp(a - crown(u + to * 0.0026, 0.0), 0.0, 1.0), wide_ = clamp(a - crown(u + to * 0.011, 1.5), 0.0, 1.0);
        float glow = exp(-md * 1.55), through = exp(-md * md * 9.0) * (1.0 - 0.80 * th);
        // blossoms: cool in the shadow, pale in the light, almost white where the moon shines through
        vec3 lo = mix(seasonLo(air.z), seasonLo(air.w), more.w), hi = mix(seasonHi(air.z), seasonHi(air.w), more.w); float win = winter(); hi = mix(hi, vec3(0.95, 0.97, 1.0), air.y * 0.6);
        float leaf = clamp(mix(step(0.5, air.z) * step(air.z, 2.5), step(0.5, air.w) * step(air.w, 2.5), more.w), 0.0, 1.0), var_ = leaf > 0.0 ? fbm(u * 9.0) : 0.0, aut = mix(step(1.5, air.z), step(1.5, air.w), more.w);      // leaves: every cluster its own shade
        hi = mix(hi, mix(mix(vec3(0.16, 0.46, 0.44), vec3(0.62, 0.84, 0.56), smoothstep(0.30, 0.68, var_)), mix(vec3(0.74, 0.17, 0.17), vec3(1.0, 0.66, 0.32), smoothstep(0.32, 0.70, var_)), aut), leaf);
        float lit = smoothstep(0.16, 0.92, t) * (0.50 + 0.36 * glow + 0.22 * (1.0 - th)); vec3 petal = mix(lo, hi, clamp(lit, 0.0, 1.0)); petal = mix(petal, hi, through * illum * 0.45); petal *= 0.62 + 0.36 * glow; petal = mix(petal, petal * (0.55 + 0.75 * t), 0.75); petal *= mix(1.0, 0.50 + 0.62 * smoothstep(0.30, 0.95, t) + 0.35 * glow, leaf);
        petal = mix(petal, hi, (side * 0.34 + wide_ * 0.12) * (0.25 + 0.75 * glow));
        // bark: dark, with the moon along one edge
        vec3 wood = mix(shade.rgb * 0.42, mix(mid.rgb, haze.rgb, 0.45) * 0.80, smoothstep(0.06, 0.95, min(t, 0.56))); vec3 edge_ = mix(haze.rgb, light.rgb, 0.70);
        wood = mix(wood, edge_, clamp(side * 0.90 + wide_ * 0.30, 0.0, 1.0) * (0.22 + 0.95 * exp(-md * 1.15)) * illum);

        float cap = 0.0; if (win > 0.0) {
        cap = clamp(a - crown(u - vec2(0.0, 0.0065), 0.6), 0.0, 1.0) + 0.6 * clamp(a - crown(u - vec2(0.0, 0.014), 1.5), 0.0, 1.0);      // snow lies on what has only sky above it
        cap += (1.0 - bl) * smoothstep(0.86, 0.95, u.y) * (0.55 * clamp(a - crown(u - vec2(0.0, 0.030), 2.0), 0.0, 1.0) + 0.45 * clamp(a - crown(u - vec2(0.0, 0.055), 3.0), 0.0, 1.0));
        }
        vec3 snowc = mix(mix(mid.rgb, light.rgb, 0.6), vec3(0.96, 0.98, 1.0), 0.35 + 0.6 * glow);
        wood = mix(wood, snowc, clamp(cap * 1.5, 0.0, 1.0) * win); petal = mix(petal, snowc, clamp(cap * 0.9, 0.0, 0.8) * win);
        a = mix(smoothstep(0.30, 0.95, a), a, bl);
        c = mix(c, mix(wood, petal, bl), a);
    }
    return c;
}
// one petal seen from any side: soft = out of focus
float petal(vec2 d, float sz, float soft) { float yy = abs(d.y) / (sz * 0.55), xx = d.x / sz, sh = 1.0 - xx * xx - yy * yy * (1.35 - 0.6 * clamp(xx, -1.0, 1.0)) - 0.55 * smoothstep(0.25, 0.0, yy) * smoothstep(0.62, 1.0, xx); return smoothstep(-soft, 0.28 + soft, sh); }
vec3 falling(vec3 c, vec2 p, int from, int to) {
    for (int i = 0; i < 5; i++) { if (i < from || i >= to) continue; float fi = float(i), near = fi >= 4.0 ? 1.0 : 0.0, cell = near > 0.5 ? 0.42 : 0.21 - 0.03 * fi; vec2 q = (p + vec2(mood.z * (1.0 + 0.25 * fi) + time * (0.020 + 0.007 * fi) + 0.02 * sin(time * 0.5 + p.y * 5.0), -time * (0.022 + 0.006 * fi))) / cell + fi * 7.3, id = floor(q); float k = h1(id + fi * 5.0); float win = max(air.y, winter() * (1.0 - air.x)), summer = mix(float(air.z > 0.5 && air.z < 1.5), float(air.w > 0.5 && air.w < 1.5), more.w), few = 0.76 + 0.17 * max(air.x, summer) * (1.0 - win) - 0.62 * win - 0.10 * mood.y, seen = clamp((k - few) * 40.0, 0.0, 1.0) * (1.0 - more.y); if (seen <= 0.0) continue;
        vec2 o = 0.5 + 0.28 * vec2(sin(time * 0.6 + k * 60.0), cos(time * 0.45 + k * 80.0)), d = (fract(q) - o) * cell * 1080.0; if (dot(d, d) > (near > 0.5 ? 2100.0 : 200.0)) continue;      // further out there is nothing of it
        float an = time * (0.5 + k) + k * 30.0, sz = near > 0.5 ? 19.0 + 14.0 * h1(id + 2.0) : 5.0 + 6.0 * h1(id + 2.0) * h1(id + 6.0) + 0.8 * fi; d = vec2(d.x * cos(an) - d.y * sin(an), d.x * sin(an) + d.y * cos(an)); float turn = 0.28 + 0.62 * abs(sin(time * 0.9 + k * 40.0)); d.y /= turn;
        float md = length(p - vec2(moonAt.x * res.x / res.y, moonAt.y)); vec3 col = mix(mix(mid.rgb, light.rgb, 0.72), mix(light.rgb, warm.rgb, 0.2), clamp(exp(-md * 1.2) + 0.45 * turn, 0.0, 1.0));
        col = mix(col, mix(seasonHi(air.z), seasonHi(air.w), more.w), mix(step(0.5, air.z), step(0.5, air.w), more.w) * 0.8);
        float fl = length(d * vec2(1.0, turn)) / (sz * (near > 0.5 ? 0.62 : 0.52)); if (win > 0.01) c = mix(c, vec3(0.93, 0.96, 1.0), smoothstep(1.15, 0.0, fl) * win * seen * (near > 0.5 ? 0.25 : 0.85));
        c = mix(c, col * (0.70 + 0.30 * smoothstep(-0.8, 0.9, d.x / sz)), petal(d, sz, near > 0.5 ? 0.85 : 0.0) * (near > 0.5 ? 0.34 : 0.92) * (1.0 - win) * seen); }
    return c;
}
void main() {
    float asp = res.x / res.y; vec2 p = vec2(qt_TexCoord0.x * asp, qt_TexCoord0.y), m = vec2(moonAt.x * asp, moonAt.y); vec3 c = vec3(0.0);
    {
        float wl = 0.862;                                                        // the shore line; below it the same picture upside down in the water
        bool wet = p.y >= wl; vec2 q = p; float d = 0.0, n1 = 0.0, wv = 0.0, ring = 0.0, song = 0.0, drops = 0.0;
        if (wet) {
            d = (p.y - wl) / (1.0 - wl); float dep = 1.0 / (d + 0.10); vec2 g = vec2((p.x - asp * 0.5) * dep * 0.7, dep * 2.0); n1 = vn(g * vec2(1.4, 3.4) + vec2(time * 0.10, time * 0.32)) - 0.5; float n2 = vn(g * vec2(3.6, 9.0) + vec2(-time * 0.13, time * 0.55)) - 0.5, n3 = vn(vec2(p.x * 9.0 + time * 0.12, p.y * 90.0 - time * 0.6)) - 0.5;
            vec2 s = vec2(p.x - seat.x * asp, (p.y - seat.y) * 3.4); float rs = length(s); for (int i = 0; i < 3; i++) { float f = fract(time / 9.0 + float(i) / 3.0), rr = 0.16 + 0.50 * f; ring += exp(-pow((rs - rr) / 0.013, 2.0)) * (1.0 - f) * smoothstep(0.0, 0.12, f); }
            for (int i = 0; i < 4; i++) { float f = beats[i], rr = 0.14 + 1.10 * f; song += exp(-pow((rs - rr) / (0.020 + 0.030 * f), 2.0)) * (1.0 - f) * (1.0 - f) * smoothstep(0.0, 0.22, f); }      // only a shine: bending the reflection made its light flash
            wv = n1 + 0.6 * n2 + 0.5 * n3; q = vec2(p.x + wv * 0.016 * (0.3 + d), wl - (p.y - wl) * (2.4 + 1.5 * d) + wv * 0.055 * (0.2 + d) + ring * 0.014); q.y = min(q.y, wl - 0.002);
            if (air.x > 0.0) for (int i = 0; i < 3; i++) { float fi = float(i), cell = 0.075 + 0.03 * fi; vec2 w = vec2((p.x - asp * 0.5) * (1.0 - 0.35 * d), (p.y - wl) * 3.6) / cell + fi * 9.1, id = floor(w); float k = h1(id + fi), tt = time * (0.34 + 0.18 * k) + k * 17.0, f = fract(tt); vec2 o = 0.5 + 0.34 * (h2(id + floor(tt)) - 0.5) * 2.0; float r = length(fract(w) - o); drops += exp(-pow((r - 0.42 * f) / 0.045, 2.0)) * (1.0 - f) * step(1.0 - 0.75 * air.x, h1(id + floor(tt) + 4.0)) * step(r, 0.5); }
            q.y = min(q.y + drops * 0.003, wl - 0.002);
        }
        c = scene(q, wet ? 1.0 : 0.0);      // asked for once: the points above and below the shore line share the steps of their textures, or that row is read too coarse or too fine
        if (wet) {
            c = mix(mix(shade.rgb, skyTop.rgb, 0.5), c, mix(0.86, 0.58, d)); c += mix(haze.rgb, light.rgb, 0.7) * drops * 0.17; c += light.rgb * (ring * 0.10 + song * 0.085); c += mix(haze.rgb, light.rgb, 0.5) * smoothstep(0.30, 0.62, wv + 0.2) * 0.10 * exp(-abs(p.x - m.x) * 1.6);
            c = mix(c, mix(haze.rgb, light.rgb, 0.4), 0.45 * exp(-d * 34.0));
            // petals resting on the water, drifting together
            for (int i = 0; i < 2; i++) { float fi = float(i); vec2 w = vec2((p.x - asp * 0.5) * (1.0 - 0.45 * d) + time * 0.0035, d) + vec2(n1 * 0.006, 0.0), qq = vec2(w.x * (30.0 - 8.0 * fi), pow(d, 0.65) * (15.0 - 4.0 * fi)) + fi * 5.7, id = floor(qq); float k = h1(id + fi * 9.0); if (k > 0.32) continue; vec2 dd = (fract(qq) - 0.5 - 0.3 * (h2(id) - 0.5)) * vec2(1.0, 0.62); if (dot(dd, dd) > 0.034) continue;
                float other = mix(step(0.5, air.z), step(0.5, air.w), more.w), dens = (1.0 - 0.75 * winter()) * 0.06 + (1.0 - 0.75 * winter()) * 0.26 * smoothstep(0.50, 0.75, fbm(w * vec2(2.4, 1.3) + 5.0)); if (k > dens * mix(0.12, 1.0, smoothstep(0.33, 0.22, abs(p.x / asp - 0.5)))) continue;
                float an = h1(id + 3.0) * 6.0 + 0.2 * sin(time * 0.3 + k * 90.0); dd = vec2(dd.x * cos(an) - dd.y * sin(an), dd.x * sin(an) + dd.y * cos(an)); c = mix(c, mix(mix(mix(mid.rgb, light.rgb, 0.78), warm.rgb, 0.15), mix(seasonHi(air.z), seasonHi(air.w), more.w) * 0.85, other * 0.75) * (0.62 + 0.38 * exp(-abs(p.x - m.x))), petal(dd * 30.0, 5.4, 0.0) * 0.92); }
        }
        c = falling(c, p, wet ? 1 : 0, wet ? 3 : 4);
        if (p.y > 0.55 && p.y < 0.92) c += fireflies(p, 0.55, 0.92, 0.80) * 0.8;
    }
    if (air.x > 0.0) for (int i = 0; i < 4; i++) {      // quiet rain, far to near: short soft threads, about two seconds from top to water
        float fi = float(i), wd = 0.011 + 0.008 * fi, ln = 0.10 + 0.03 * fi, x0 = p.x + p.y * (0.05 + 0.16 * mood.y), col_ = floor(x0 / wd), k = h1(vec2(col_, fi + 3.0));
        float y = p.y / 0.55 - rainTime * (0.62 + 0.13 * fi) * (0.88 + 0.24 * k) + k * 50.0, fy = 1.0 - fract(y), on = step(1.0 - 0.62 * air.x, h1(vec2(col_, floor(y) + fi * 31.0))) * (1.0 - more.y); if (on <= 0.0) continue;
        float at = fy / ln, x = (fract(x0 / wd) - 0.2 - 0.6 * k) * wd * res.y;
        c += mix(haze.rgb, light.rgb, 0.65) * on * smoothstep(0.0, 0.12, at) * smoothstep(1.0, 0.15, at) * smoothstep(0.60 + 0.26 * fi, 0.0, abs(x)) * (0.15 + 0.06 * fi); }
    // very near: a few large soft petals
    c = falling(c, p, 4, 5);
    c *= 1.0 - 0.34 * pow(length((qt_TexCoord0 - vec2(0.5, 0.48)) * vec2(1.05, 1.0)) * 1.28, 3.0); c *= gain;
    c += (h1(p * res.y + fract(time)) - 0.5) / 255.0;
    // unlocking: from the moon outwards the night turns to light, then to nothing; the edge is ragged like cloud
    float al = 1.0;
    if (open > 0.0) {
        vec2 dm = p - vec2(moonAt.x * asp, moonAt.y); float far = length(dm * vec2(0.85, 1.15)) / (asp * 0.95);
        float e = far + (fbm(p * 3.2 + vec2(time * 0.05, 0.0)) - 0.5) * 0.50, edge = open * 1.75 - 0.32;
        float soft = smoothstep(0.0, 0.10, open);      // the edge grows from nothing: half there at the first step it jumped
        al *= mix(1.0, smoothstep(edge - 0.06, edge + 0.24, e), soft);
        float rim = soft * smoothstep(edge + 0.46, edge + 0.08, e) * (0.45 + 0.75 * fbm(p * 5.0 + 9.0));
        c = mix(c, mix(mid.rgb, light.rgb, 0.35), rim * 0.62); c *= 1.0 - 0.30 * open;
    }
    fragColor = vec4(c * al, al) * qt_Opacity;
}
