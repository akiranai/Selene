#version 440
// moon-gate.frag — an old cherry tree grown round a stone ring on an islet, the moon seen through it; or the open lake, under a branch or alone (Vision). Painted banks of water lilies and standing lotus in the corners.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o moon-gate.frag.qsb moon-gate.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D clouds;     // painted banks of cloud, see bank()
layout(binding = 2) uniform sampler2D hills;      // the tree grown round the ring (r tone, g blossom, b stone, a alpha; neither: wood), or a branch from above
layout(binding = 3) uniform sampler2D moonTex;    // grey painting on black
layout(binding = 4) uniform sampler2D farHills;   // grey painting with real alpha
layout(binding = 5) uniform sampler2D airs;      // the soft things in the air, drawn small: moon-gate-air.frag
layout(binding = 6) uniform sampler2D bankL;     // a painted bank of water lilies for the left corner: r root of the tone, g leaf, b flower (g and b together: its heart)
layout(binding = 7) uniform sampler2D bankR;     // and one for the right corner
layout(binding = 8) uniform sampler2D lotus;     // two standing lotus plants side by side: r root of the tone, g flower, b its coloured tips, a alpha
layout(binding = 9) uniform sampler2D forms;     // small, belongs to the clouds: how they change, see bank()
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float horizon;      // 0..1 from the top
    float moonR;        // radius, in heights
    float phase;        // 0 new .. 0.5 full
    float moonFit;      // share of the moon picture the disc fills
    float arrived;      // 0..1 how far the whole scene has spread from the moon over what was there before (1: everywhere)
    float gain;         // brightness from the settings, 1 = as painted
    vec2  res;
    vec2  moonAt;       // x in widths, y in heights
    vec4  air;          // rain, snow, season, next season (0 blossom, 1 summer, 2 autumn, 3 winter; share of the next in more.w)
    vec4  more;         // shooting star 0..1, free, free, share of the next season
    vec4  mood;         // fog, wind 0..1, how far the wind has carried the petals (heights), cloud
    float rainTime;     // seconds, starts over every ten minutes: fast things need the digits
    vec4  beats;        // music: four rings on their way out, 0..1 each (1 = gone)
    float gx;           // where the gate stands, in widths
    vec4  spray;        // the other view: a branch instead of the gate: right edge + x, y, width, height in heights
    vec4  banks;        // width of the left and of the right bank, in heights; how far down each begins, from the horizon
    vec4  spread;       // how far the light of the second, third and fourth night has come from the moon, 0..1 each; 0: it has not set out
    mat4  n0a;          // up to four nights, oldest first. a: sky top, sky low, haze, shade; under them, lying, the high aurora
    mat4  n0b;          //                                  b: middle, light, warm, low aurora
    mat4  n1a;
    mat4  n1b;
    mat4  n2a;
    mat4  n2b;
    mat4  n3a;
    mat4  n3b;
    vec4  stand;        // the lotus plants in the corners: middle x (heights from the left edge) and height of the left one, the same (from the right edge) of the right one
};
const float TAU = 6.2831853;
vec4 skyTop, skyLow, haze, shade, mid, light, warm, auroraA, auroraB;      // the colours of the night at this place: nights() sets them
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2  h2(vec2 p) { float n = h1(p); return vec2(n, h1(p + n + 7.1)); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }

// New colours arrive as light: they spread out from the moon over sky and water, several nights one behind the other like rings on water.
const float SOFT = 0.34;
void over(mat4 a, mat4 b, float m) {
    skyTop = mix(skyTop, vec4(a[0].rgb, 1.0), m); skyLow = mix(skyLow, vec4(a[1].rgb, 1.0), m); haze = mix(haze, vec4(a[2].rgb, 1.0), m); shade = mix(shade, vec4(a[3].rgb, 1.0), m);
    mid = mix(mid, vec4(b[0].rgb, 1.0), m); light = mix(light, vec4(b[1].rgb, 1.0), m); warm = mix(warm, vec4(b[2].rgb, 1.0), m); auroraA = mix(auroraA, vec4(b[3].rgb, 1.0), m);
    auroraB = mix(auroraB, vec4(a[0].w, a[1].w, a[2].w, 1.0), m);
}
float front_(float f, float d, float far) { return (f * (far + SOFT) - d) / SOFT; }                                    // 0 the light has just come here, 1 it has passed
float crest(float e, float f) { return smoothstep(0.0, 0.45, e) * smoothstep(1.5, 0.45, e) * (1.0 - smoothstep(0.80, 1.0, f)); }
// p may tremble a little where the light passes; glow: that light itself; here: how much of the scene is there at all
void nights(inout vec2 p, vec2 o, float asp, float hz, out vec3 glow, out float here) {
    glow = vec3(0.0); here = 1.0; skyTop = skyLow = haze = shade = mid = light = warm = auroraA = auroraB = vec4(0.0); over(n0a, n0b, 1.0);
    if (spread.x <= 0.0 && arrived >= 1.0) return;
    vec2 q = p.y > hz ? vec2(p.x, hz - (p.y - hz) * 1.25) : p;                                                          // the water shows the same as the sky, mirrored
    float d = length((q - o) * vec2(0.85, 1.0)), wave = (fbm(p * vec2(2.2, 3.4) + vec2(time * 0.10, -time * 0.06)) - 0.5) * 0.42 * smoothstep(0.0, 0.35, d);
    float far = length(vec2(max(o.x, asp - o.x) * 0.85, max(o.y, hz - o.y))) + 0.22; d += wave;
    vec4 e = vec4(front_(spread.x, d, far), front_(spread.y, d, far), front_(spread.z, d, far), front_(arrived, d, far)) * step(vec4(0.0001), vec4(spread.xyz, arrived));
    vec4 c = vec4(crest(e.x, spread.x), crest(e.y, spread.y), crest(e.z, spread.z), arrived < 1.0 ? crest(e.w, arrived) : 0.0);
    over(n1a, n1b, smoothstep(0.0, 1.0, e.x)); over(n2a, n2b, smoothstep(0.0, 1.0, e.y)); over(n3a, n3b, smoothstep(0.0, 1.0, e.z));
    glow = (n1b[1].rgb * c.x + n2b[1].rgb * c.y + n3b[1].rgb * c.z + light.rgb * c.w) * (0.55 + 0.45 * fbm(p * vec2(3.0, 9.0) + time * 0.15)) * (p.y > hz ? 0.17 : 0.13);
    if (arrived < 1.0) here = smoothstep(0.0, 1.0, e.w);
    p += normalize(p - o + 1e-4) * (c.x + c.y + c.z + c.w) * (p.y > hz ? vec2(0.010, 0.0022) : vec2(0.0018)) * sin(d * 42.0 - time * 5.0);
}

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

const float AIR_H = 0.79;                                    // how far down the soft things reach
float past = 1.0, moonFree = 1.0;                            // how much moonlight comes past the clouds to this place; how much of the moon itself they leave free
vec4 soft(vec2 p, float k) { return texture(airs, vec2(p.x * res.y / res.x, (clamp(p.y / AIR_H, 0.004, 0.996) + k) / 3.0)); }

// sky, stars and moon, shared by the three places. rise: how low the haze sits
vec3 sky(vec2 p, float hz, vec4 far) {
    float asp = res.x / res.y, up = clamp(p.y / hz, 0.0, 1.0); vec2 m = vec2(moonAt.x * asp, moonAt.y), dm = p - m; float r = length(dm) / moonR;
    float illum = 0.5 - 0.5 * cos(phase * TAU), pow1 = 0.35 + 0.65 * illum;
    vec3 c = mix(skyTop.rgb, skyLow.rgb, pow(up, 1.5)); c += haze.rgb * 0.40 * pow(up, 5.0);
    float mw = far.r, mist = far.g;                          // the milky way, a wide quiet band; thin mist on the night wind
    c += mix(haze.rgb, light.rgb, 0.25) * mist * 0.21 * (1.0 - up * 0.7);
    float st = stars(p * res.y, 41.0, 0.50, 0.80, 1.0) * 0.75 + stars(p * res.y, 150.0, 0.50, 1.35, 2.0);
    st += stars(p * res.y, 26.0, 0.30, 0.6, 3.0) * mw * 1.4;
    c += mix(light.rgb, vec3(1.0), 0.4) * st * (1.0 - pow(up, 5.0)) * smoothstep(1.02, 2.4, r);
    if (more.x > 0.0 && more.x < 1.0) {
        vec2 a0 = vec2(asp * 0.10, 0.07), b0 = vec2(asp * 0.37, 0.36), dir = normalize(b0 - a0), hd = mix(a0, b0, 1.0 - pow(1.0 - more.x, 1.6)), w = p - hd; float al_ = dot(w, dir), ac = abs(dot(w, vec2(-dir.y, dir.x))), len = 0.24 * smoothstep(0.0, 0.35, more.x);
        float tail = al_ < 0.0 ? exp(al_ / max(len * 0.4, 0.001)) : 0.0; c += mix(light.rgb, vec3(1.0), 0.6) * smoothstep(0.0, 0.08, more.x) * smoothstep(1.0, 0.6, more.x) * (tail * exp(-pow(ac / 0.0016, 2.0)) + 0.30 * tail * exp(-ac / 0.006) + 1.3 * exp(-dot(w, w) / 0.000012) + 0.25 * exp(-length(w) / 0.010));
    }
    // moonlight in the air
    float o = max(r - 1.0, 0.0);
    c += (light.rgb * 0.30 * exp(-o * 2.6) + mix(haze.rgb, light.rgb, 0.35) * 0.26 * exp(-o * 0.55)) * pow1 * (0.40 + 0.60 * past);
    // the moon
    if (r < 1.03) {
        vec2 q = dm / moonR; float z = sqrt(max(1.0 - r * r, 0.0)), an = phase * TAU, cs = cos(0.34), sn = sin(0.34);
        vec2 k = vec2(q.x * cs - q.y * sn, q.x * sn + q.y * cs);
        float sun = k.x * sin(an) - z * cos(an), lit = smoothstep(-0.05, 0.30, sun);
        float t = texture(moonTex, 0.5 + q * 0.5 * moonFit).r;
        vec3 mc = mix(mix(light.rgb * 0.70, vec3(0.70, 0.69, 0.70), 0.45), mix(light.rgb, vec3(1.0, 0.985, 0.95), 0.60), smoothstep(0.25, 0.97, t));
        mc *= 0.80 + 0.20 * z;
        float e = smoothstep(1.0 + 1.2 / (moonR * res.y), 1.0 - 1.2 / (moonR * res.y), r);
        c = mix(c, mc, e * lit);                            // the dark side is the sky itself
        c += mid.rgb * 0.035 * e * (1.0 - lit) * t;
    }
    return c;
}
// The clouds: painted banks (cloud-banks.png, scripts/build-cloud-banks.py) that follow each other on one wind. They are painted without a light of their own;
// r, g: which way a stroke faces, b: how thick the cloud is, a: tone of the brush (from the half up). The moon lights them here.
// And a cloud is no picture that travels. Every bank was painted twice, the same cloud a while later (lower half), and at every place the two take turns: the young one comes up from inside, its light crowns
// first, its strokes swell outwards, it gets old and the next one covers it. Both are bent to the one shape the cloud has at that moment, on its way from the first painting to the second and back: a new
// tower grows out of the shoulder, and there is never a second outline. How they are bent, where they swell and when a place has its turn stands in cloud-forms.png (forms), see build-cloud-banks.py.
// All of it hangs on `time` alone: when that stands still, the clouds stand still.
const float TURN = 34.0, SWELL = 2.2;                                        // seconds until a painting comes back; how fast it swells, pixels of the painting a second
float mirror = 0.0, rows = 0.0;                                              // 1 while the water asks: a softer picture without fine rims; how many rows of dots the picture really has (0: as many as the scene)
vec2 sheet_(vec2 q, float i, float n) { q = clamp(q, 0.004, 0.996); return n < 0.5 ? vec2(q.x, (mod(i, 3.0) + q.y) * 0.25) : vec2((mod(i, 2.0) + q.x) * 0.5, 0.75 + (mod(floor(i * 0.5), 2.0) + q.y) * 0.125); }      // where bank i lies in the picture
vec4 painting(vec2 q, float second, float lod) { vec4 h = textureLod(clouds, vec2(q.x, (q.y + second) * 0.5), lod); return vec4(h.rg / h.a * 2.0 - 1.0, h.b / h.a, h.a * 2.0 - 1.0); }
vec4 bank(vec2 p, float foot, float slot, float size, float sp, float n, vec4 turn, float far) {      // its colour, and how much of the sky it hides. n 0: the high heaps, 1: the small ones near the horizon
    if (p.y >= foot || p.y <= foot - (n < 0.5 ? 0.4 : 0.2) * size) return vec4(0.0);
    float asp = res.x / res.y, X = p.x + time * sp + n * 7.0, i = floor(X / slot), r1 = h1(vec2(i, 3.0 + n)), r2 = h1(vec2(i, 17.0 + n)); vec2 dots = n < 0.5 ? vec2(2048.0, 576.0) : vec2(1024.0, 288.0), cut = dots / 1440.0, sz = cut * size * (0.84 + 0.16 * r2);      // cut: as large as they were painted, in heights
    vec2 u = vec2(X - i * slot - (slot - sz.x) * r1, p.y - foot + sz.y) / sz; if (u.x <= 0.0 || u.x >= 1.0 || u.y <= 0.0 || u.y >= 1.0) return vec4(0.0);
    float flip = r2 < 0.5 ? -1.0 : 1.0, still = smoothstep(0.0, 0.12, u.x) * smoothstep(1.0, 0.88, u.x) * smoothstep(0.0, 0.22, u.y) * smoothstep(1.0, 0.72, u.y) * (1.0 - 0.45 * n); u.x += (1.0 - u.y) * (0.5 - p.x / asp) * 0.10 / cut.x; vec2 q = clamp(vec2(flip > 0.0 ? u.x : 1.0 - u.x, u.y) + turn.xy * vec2(flip, 1.0) * still / cut, 0.004, 0.996);      // the wind is stronger above: on its way over the sky the cloud leans forward more and more
    float foot_ = (1.0 - q.y) * sz.y;      // the foot of a cloud stays flat
    vec2 at = sheet_(q, i, n); at.y = min(at.y, 0.998); vec4 f = textureLod(forms, at * vec2(1.0, 0.5), 0.0); if (f.a < 0.506) return vec4(0.0);      // here is never any cloud: more than a third of the picture
    vec4 g = textureLod(forms, at * vec2(1.0, 0.5) + vec2(0.0, 0.5), 0.0); f.rgb /= f.a; g.rgb /= g.a; float late = f.a * 2.0 - 1.0;
    vec2 by = (f.rg * 2.0 - 1.0) * 128.0 / dots, grow = (vec2(f.b, g.b) * 2.0 - 1.0) * 32.0 / dots, go = (g.rg * 2.0 - 1.0) * SWELL * TURN / dots;
    float c = time / TURN + late + r1 * 5.0, lod = max(0.0, log2(cut.x * 1440.0 / (sz.x * (rows > 0.0 ? rows : res.y)))) + 3.2 * mirror; vec2 age = fract(vec2(c, c + 0.5)); float s = abs(2.0 * age.x - 1.0); s = mix(s, s * s * (3.0 - 2.0 * s), 0.5);      // s: how far the cloud has the shape of the second painting; the one in front is always close to its own
    float w = time * 0.13 + late * 6.5 + r1 * 40.0; q -= grow * (0.5 + 0.33 * sin(w) + 0.17 * sin(w * 0.618 + 2.0 + r2 * 9.0));      // and every turret swells and sinks in its own time, never the same way twice
    at = sheet_(q + by * (s - 0.5), i, n); at.y = min(at.y, 0.998); float between = textureLod(forms, at * vec2(1.0, 0.5) + vec2(0.0, 0.5), 0.0).a * 2.0 - 1.0;      // drawn for the shape half way: looked for where it lies now
    vec2 qa = q + by * s - go * (age.x - 0.45), qb = q - by * (1.0 - s) - go * (age.y - 0.45); vec4 A = painting(sheet_(qa, i, n), 0.0, lod), B = painting(sheet_(qb, i, n), 1.0, lod); if (max(A.z, B.z) < 0.12) return vec4(0.0);
    vec4 C = A, D = B; if (mirror < 0.5) { C = painting(sheet_(qa, i, n), 0.0, lod + 3.6 - 0.6 * n); D = painting(sheet_(qb, i, n), 1.0, lod + 3.6 - 0.6 * n); }      // the water shows them soft enough already
    if (age.x > 0.5) { vec4 h_ = A; A = B; B = h_; h_ = C; C = D; D = h_; age = age.yx; }      // from here on A is the young one, B the old one; C and D the same two seen with half closed eyes: only their crowns and hollows
    float za = A.z, zb = B.z, born = 1.08 - 1.10 * clamp(age.x / 0.40, 0.0, 1.0), gone = 1.10 * clamp((age.y - 0.60) / 0.39, 0.0, 1.0) - 0.02;      // what little is left between their outlines: there the rim of the cloud walks from the one to the other, always firm, nothing fades
    A.z *= max(smoothstep(born - 0.05, born + 0.02, between), smoothstep(0.55, 0.88, zb)); B.z *= max(smoothstep(gone - 0.05, gone + 0.02, between), smoothstep(0.55, 0.88, za));
    vec4 L = mix(D, C, smoothstep(0.0, 0.5, age.x)); A.xyw += (L - C).xyw; B.xyw += (L - D).xyw;      // the large light and shadow wander slowly from the one painting to the other and are the same in both: where the young one comes up only the strokes change, no hollow turns bright at once
    float dome = 0.55 * C.w + 0.45 * (1.0 - dot(C.xy, C.xy)), over_ = max(smoothstep(-0.10 + 0.05 * n, 0.10 - 0.05 * n, dome - mix(1.12, -0.12, smoothstep(0.02, 0.50, age.x))) * smoothstep(0.30, 0.42, A.z), smoothstep(0.64, 0.42, B.z) * smoothstep(0.0, 0.12, A.z - B.z));
    vec4 h = mix(B, A, over_); vec2 dir = h.xy * vec2(flip, 1.0); float v = max(A.z, B.z), t = mix(h.w + 0.06 * mix(1.0 - 2.0 * age.y, 1.0 - 2.0 * age.x, over_), 0.45, 0.5 * mirror);
    float worn = turn.z, a = smoothstep(0.13 + 0.22 * worn, mix(0.34, 0.88, max(worn, 0.6 * mirror)), v + (t - 0.55) * 0.35 * worn * smoothstep(0.96, 0.70, v)); if (a <= 0.0) return vec4(0.0);
    float in_ = clamp((v - 0.35) / 0.60 - 0.35 * worn * smoothstep(0.97, 0.80, v), 0.0, 1.0), low = smoothstep(0.125, 0.015, foot_);      // 0 at the edge, 1 where nothing shines through any more; low: the foot, all haze
    vec2 to = vec2(moonAt.x * asp, moonAt.y) + moonR * 0.40 * sin(phase * TAU) * vec2(0.94, -0.33) - p; float d = length(to), o = max(d - moonR * 0.8, 0.0) * 0.14 / moonR, near = exp(-o * 7.0), full = 0.5 - 0.5 * cos(phase * TAU), shines = smoothstep(0.0, 0.12, full), wide = mix(0.45, exp(-o * 1.6), shines), lamp_ = 0.35 + 0.65 * full, face = dot(dir, mix(vec2(0.0, -1.0), to / (d + 0.05), shines)), disc = smoothstep(1.35, 0.65, d / moonR);
    float few = n * smoothstep(0.12, 0.08, moonR) * (1.0 - mirror); t = mix(t, clamp(0.46 + (t - 0.58) * 1.8, 0.0, 1.0), few * (0.35 + 0.65 * smoothstep(0.10, 0.50, near)));      // in the stone ring the moon is small and the air bright: there the small clouds need stronger tones, or they are one flat blue
    if (face < 0.0) face *= 0.25 + 0.75 * in_;                                                                    // no dark line along an edge that looks away
    float lit = t + 0.36 * face * (0.45 + 0.55 * wide), sees = mix(smoothstep(-0.35, 0.75, face), 1.0, disc);     // sees: turned towards the moon; right before it every edge is
    vec3 k = mix(shade.rgb * 1.1, mix(mid.rgb, haze.rgb, 0.30) * (0.62 + 0.12 * wide), smoothstep(0.18, 0.80, lit)); k = mix(k, mix(haze.rgb, light.rgb, 0.40), smoothstep(0.58, 1.10, lit) * (0.13 + 0.42 * wide) * lamp_);
    k = mix(k, mix(shade.rgb, mid.rgb, mix(0.62, 0.88, few) * smoothstep(0.30, 0.95, t)), mix(0.74, 0.60, few) * near * shines);      // right before the moon it is the dark side that one sees (shines: at new moon there is no such side, no edge glows, and the light comes from the stars above)
    float edge = (1.0 - in_) * (1.0 - low); vec3 gold = mix(light.rgb, warm.rgb, 0.20);
    k = mix(k, mix(haze.rgb, light.rgb, 0.45), clamp(edge * (0.85 * near * sees + 0.10 * wide * wide), 0.0, 1.0) * lamp_ * shines * (1.0 - 0.6 * mirror)); k = mix(k, gold, clamp(edge * edge * edge * (1.7 * near * sees * sees + 0.05 * wide * wide) + edge * disc * 0.45, 0.0, 1.0) * lamp_ * shines * (1.0 - 0.8 * mirror));
    k += (light.rgb * 0.30 * exp(-o * 2.6) + mix(haze.rgb, light.rgb, 0.35) * 0.26 * exp(-o * 0.55)) * 0.24 * lamp_ * shines * past;       // the lit air is before it too
    return vec4(mix(k, skyLow.rgb + haze.rgb * (0.20 + 0.25 * far), max(low * 0.40, far * (1.0 - 0.8 * near))), a * (1.0 - low * (0.55 * smoothstep(1.0, 1.6, d / moonR) + 0.38 * (1.0 - in_))));
}
vec4 changing(vec2 p) { return soft(vec2(p.x + fract(time * 8.0) * 0.125 * 0.0062, p.y), 1.0); }      // the small sheet is drawn 8 times a second: in between it drifts along
vec4 heaps(vec2 p, vec4 turn) { return bank(p, spray.z > 0.0 ? 0.575 : 0.545, 2.75, 1.0, 0.0050, 0.0, turn, 0.0); }         // the high ones, far behind the mountains. With the gate a little higher: else their flat feet lie just on the upper rim of the moon in the ring, and it looks cut off
vec4 shoals(vec2 p, vec4 turn) { return bank(p, 0.700, 1.35, 1.0, 0.0074, 1.0, turn, 0.25); }       // the small ones before them, close to the horizon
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
// one petal seen from any side: soft = out of focus
float petal(vec2 d, float sz, float soft) { float yy = abs(d.y) / (sz * 0.55), xx = d.x / sz, sh = 1.0 - xx * xx - yy * yy * (1.35 - 0.6 * clamp(xx, -1.0, 1.0)) - 0.55 * smoothstep(0.25, 0.0, yy) * smoothstep(0.62, 1.0, xx); return smoothstep(-soft, 0.28 + soft, sh); }
vec3 falling(vec3 c, vec2 p, int from, int to) {
    for (int i = 0; i < 5; i++) { if (i < from || i >= to) continue; float fi = float(i), near = fi >= 4.0 ? 1.0 : 0.0, cell = near > 0.5 ? 0.42 : 0.21 - 0.03 * fi; vec2 q = (p + vec2(mood.z * (1.0 + 0.25 * fi) + time * (0.020 + 0.007 * fi) + 0.02 * sin(time * 0.5 + p.y * 5.0), -time * (0.022 + 0.006 * fi))) / cell + fi * 7.3, id = floor(q); float k = h1(id + fi * 5.0); float win = max(air.y, winter() * (1.0 - air.x)), summer = mix(float(air.z > 0.5 && air.z < 1.5), float(air.w > 0.5 && air.w < 1.5), more.w), few = 0.76 + 0.17 * max(air.x, summer) * (1.0 - win) - 0.62 * win - 0.10 * mood.y, seen = clamp((k - few) * 40.0, 0.0, 1.0); if (seen <= 0.0) continue;
        vec2 o = 0.5 + 0.28 * vec2(sin(time * 0.6 + k * 60.0), cos(time * 0.45 + k * 80.0)), d = (fract(q) - o) * cell * 1080.0; float an = time * (0.5 + k) + k * 30.0, sz = near > 0.5 ? 19.0 + 14.0 * h1(id + 2.0) : 5.0 + 6.0 * h1(id + 2.0) * h1(id + 6.0) + 0.8 * fi; d = vec2(d.x * cos(an) - d.y * sin(an), d.x * sin(an) + d.y * cos(an)); float turn = 0.28 + 0.62 * abs(sin(time * 0.9 + k * 40.0)); d.y /= turn;
        float md = length(p - vec2(moonAt.x * res.x / res.y, moonAt.y)); vec3 col = mix(mix(mid.rgb, light.rgb, 0.72), mix(light.rgb, warm.rgb, 0.2), clamp(exp(-md * 1.2) + 0.45 * turn, 0.0, 1.0));
        col = mix(col, mix(seasonHi(air.z), seasonHi(air.w), more.w), mix(step(0.5, air.z), step(0.5, air.w), more.w) * 0.8);
        float fl = length(d * vec2(1.0, turn)) / (sz * (near > 0.5 ? 0.62 : 0.52)); if (win > 0.01) c = mix(c, vec3(0.93, 0.96, 1.0), smoothstep(1.15, 0.0, fl) * win * seen * (near > 0.5 ? 0.25 : 0.85));
        c = mix(c, col * (0.70 + 0.30 * smoothstep(-0.8, 0.9, d.x / sz)), petal(d, sz, near > 0.5 ? 0.85 : 0.0) * (near > 0.5 ? 0.34 : 0.92) * (1.0 - win) * seen); }
    return c;
}

const float HZ = 0.672, BASE = 0.782, G = 0.730;            // horizon; where the islet lies in the water; size of the painting
const float FOOT = 0.982; const vec2 HOLE = vec2(0.524, 0.755);
vec2 treeUV(vec2 p) { if (spray.z > 0.0) return (p - vec2(res.x / res.y + spray.x, spray.y)) / spray.zw;   // the other view: a branch from the upper right corner
    return vec2((p.x - gx * res.x / res.y) / G + HOLE.x, (p.y - BASE) / G + FOOT); }
vec2 px1() { return spray.z > 0.0 ? 1.0 / spray.zw : vec2(1.0 / G); }      // one height in pictures
vec2 sway(vec2 u) {
    float push = 1.0 + 1.6 * mood.y, gust = 0.55 + 0.45 * sin(time * 0.35) * sin(time * 0.13 + 1.0), far;
    if (spray.z > 0.0) far = clamp(length((u - vec2(1.0, 0.05)) * vec2(1.0, 0.8)) - 0.14, 0.0, 1.0);
    else far = clamp(length((u - vec2(0.50, 0.44)) * vec2(1.0, 1.1)) - 0.10, 0.0, 1.0) * max(smoothstep(0.52, 0.36, u.y), smoothstep(0.27, 0.36, abs(u.x - 0.51))) * smoothstep(0.86, 0.70, u.y);      // the crown moves, trunk and stone do not
    return u + vec2(sin(time * 0.62 + u.y * 5.0 + u.x * 3.0), 0.6 * sin(time * 0.48 + u.x * 7.0)) * far * 0.0085 * push * (0.6 + gust) + (vec2(vn(u * 34.0 + time * 0.7), vn(u * 34.0 + 30.0 - time * 0.6)) - 0.5) * far * 0.0040;
}
bool in01(vec2 u) { return u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0; }
float solid(sampler2D t, vec2 u, float lod) { return in01(u) ? textureLod(t, u, lod).a : 0.0; }
float lamp() { return (0.35 + 0.65 * (0.5 - 0.5 * cos(phase * TAU))) * (0.60 + 0.40 * moonFree); }

vec3 back(vec2 p) {                                          // everything behind the gate
    float asp = res.x / res.y; vec4 far = soft(p, 0.0), turn = changing(p), low = soft(p, 2.0), b; past = turn.w; b = heaps(p, turn); vec3 c = b.rgb;
    if (b.a < 0.997) { c = sky(p, 0.74, far) + auroraA.rgb * far.b + auroraB.rgb * far.a; c = mix(c, b.rgb, b.a); }      // nothing of sky, moon and northern light to be seen through a thick cloud
    c = ridge(c, p, 0.690, -0.10, 1.15 * max(1.0, asp / 1.9), 0.205, 0.52); c = ridge(c, vec2(asp - p.x, p.y), 0.695, -0.16, 0.92 * max(1.0, asp / 1.9), 0.150, 0.30);
    b = shoals(p, turn); c = mix(c, b.rgb, b.a);
    c = mix(c, haze.rgb * 0.8 + light.rgb * 0.14, 0.62 * exp(-pow((p.y - 0.655) / 0.045, 2.0)) * (0.45 + 0.8 * low.r));
    float veil = max(air.x, mood.w);
    if (veil > 0.0) { float cl = low.g; c = mix(c, mix(shade.rgb, haze.rgb, 0.14 + 0.28 * cl), veil * (0.42 + 0.35 * smoothstep(0.35, 0.75, cl)) * smoothstep(0.72, 0.1, p.y)); }
    if (mood.x > 0.0) { float f = low.b; c = mix(c, mix(haze.rgb, light.rgb, 0.34) * 0.62, mood.x * smoothstep(0.20, 0.66, p.y) * (0.62 + 0.38 * f)); }
    return c;
}
// the tree and the gate over c; mir 1 = their mirror image
vec3 front(vec3 c, vec2 p, float mir) {
    float asp = res.x / res.y; vec2 m = vec2(moonAt.x * asp, moonAt.y); float md = length(p - m), glow = exp(-md * 1.9), win = winter();
    vec2 to = normalize(m - p), u0 = treeUV(p), u = sway(u0);
    // moonlight pours through the ring and is cut by the stone and the branches
    if (mir < 0.5 && md < 1.1) {
        float op = soft(p, 2.0).a * past; c += mix(haze.rgb, light.rgb, 0.45) * pow(op, 2.4) * exp(-md * 2.6) * lamp() * 0.30 * smoothstep(0.9, 1.7, md / moonR) * smoothstep(1.1, 0.5, md) * smoothstep(BASE - 0.02, HZ, p.y);
    }
    if (in01(u)) {
        vec4 h = texture(hills, u); float al = max(h.a, 0.02), t = clamp(h.r, 0.0, 1.0), bl = h.g, th = 0.4, a = h.a, rock = spray.z > 0.0 ? 0.0 : h.b;
        float side = clamp(a - solid(hills, u + to * px1() * 0.0022, 0.0), 0.0, 1.0), wide_ = clamp(a - solid(hills, u + to * px1() * 0.010, 1.5), 0.0, 1.0);
        vec3 lo = mix(seasonLo(air.z), seasonLo(air.w), more.w), hi = mix(mix(seasonHi(air.z), seasonHi(air.w), more.w), vec3(0.95, 0.97, 1.0), air.y * 0.6);
        float leaf = clamp(mix(step(0.5, air.z) * step(air.z, 2.5), step(0.5, air.w) * step(air.w, 2.5), more.w), 0.0, 1.0), var_ = leaf > 0.0 ? fbm(u * 9.0) : 0.0, aut = mix(step(1.5, air.z), step(1.5, air.w), more.w);
        hi = mix(hi, mix(mix(vec3(0.16, 0.46, 0.44), vec3(0.62, 0.84, 0.56), smoothstep(0.30, 0.68, var_)), mix(vec3(0.74, 0.17, 0.17), vec3(1.0, 0.66, 0.32), smoothstep(0.32, 0.70, var_)), aut), leaf);
        float under = spray.z > 0.0 ? 0.55 : smoothstep(0.20, 0.75, u.y);           // the moon stands below the crown: its lower side is the bright one
        float lit = smoothstep(0.46, 1.0, t) * (0.56 + 0.42 * glow + 0.20 * under + 0.12 * (1.0 - th));
        vec3 petal = mix(lo, hi, clamp(lit, 0.0, 1.0)); petal *= 0.72 + 0.62 * glow; petal = mix(petal, hi, (side * 0.40 + wide_ * 0.16) * (0.2 + 0.8 * glow) * lamp());
        vec3 wood = mix(shade.rgb * 0.40, mix(mid.rgb, haze.rgb, 0.45) * 0.80, smoothstep(0.04, 0.75, t));
        wood = mix(wood, mix(haze.rgb, light.rgb, 0.7), clamp(side * 0.75 + wide_ * 0.45 * smoothstep(0.05, 0.4, t), 0.0, 1.0) * (0.15 + 0.85 * glow) * lamp());
        float cap = clamp(a - solid(hills, u - vec2(0.0, 0.012), 0.6), 0.0, 1.0); vec3 snowc = mix(mix(mid.rgb, light.rgb, 0.6), vec3(0.96, 0.98, 1.0), 0.5);
        wood = mix(wood, snowc, clamp(cap * 1.4, 0.0, 1.0) * win); petal = mix(petal, snowc, clamp(cap, 0.0, 0.8) * win);
        // the ring: old stone, its inner wall lit by the moon that stands in it
        vec3 st = mix(shade.rgb * 0.30, mix(mid.rgb, haze.rgb, 0.40) * 0.70, smoothstep(0.02, 0.46, t)); st = mix(st, mix(haze.rgb, light.rgb, 0.60), smoothstep(0.40, 0.85, t) * (0.20 + 0.70 * glow) * lamp());
        float in_ = smoothstep(0.235, 0.140, length((u0 - HOLE) * vec2(1.0, 1.05))); st *= 0.66 + 0.40 * fbm(u * 8.0 + 3.0) + 0.45 * in_ * lamp(); st += mix(haze.rgb, light.rgb, 0.55) * in_ * in_ * (0.10 + 0.30 * smoothstep(0.2, 0.7, t)) * lamp();
        st = mix(st, mix(haze.rgb, light.rgb, 0.75), clamp(side * 0.60 + wide_ * 0.30, 0.0, 1.0) * lamp()); st = mix(st, snowc, clamp(cap * 1.5, 0.0, 1.0) * win);
        wood = mix(wood, st, rock); if (spray.z <= 0.0) wood *= 1.0 - 0.50 * smoothstep(0.90, 0.985, u0.y) * (1.0 - win);
        c = mix(c, mix(wood, petal, bl), a);
    }
    return c;
}
// The water lilies: a whole bank painted in one piece, so that the leaves crowd, overlap and share one light. The water between them is ours.
// Everything rides on the swell: neighbours move alike but not the same, near ones more; flowers nod on their stems in the wind.
vec3 lilies(vec3 c, vec2 p, sampler2D tex, vec2 at, float wide) {
    vec2 size = vec2(wide, wide / 2.4), u = (p - at) / size; if (u.x < -0.01 || u.x > 1.01 || u.y < 0.0 || u.y > 1.0) return c;
    float asp = res.x / res.y, d = (p.y - HZ) / (1.0 - HZ), dep = 1.0 / (d + 0.10), lod = max(0.0, log2(1536.0 / (wide * res.y))); vec2 g = vec2((p.x - asp * 0.5) * dep, dep * 2.0);
    vec2 ride = vec2(vn(g * vec2(2.2, 1.1) + vec2(time * 0.10, 3.0)) - 0.5, vn(g * vec2(2.6, 1.3) + vec2(9.0, time * 0.17)) - 0.5) * vec2(0.0042, 0.0046) * (0.10 + d);
    float nod = textureLod(tex, u, 5.0).b; ride.x += (sin(time * 0.75 + g.x * 3.0) + 0.5 * sin(time * 1.21 + g.x * 5.0 + 2.0)) * nod * 0.0030 * (0.25 + d) * (1.0 + 1.5 * mood.y);
    u = clamp(u + ride / size, 0.002, 0.998); vec3 h = textureLod(tex, u, lod).rgb; float t = h.r * h.r, m = min(h.g + h.b, 1.0), crowd = smoothstep(0.02, 0.62, textureLod(tex, u, 5.5).g + textureLod(tex, u, 5.5).b);
    vec2 mo = vec2(moonAt.x * asp, moonAt.y); float near = exp(-abs(p.x - mo.x) * 0.75), far = smoothstep(0.30, 0.02, d);
    // the water among them lies in their shade, and shows a little of what stands over it
    float cast_ = clamp(textureLod(tex, u - vec2(0.0, 0.011), lod + 1.0).g + textureLod(tex, u - vec2(0.0, 0.011), lod + 1.0).b, 0.0, 1.0);
    float top_ = smoothstep(0.0, 0.16, u.y); crowd *= top_ * smoothstep(0.04, 0.34, d);
    float soft = textureLod(tex, u, lod + 3.5).r; t = max(t + (t - soft * soft) * 0.55 * smoothstep(0.5, 1.0, h.g), 0.0);              // veins and drops a little clearer
    vec3 w = c * mix(1.0, 0.42, max(crowd * 0.9, cast_ * 0.8 * top_)); w += mix(haze.rgb, light.rgb, 0.4) * smoothstep(0.05, 0.30, t) * crowd * 0.16;
    if (m < 0.004) return w;
    // moonlight comes and goes over the wet leaves
    float sheen = fbm(g * vec2(0.55, 0.35) + vec2(time * 0.035, -time * 0.022)), shine = (0.70 + 0.42 * near) * (0.80 + 0.42 * smoothstep(0.30, 0.72, sheen)) * (0.45 + 0.55 * lamp());
    vec3 teal = vec3(0.05, 0.45, 0.50), deep = mix(shade.rgb, vec3(0.01, 0.07, 0.11), 0.60) * 0.8, top = mix(mid.rgb, teal, 0.62) * 0.92, wet = mix(mix(haze.rgb, light.rgb, 0.60), vec3(0.45, 0.95, 0.95), 0.45);
    float aut = mix(step(1.5, air.z) * step(air.z, 2.5), step(1.5, air.w) * step(air.w, 2.5), more.w), cold = winter(), own = fbm(g * vec2(1.6, 0.9) + 40.0);
    float tl = t * shine, vein = t - soft * soft; deep = mix(deep, skyLow.rgb * 0.45 + haze.rgb * 0.16, 0.65 * smoothstep(0.60, 0.06, d)); vec3 lf = mix(deep, top, smoothstep(0.05, 0.46, tl)); lf = mix(lf, wet, smoothstep(0.44, 1.05, tl) * 0.72 + 0.35 * smoothstep(0.03, 0.16, vein) * shine);
    if (aut > 0.0) {      // autumn: they turn in blotches, here a leaf and there one, and their veins stay green the longest
        float fleck = vn(g * vec2(15.0, 8.5) + 5.0), turned = smoothstep(0.38, 0.66, own + 0.26 * (fleck - 0.5) - 0.8 * max(vein, 0.0));
        vec3 lowA = mix(shade.rgb, vec3(0.13, 0.025, 0.05), 0.60), midA = mix(vec3(0.32, 0.10, 0.12), vec3(0.47, 0.27, 0.13), smoothstep(0.44, 0.66, own + 0.25 * (fleck - 0.5))), topA = vec3(0.98, 0.70, 0.40);
        vec3 la = mix(lowA, midA, smoothstep(0.04, 0.42, tl)); la = mix(la, topA, smoothstep(0.42, 1.05, tl) * 0.60 + 0.30 * smoothstep(0.03, 0.16, vein) * shine); lf = mix(lf, la, aut * turned * 0.88);
    }
    if (cold > 0.0) {     // winter: hoar frost on rims and veins, a little snow dust where the wind has left it
        float drift = vn(g * vec2(2.6, 1.6) + 11.0), grain = vn(g * vec2(34.0, 19.0)) * 0.6 + vn(g * vec2(70.0, 40.0)) * 0.4;
        float rime = smoothstep(0.02, 0.30, vein) * (0.62 + 0.38 * drift) + 0.40 * mix(0.24, smoothstep(0.44, 0.80, grain), smoothstep(0.28, 0.58, d)) * smoothstep(0.40, 0.80, drift + 0.25 * (t - 0.4));      // far away the grains are too fine to see: an even dust
        lf = mix(lf, mix(lf, vec3(dot(lf, vec3(0.3, 0.5, 0.2))), 0.22) * vec3(0.92, 0.96, 1.04), cold); lf = mix(lf, mix(light.rgb, vec3(0.92, 0.97, 1.0), 0.6) * (0.36 + 0.52 * shine), cold * clamp(rime, 0.0, 1.0) * 0.72);
    }
    vec3 pet = mix(mix(mid.rgb, haze.rgb, 0.45) * 0.55, mix(light.rgb, vec3(1.0), 0.45), smoothstep(0.02, 0.98, t * t * (0.80 + 0.20 * t))); pet *= mix(mix(mid.rgb, light.rgb, 0.66) * 0.92, vec3(1.0), clamp(shine * 1.25 - 0.55, 0.0, 1.0)); float heart = smoothstep(0.45, 0.90, min(h.g, h.b)); pet = mix(pet, warm.rgb * (0.70 + 0.30 * t), heart * 0.85);
    vec3 plant = mix(lf, pet, smoothstep(0.25, 0.75, h.b / m)); plant += mix(haze.rgb, light.rgb, 0.6) * textureLod(tex, u, 4.0).b * 0.05;
    plant = mix(plant, c * 0.92 + haze.rgb * 0.045, far * 0.74);                       // far ones sink into the haze over the water
    return mix(w, plant, smoothstep(0.08, 0.62, m) * top_);
}
// Mist lies on the open lake where the far leaves end: long low sheets that drift, tear and close again, never quite gone. Its shape comes from the small sheet of the soft things.
vec3 mist(vec3 c, vec2 p) {
    float asp = res.x / res.y, d = (p.y - HZ) / (1.0 - HZ); if (d > 0.46) return c;
    float here = max(smoothstep(1.02, 0.42, (asp - p.x) / max(banks.y, 0.001)), 0.75 * smoothstep(0.78, 0.20, p.x / max(banks.x, 0.001))); if (here < 0.004) return c;
    float n = 0.58 * soft(p, 2.0).r + 0.42 * soft(vec2(0.35 * asp + 0.55 * p.x, 0.10 + 1.9 * (p.y - HZ)), 2.0).r;
    float lie = smoothstep(0.46, 0.14, d + 0.30 * (0.5 - n)) * smoothstep(0.0, 0.09, d);
    return mix(c, mix(haze.rgb, light.rgb, 0.18) * (0.62 + 0.50 * n), here * lie * (0.42 + 0.34 * smoothstep(0.28, 0.66, n)));
}
// Tall lotus in the corners, close to the eye: dark against the lake, silver where the moon meets a rim. Their feet are below the picture.
vec3 tall(vec3 c, vec2 p, float mid_, float high, float n) {
    float asp = res.x / res.y; vec2 u = vec2((p.x - mid_) / high + 0.5, 1.0 - (1.006 - p.y) / high); if (u.x < -0.03 || u.x > 1.03 || u.y < 0.0 || u.y > 1.0) return c;
    float up = 1.0 - u.y, push = 1.0 + 1.6 * mood.y; vec2 v = u;                      // a stem bends from its foot; the broad leaves turn a little later than their stem
    v.x += (sin(time * 0.55 + n * 2.0 + u.x * 2.2) * 0.0085 + sin(time * 0.93 + n + u.x * 5.0) * 0.0035) * up * up * push; v.y += sin(time * 0.71 + u.x * 6.0 + n * 3.0) * 0.0026 * up * push;
    v += (vec2(vn(u * 9.0 + time * 0.35), vn(u * 9.0 + 40.0 - time * 0.30)) - 0.5) * 0.0040 * up;
    if (v.x < 0.004 || v.x > 0.996 || v.y < 0.002) return c; float lod = max(0.0, log2(1024.0 / (high * res.y))); vec2 q = vec2((v.x + n) * 0.5, v.y); vec4 h = textureLod(lotus, q, lod); if (h.a < 0.01) return c;
    vec3 k = h.rgb / h.a; float t = k.r * k.r; vec2 mo = vec2(moonAt.x * asp, moonAt.y), to = normalize(mo - p); float near = exp(-length(p - mo) * 0.75);
    float side = clamp(h.a - textureLod(lotus, q + to * vec2(0.5, 1.0) * 0.0042 / high, lod).a, 0.0, 1.0), wide_ = clamp(h.a - textureLod(lotus, q + to * vec2(0.5, 1.0) * 0.016 / high, lod + 2.5).a, 0.0, 1.0);
    vec3 teal = vec3(0.04, 0.34, 0.42), deep = mix(shade.rgb, vec3(0.01, 0.05, 0.09), 0.55) * 0.55, top = mix(mid.rgb, teal, 0.60) * 0.62, rim = mix(mix(haze.rgb, light.rgb, 0.65), vec3(0.50, 0.92, 0.95), 0.30);
    float sheen = 0.80 + 0.40 * smoothstep(0.30, 0.70, vn(p * 2.3 + vec2(time * 0.10, 0.0))), foot = smoothstep(1.02, 0.80, p.y);
    vec3 lf = mix(deep, top, smoothstep(0.03, 0.42, t)); lf = mix(lf, rim, smoothstep(0.36, 0.78, t) * 0.62 * sheen * (0.45 + 0.75 * near)); lf = mix(lf, rim, clamp(side * 0.70 + wide_ * 0.28, 0.0, 1.0) * (0.30 + 0.70 * near) * lamp() * sheen);
    vec3 pet = mix(mix(mid.rgb, haze.rgb, 0.5) * 0.50, mix(light.rgb, vec3(1.0), 0.40), smoothstep(0.12, 0.85, t)); vec3 tip = mix(mix(haze.rgb, light.rgb, 0.40), vec3(0.93, 0.66, 0.86), 0.55); pet = mix(pet, tip * (0.55 + 0.45 * smoothstep(0.1, 0.6, t)), k.b * 0.62); pet *= mix(mix(mid.rgb, light.rgb, 0.66) * 0.95, vec3(1.0), clamp(near * 1.6, 0.0, 1.0)); pet += rim * side * 0.30;
    vec3 plant = mix(lf, pet, k.g) * mix(0.55, 1.0, foot); float cap = clamp(h.a - textureLod(lotus, q - vec2(0.0, 0.010), lod + 0.6).a, 0.0, 1.0); plant = mix(plant, mix(mix(mid.rgb, light.rgb, 0.6), vec3(0.96, 0.98, 1.0), 0.5), clamp(cap * 1.4, 0.0, 1.0) * winter());
    return mix(c, plant, h.a);
}
// Petals that have come down lie flat, in long drifts where the current has gathered them, and gleam when the swell tilts them.
vec3 adrift(vec3 c, vec2 p) {
    float asp = res.x / res.y, d = (p.y - HZ) / (1.0 - HZ); if (d < 0.05) return c; float dep = 1.0 / (d + 0.10);
    for (int i = 0; i < 2; i++) { float fi = float(i); vec2 g = vec2((p.x - asp * 0.5) * dep + time * 0.005, dep * 0.95) * (9.0 + 4.0 * fi) + fi * 5.7, id = floor(g); float k = h1(id + fi * 7.0);
        float gather = smoothstep(0.57, 0.76, fbm(vec2(id.x * 0.060, id.y * 0.21) + fi * 3.0)); if (k > 0.55 * gather) continue;
        vec2 e = fract(g) - 0.5 - 0.30 * (h2(id + 1.0) - 0.5) - 0.05 * vec2(sin(time * 0.3 + k * 60.0), cos(time * 0.24 + k * 90.0)); float an = h1(id + 3.0) * TAU + 0.25 * sin(time * 0.2 + k * 90.0); e = vec2(e.x * cos(an) - e.y * sin(an), e.x * sin(an) + e.y * cos(an));
        float sz = 0.095 + 0.055 * h1(id + 9.0), sh = petal(e, sz, 0.10), gl = 0.62 + 0.38 * sin(time * 0.5 + k * 300.0), near = exp(-abs(p.x - moonAt.x * asp) * 0.9);
        float here = smoothstep(0.20, 0.55, d) * (1.0 - winter()); c = mix(c, c * 0.50, 0.7 * here * petal(e + vec2(0.0, 0.03), sz * 1.30, 0.45)); vec3 col = mix(mix(mid.rgb, light.rgb, 0.50), mix(light.rgb, warm.rgb, 0.15), near * gl); col = mix(col, mix(seasonHi(air.z), seasonHi(air.w), more.w), mix(step(0.5, air.z), step(0.5, air.w), more.w) * 0.8);
        c = mix(c, col * (0.42 + 0.42 * gl * (0.4 + near)) * (0.80 + 0.35 * smoothstep(-0.1, 0.1, e.x)), sh * 0.90 * here); }
    return c;
}
void main() {
    float asp = res.x / res.y; vec2 p = vec2(qt_TexCoord0.x * asp, qt_TexCoord0.y), m = vec2(moonAt.x * asp, moonAt.y); vec3 c, glow; float here; rows = 1.0 / max(abs(dFdy(qt_TexCoord0.y)), 1e-6); nights(p, m, asp, HZ, glow, here);
    if (here <= 0.0) { fragColor = vec4(glow, 0.0) * qt_Opacity; return; }
    moonFree = soft(vec2(m.x, 0.76), 1.0).w; float cx = gx * asp;
    if (p.y < HZ) c = back(p);
    else {
        float d = (p.y - HZ) / (1.0 - HZ), dep = 1.0 / (d + 0.10); vec2 g = vec2((p.x - asp * 0.5) * dep * 0.7, dep * 2.0);
        float n1 = vn(g * vec2(1.4, 3.4) + vec2(time * 0.10, time * 0.32)) - 0.5, n2 = vn(g * vec2(3.6, 9.0) + vec2(-time * 0.13, time * 0.55)) - 0.5, n3 = vn(g * vec2(9.0, 24.0) + vec2(time * 0.2, time * 0.9)) - 0.5, wv = n1 + 0.6 * n2 + 0.5 * n3;
        vec2 s = vec2(p.x - cx, (p.y - BASE + 0.004) * 3.6); float rs = length(s * vec2(0.86, 1.0)), ring = 0.0;      // rings go out from the islet
        for (int i = 0; i < 4; i++) { float f = fract(time / 13.0 + float(i) / 4.0), rr = 0.235 + 0.50 * f; ring += exp(-pow((rs - rr) / (0.007 + 0.010 * f), 2.0)) * (1.0 - f) * (1.0 - f) * smoothstep(0.0, 0.12, f); }
        vec2 q = vec2(p.x + wv * 0.018 * (0.25 + d), HZ - (p.y - HZ) * 1.35 + wv * 0.070 * (0.12 + d) + ring * 0.012); q.y = min(q.y, HZ - 0.002);
        mirror = 1.0; c = back(q); float br = dot(c, vec3(0.3, 0.5, 0.2)); c = mix(c, mix(haze.rgb, light.rgb, 0.45) * br * 1.15, 0.75 * smoothstep(0.20, 0.55, br));   // the moon in the water takes the colour of the water
        c = mix(mix(shade.rgb, skyTop.rgb, 0.5), c, mix(0.90, 0.52, d));
        // the moon on the water: a broken path towards the eye
        float path = exp(-pow((p.x - m.x + wv * 0.05) / (0.030 + 0.085 * d), 2.0)), sp = smoothstep(0.10, 0.42, n2 + 0.8 * n3 + 0.25 * n1); c += mix(haze.rgb, light.rgb, 0.75) * path * sp * lamp() * (0.70 - 0.42 * d);
        c += mix(haze.rgb, light.rgb, 0.5) * smoothstep(0.30, 0.62, wv + 0.2) * 0.07 * exp(-abs(p.x - m.x) * 1.6); c += light.rgb * ring * 0.12;
        c = mix(c, mix(haze.rgb, light.rgb, 0.35), 0.42 * exp(-d * 26.0));
        if (p.y > BASE - 0.004) { float dd = p.y - BASE; vec2 r = vec2(p.x + wv * 0.022 * (0.2 + dd * 6.0), BASE - dd * 1.65 + wv * 0.045 * (0.10 + dd * 5.0) + ring * 0.010); vec3 f = front(c, r, 1.0); c = mix(c, f * 0.90, step(0.0004, dot(abs(f - c), vec3(1.0))) * (0.80 - 1.6 * dd)); }
    }
    if (p.y < HZ + 0.05) c = mix(c, falling(c, p, 0, 1), smoothstep(HZ + 0.05, HZ, p.y));
    if (p.y < BASE + 0.002) c = front(c, p, 0.0);
    if (spray.z <= 0.0) { float half_ = 0.262, foot = (p.y - BASE - 0.0015 + 0.010 * pow(abs(p.x - cx + 0.004) / half_, 2.0)) / 0.0022; c += mix(haze.rgb, light.rgb, 0.6) * 0.30 * exp(-foot * foot) * smoothstep(half_, half_ - 0.05, abs(p.x - cx + 0.004)) * (0.3 + 1.0 * vn(vec2(p.x * 60.0, time * 0.5))); }
    if (p.y > HZ) {
        c = adrift(c, p);
        if (banks.x > 0.0) c = lilies(c, p, bankL, vec2(0.0, HZ + banks.z), banks.x);
        if (banks.y > 0.0) c = lilies(c, p, bankR, vec2(asp - banks.y, HZ + banks.w), banks.y);
        if (spray.z > 0.0) c = mist(c, p);
    }
    if (stand.y > 0.0) c = tall(c, p, stand.x, stand.y, 0.0);
    if (stand.w > 0.0) c = tall(c, p, asp - stand.z, stand.w, 1.0);
    c = mix(c, falling(c, p, 2, 3), smoothstep(0.93, 0.70, p.y));
    c += fireflies(p, 0.60, 0.99, 0.80) * 0.9;
    if (air.x > 0.0) for (int i = 0; i < 4; i++) {
        float fi = float(i), wd = 0.011 + 0.008 * fi, ln = 0.10 + 0.03 * fi, x0 = p.x + p.y * (0.05 + 0.16 * mood.y), col_ = floor(x0 / wd), k = h1(vec2(col_, fi + 3.0));
        float y = p.y / 0.55 - rainTime * (0.62 + 0.13 * fi) * (0.88 + 0.24 * k) + k * 50.0, fy = 1.0 - fract(y), on = step(1.0 - 0.62 * air.x, h1(vec2(col_, floor(y) + fi * 31.0)));
        float at = fy / ln, x = (fract(x0 / wd) - 0.2 - 0.6 * k) * wd * res.y; c += mix(haze.rgb, light.rgb, 0.65) * on * smoothstep(0.0, 0.12, at) * smoothstep(1.0, 0.15, at) * smoothstep(0.60 + 0.26 * fi, 0.0, abs(x)) * (0.15 + 0.06 * fi); }
    c *= 1.0 - 0.30 * pow(length((qt_TexCoord0 - vec2(0.5, 0.50)) * vec2(1.05, 1.0)) * 1.28, 3.0); c *= gain;
    c += (h1(p * res.y + fract(time)) - 0.5) / 255.0;
    fragColor = vec4(c * here + glow, here) * qt_Opacity;
}
