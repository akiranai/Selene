#version 440
// dial-face.frag - the clock behind a disc: enamel band with the twelve faces of the moon, a night sky deep in the glass, and
// the clockwork in front of it (built by scripts/build-clockwork.py, lit here); a hand for the choice, a gold one for the time,
// and an arc of light from one to the other. Lengths are the disc's own pixels (disc = 520).
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o dial-face.frag.qsb dial-face.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float side;       // the picture's side in disc pixels
    float px;         // one screen pixel in disc pixels
    float open;       // 0..1 the lines draw themselves
    float spin;       // rest of the opening turn, radians, 0 at rest
    float turn;       // the wheels, radians
    float time;
    float handA;      // the choice: angle, 0 = top, clockwise
    float handOn;     // 0..1
    float nowA;       // the hour now
    float nowOn;
    float dawn;       // 0..1 how lit the two side lamps are
    float dusk;
    float wheels;     // how strong the wheels are
    float hub;        // radius of the hole in the middle
    float heart;      // 0..1 how much of the middle is there: the hole, the small wheel round it, the balance, the hands
    float plate;      // radius of a quiet plate for words
    float cover;      // 0..1 how much of that plate is there
    float more;       // beside the moon's lamp: how much of the three others (sun, dawn, dusk) is there, 0..1
    float marks;      // 0..1 the twelve moons on the band
    float lampA;      // where the moon's lamp stands
    float outer;      // 0: the line round the clock and its lamp are drawn by another window just now
    float swing;      // the balance, radians
    float arcA;       // the light on the band: where it starts
    float arcL;       // and how far it runs, clockwise
    float arcOn;      // 0..1
    float drawn;      // 0..1 while it opens: lines of starlight draw every wheel, then the metal runs in from the middle; 1 finished
    vec4  ink;        // cream
    vec4  gold;
    vec4  enamel;
    vec4  glass;
    vec4  low;        // aurora
    vec4  high;
    vec4  warm;       // where the light starts
    float letters;    // so many words stand round the band: no lines of the scale behind them
    float lettersOn;  // 0..1
    float shine;      // 0..1 how much light the moon in the middle gives
    vec2  shineTo;    // to its bright side, 0 when it is full or new
};
layout(binding = 1) uniform sampler2D relief;
layout(binding = 2) uniform sampler2D parts;
layout(binding = 3) uniform sampler2D shade;
layout(binding = 4) uniform sampler2D hands;
const float PI = 3.14159265, TAU = 6.2831853;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 rot(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x + s * p.y, -s * p.x + c * p.y); }
float fillS(float d) { return clamp(0.5 - d / px, 0.0, 1.0); }
float lineS(float d, float w) { return clamp(0.5 + (w * 0.5 - abs(d)) / px, 0.0, 1.0) * min(1.0, w / px + 0.25); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)); }
float dia(vec2 p, vec2 r) { p = abs(p); return (p.x / r.x + p.y / r.y - 1.0) * r.x * r.y / length(r); }
float star4(vec2 p, vec2 r) { p = abs(p) / r; return (pow(pow(p.x + 1e-4, 0.72) + pow(p.y + 1e-4, 0.72), 1.3889) - 1.0) * min(r.x, r.y) * 0.85; }
vec4 over(vec4 a, vec3 c, float k) { return vec4(mix(a.rgb, c, k), a.a + (1.0 - a.a) * k); }

float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i + 0.5), h1(i + vec2(1.5, 0.5)), f.x), mix(h1(i + vec2(0.5, 1.5)), h1(i + 1.5), f.x), f.y); }
float stars(vec2 p, float cell, float share, float big, out float tint) {
    vec2 id = floor(p / cell), f = fract(p / cell); float k = h1(id + 3.0); tint = h1(id + 6.0); if (k > share) return 0.0;
    float d = length(f - 0.2 - 0.6 * vec2(h1(id + 8.0), h1(id + 5.0))) * cell, z = 0.40 + big * pow(h1(id + 1.0), 5.0); return (fillS(d - z) + 0.35 * exp(-d / (z * 1.6))) * (0.55 + 0.45 * sin(time * (0.5 + k * 5.0) + k * 90.0));
}
// one piece of the clockwork. at: its middle, a: its turn, tile: x,y,size in the picture, tone: how near and bright it is
vec3 brass() { return mix(gold.rgb, vec3(0.85, 0.70, 0.46), 0.65); }              // metal stays metal, also where the palette's gold is red or blue
float gPour = 1.0, gPen = 2.0;       // how much of a piece is metal yet; how far its outline is drawn
vec4 piece(vec4 o, vec2 p, vec2 at, float a, vec3 tile, float tone, float k) {
    if (length(p - at) > tile.z / 6.0 + 6.0) return o; float lod = max(log2(3.0 * px) - 0.35, 0.0);              // only where the piece is; the size on screen is known, so any branch may read the pictures
    vec2 q = rot(p - at, a), m = vec2(tile.z * 0.5), lo = tile.xy + 3.0, hi = tile.xy + tile.z - 3.0, S = vec2(2048.0, 1536.0);
    vec2 uv = clamp(q * 3.0 + m + tile.xy, lo, hi) / S, us = clamp(rot(p - at - vec2(3.0, 4.6), a) * 3.0 + m + tile.xy, lo + 4.0, hi - 4.0) / S;
    vec3 rel = textureLod(relief, uv, lod).rgb, prt = textureLod(parts, uv, lod).rgb; float sh = textureLod(shade, us, max(lod - 2.0, 0.0)).r;
    if (prt.r < 0.003 && sh < 0.05) return o;
    o.rgb *= 1.0 - 0.72 * smoothstep(0.05, 0.85, sh) * k * gPour;                                                   // its shadow on what lies below
    vec2 s = rot((rel.rg - 0.5) / 0.28, -a); vec3 n = normalize(vec3(s, 1.0)), L = normalize(vec3(-0.52, -0.66, 0.62)); float l = clamp(dot(n, L), 0.0, 1.0), sp = pow(clamp(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 26.0);
    float ang = atan(q.y, q.x) + a, sheen = pow(0.5 + 0.5 * cos(2.0 * (ang + 0.90)), 3.0), dirt = rel.b * 2.0;     // brushed metal: light lies across it in two fans and does not turn with it
    vec3 bronze = mix(brass(), enamel.rgb * 1.3, 0.20) * 0.92, cool = mix(glass.rgb, enamel.rgb, 0.55);
    vec3 met = mix(cool * 0.55, bronze, smoothstep(0.10, 0.95, l * (0.80 + 0.36 * sheen))) * mix(0.55, 1.0, min(dirt, 1.0)) + mix(brass(), ink.rgb, 0.55) * (sp * (0.22 + 0.40 * sheen) + max(dirt - 1.0, 0.0) * 0.62);
    vec3 ena = mix(mix(glass.rgb, enamel.rgb, 0.62) * (0.45 + 0.62 * l) * (0.95 + 0.07 * cos(atan(q.y, q.x) * 240.0) * smoothstep(50.0, 70.0, length(q))), high.rgb, 0.10 * sheen) * mix(0.6, 1.0, min(dirt, 1.0)) + ink.rgb * sp * 0.10;
    vec3 gem = mix(vec3(0.50, 0.05, 0.16), high.rgb * 0.55, 0.22) * (0.30 + 1.1 * l) + vec3(1.0, 0.80, 0.86) * pow(sp, 2.0) * 0.9 + vec3(0.55, 0.10, 0.22) * smoothstep(0.75, 0.2, l) * 0.6;
    vec3 c = mix(mix(met, ena, prt.g), gem, prt.b); c = mix(cool * 0.35, c, tone);
    if (shine > 0.004) {      // moonlight on the teeth and studs round it
        float R = max(length(p), 1.0), near_ = exp(-max(R - 48.0, 0.0) / 27.0); vec2 to = -p / R; float f = max(dot(n, normalize(vec3(to, 0.40))), 0.0);
        c += mix(high.rgb, ink.rgb, 0.72) * (0.26 * f + 1.9 * f * f * f) * near_ * tone * (1.0 - 0.6 * prt.g) * (0.30 + 0.70 * smoothstep(-0.7, 0.7, dot(-to, shineTo))) * shine;
    }
    if (gPour < 0.999) {      // only its outline yet, drawn with light
        vec3 e = textureLod(parts, uv, lod + 0.8).rgb; float ln = max(4.0 * e.r * (1.0 - e.r), 3.0 * e.g * (1.0 - e.g)), pen = gPen * 1.15 - fract(atan(q.y, q.x) / TAU + 0.75);
        o = over(o, mix(low.rgb, ink.rgb, 0.55), smoothstep(0.35, 0.95, ln) * smoothstep(0.0, 0.05, pen) * (0.55 + 0.45 * tone) * k * (1.0 - gPour)); o.rgb += ink.rgb * exp(-pen * pen * 900.0) * smoothstep(0.2, 0.8, ln) * k * (1.0 - gPour);
    }
    return over(o, c, prt.r * k * gPour);
}
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * side; float r = length(p), an = atan(p.x, -p.y), sweep = smoothstep(abs(an) / PI - 0.10, abs(an) / PI + 0.04, open * 1.12);
    float front = 0.0; if (drawn < 1.0) { sweep = smoothstep(0.0, 0.06, drawn * 1.9 - abs(an) / PI); float f = mix(-60.0, 420.0, smoothstep(0.40, 0.96, drawn)); gPour = smoothstep(f, f - 46.0, r); front = exp(-pow((r - f + 10.0) / 15.0, 2.0)) * smoothstep(0.38, 0.46, drawn); }
#define PEN(n) gPen = (drawn - 0.07 - 0.03 * float(n)) / 0.36;
    vec4 o = vec4(0.0); vec2 q = rot(p, spin);

    // outside: a thin frame that swells round four lamps, lines a geometer left
    if (r > 256.0 && outer > 0.5) {
        float quiet = smoothstep(360.0, 300.0, r); vec2 a = abs(q), m = a.x > a.y ? vec2(a.x, a.y) : vec2(a.y, a.x);
        bool top = q.y < 0.0 && a.y > a.x; float lamp = length(rot(q, lampA) - vec2(0.0, -308.0)) - 27.0; if (more > 0.001 && !top) lamp = min(lamp, length(m - vec2(308.0 - 26.0 * (1.0 - more), 0.0)) - mix(-22.0, 27.0, more)); float frame = smin(r - 286.0, lamp - 4.0, 16.0);
        vec2 dg = rot(a, -PI * 0.25); float corner = star4(vec2(abs(length(a) - 286.0), abs(a.x - a.y) * 0.7071), vec2(11.0, 4.6));
        vec3 g = gold.rgb * 0.62;
        o = over(o, g, lineS(frame, 1.5) * 0.62 * sweep); o = over(o, g, lineS(frame - 4.0, 0.8) * 0.30 * sweep);
        o = over(o, g, lineS(r - 346.0, 0.8) * 0.26 * sweep * step(0.0, lamp)); o = over(o, g, lineS(r - 272.0, 0.7) * 0.34 * sweep * step(0.0, lamp));
        float cons = lineS(length(a - vec2(202.0)) - 92.0, 0.7) + lineS(a.x - a.y, 0.7) * step(292.0, r) + lineS(a.x * 0.5 + a.y * 0.8660 - 314.0, 0.7) + lineS(a.y * 0.5 + a.x * 0.8660 - 314.0, 0.7);
        o = over(o, g, min(cons, 1.0) * 0.17 * sweep * quiet * step(4.0, frame));
        o = over(o, enamel.rgb * 0.55, fillS(corner) * 0.9 * sweep); o = over(o, ink.rgb, lineS(corner, 1.0) * 0.70 * sweep);
        float lit = q.x < 0.0 ? dawn : dusk, sidey = step(a.y, a.x) * more;
        o = over(o, mix(glass.rgb, enamel.rgb, 0.30), fillS(lamp) * 0.86 * sweep); o = over(o, gold.rgb * 0.85, lineS(lamp, 1.2) * 0.75 * sweep);
        if (sidey > 0.02 && lamp < 2.0) { vec2 e = p - vec2(sign(p.x) * 308.0, 5.0); vec3 lc = p.x < 0.0 ? mix(gold.rgb, ink.rgb, 0.5) : mix(gold.rgb, high.rgb, 0.40); lc = mix(ink.rgb * 0.50, lc * 1.05, lit); float er = length(e), ea = atan(e.x, -e.y), s = PI / 6.0, b = mod(ea + s * 0.5, s) - s * 0.5;
            float sun = max(er - 7.0, e.y), ray = max(dia(vec2(er * cos(b) - 13.0, er * sin(b)), vec2(3.6, 1.3)), e.y + 1.0), hz = max(abs(e.y - 3.2) - 0.55, abs(e.x) - 14.0 + abs(e.y - 3.2) * 6.0);
            o = over(o, lc, exp(-max(sun, 0.0) / 9.0) * 0.26 * lit * step(lamp, 0.0) * sweep); o = over(o, lc, max(fillS(sun), max(fillS(ray), fillS(hz))) * sweep * more * (0.75 + 0.25 * lit)); }
    }
    // dark glass with a little night in it, the wheels moving under it
    if (cover > 0.995 && r < plate - 3.0) o = vec4(glass.rgb * 0.5, 0.84 * smoothstep(0.0, 0.5, open));       // nothing of it is seen under the plate
    else if (r < 238.0) {
        float g = fillS(r - 234.0) * smoothstep(0.0, 0.18, drawn); vec3 c = mix(glass.rgb * 0.60, mix(glass.rgb, enamel.rgb, 0.35), smoothstep(60.0, 236.0, r + p.y * 0.25)); 
        // the night deep in the glass: a drift of cloud in the aurora's colours, near and far stars, now and then a falling one
        vec2 np = p / 82.0 + vec2(time * 0.006, 0.0); float n1 = vn(np * 1.3 + 4.0) * 0.6 + vn(np * 3.1 + 9.0) * 0.28 + vn(np * 7.0) * 0.12, n2 = vn(np * 1.1 + 21.0) * 0.65 + vn(np * 2.9 + 30.0) * 0.35;
        c += (mix(low.rgb, high.rgb, smoothstep(0.35, 0.65, n2)) * 0.36 * smoothstep(0.42, 0.80, n1) + warm.rgb * 0.13 * smoothstep(0.60, 0.85, n1 * 0.6 + n2 * 0.5)) * (0.55 + 0.45 * smoothstep(-160.0, 160.0, p.x + p.y));
        float t1, t2, t3; vec2 par = vec2(time * 0.05, time * 0.02); float s1 = stars(p + par * 6.0, 9.0, 0.30, 0.35, t1), s2 = stars(p + par * 14.0 + 40.0, 21.0, 0.36, 1.10, t2), s3 = stars(p + 90.0, 60.0, 0.22, 1.5, t3);
        c += mix(low.rgb, ink.rgb, t1) * s1 * 0.38 + mix(t2 < 0.25 ? warm.rgb : t2 < 0.5 ? high.rgb : low.rgb, ink.rgb, 0.45) * s2 * 0.75 + ink.rgb * s3 * 0.8;
        float ft = fract(time / 8.0), fi = floor(time / 8.0) + 1.0, fp = clamp(ft / 0.16, 0.0, 1.0); if (ft < 0.16) { vec2 a = vec2(h1(vec2(fi, 2.0)) * 220.0 - 60.0, h1(vec2(fi, 7.0)) * 160.0 - 170.0), dr = normalize(vec2(-0.86, 0.50)), e = p - a - dr * fp * 130.0; float al = dot(e, dr), ac_ = abs(dot(e, vec2(-dr.y, dr.x))); c += ink.rgb * smoothstep(-55.0, 0.0, al) * step(al, 0.0) * smoothstep(1.3, 0.2, ac_) * sin(fp * PI) * 0.9; }
        o = over(o, c, g * 0.84 * smoothstep(0.0, 0.5, open));
        // the clockwork: a great wheel with teeth on both sides, the crown in the middle runs on its inner ones, two more on its outer ones
        float A = turn + spin * 1.6, fB = 0.30, fC = -1.12, fH = -0.67474; vec2 cA = vec2(-50.0, 40.0), cB = cA + 239.0 * vec2(cos(fB), sin(fB)), cC = cA + 199.0 * vec2(cos(fC), sin(fC)), cD = vec2(131.0, -41.0);
        float tB = fB + PI - PI / 40.0 + 2.0 * (fB - A), tC = fC + PI - PI / 20.0 + 4.0 * (fC - A), tH = fH + 62.0 / 30.0 * (A - fH) - PI / 30.0, in_ = fillS(r - 233.0) * wheels * smoothstep(0.25, 0.8, open);
        // far below: a dim pair, out of the light, and engraved circles
        PEN(0) o = piece(o, p, vec2(92.0, -122.0), -A * 0.5 + 1.0, vec3(0.0, 0.0, 1024.0), 0.16, in_ * 0.55); PEN(1) o = piece(o, p, vec2(-150.0, -92.0), A * 1.1, vec3(1024.0, 0.0, 544.0), 0.20, in_ * 0.60);
        float ec = length(p - 34.0 * vec2(cos(A), -sin(A))) - 152.0, ea = atan(p.y, p.x), et = TAU / 120.0; vec3 thin = mix(gold.rgb, enamel.rgb, 0.35) * 0.8;
        o = over(o, thin, max(lineS(ec, 0.9), max(lineS(ec + 8.0, 0.6), lineS(r * sin(mod(ea - A + et * 0.5, et) - et * 0.5), 0.6) * step(abs(ec + 4.0), 3.4)) * 0.7) * 0.42 * in_);
        PEN(2) o = piece(o, p, cB, tB, vec3(1024.0, 0.0, 544.0), 0.80, in_); PEN(3) o = piece(o, p, cC, tC, vec3(1440.0, 544.0, 288.0), 0.86, in_);
        PEN(1.6) o = piece(o, p, cA, A, vec3(0.0, 0.0, 1024.0), 0.90, in_);
        float ih = in_ * heart; PEN(4) if (heart > 0.004) o = piece(o, p, vec2(0.0), tH, vec3(1024.0, 544.0, 416.0), 1.0, ih);
        // the balance swings under its bridge; the spring breathes with it
        if (heart > 0.004) { vec2 e = p - cD; float er = length(e), sw = swing * (1.0 - er / 27.0), sp_ = (er / 3.6 - (atan(e.y, e.x) - sw) / TAU); PEN(5) o = piece(o, p, cD, swing + 0.4, vec3(1024.0, 960.0, 320.0), 0.96, ih);
            if (er < 26.0) o = over(o, mix(brass(), ink.rgb, 0.45), lineS((fract(sp_) - 0.5) * 3.6, 0.7) * smoothstep(26.0, 24.0, er) * 0.80 * ih * gPour);
            PEN(6) float fa = -0.27; o = piece(o, p, cD + rot(vec2(40.0, 0.0), -fa), fa, vec3(0.0, 1024.0, 480.0), 1.0, ih); }
    }
    o.rgb += mix(warm.rgb, ink.rgb, 0.45) * front * 0.75 * o.a;       // the metal runs in
    if (cover > 0.004 && r < plate + 24.0) { float d = r - plate, there = sweep * cover, point = handOn * cover; o = over(o, glass.rgb * 0.16, exp(-max(d, 0.0) / 5.0) * 0.55 * smoothstep(0.2, 0.8, open) * cover); o = over(o, mix(glass.rgb * 0.62, mix(glass.rgb, enamel.rgb, 0.18), smoothstep(-plate, plate, p.y)), fillS(d) * 0.94 * smoothstep(0.1, 0.6, open) * cover);
        o = over(o, ink.rgb, lineS(d, 1.2) * 0.55 * there); o = over(o, gold.rgb, lineS(d + 4.0, 0.7) * 0.45 * there); float s = TAU / 60.0, b = mod(an + s * 0.5, s) - s * 0.5; o = over(o, ink.rgb, fillS(length(vec2(r * sin(b), d - 5.0)) - 0.8) * 0.30 * there);
        if (point > 0.01) { vec2 h = rot(p, handA); float t = star4(h - vec2(0.0, -plate - 9.0), vec2(5.0, 12.0)); o = over(o, glass.rgb * 0.3, exp(-max(t, 0.0) / 2.0) * 0.6 * point); o = over(o, ink.rgb, fillS(t) * point); } }
    // the glass above it all: a long gleam at the upper left, a breath of light at the lower right
    if (r < 236.0) { float g = smoothstep(236.0, 226.0, r) * smoothstep(196.0, 230.0, r + 12.0 * sin(an * 2.0)), a1 = exp(-pow((an + 0.95) / 0.42, 2.0)), a2 = exp(-pow((an - 2.15) / 0.26, 2.0)); o = over(o, ink.rgb, g * (0.15 * a1 + 0.07 * a2) * smoothstep(0.6, 1.0, open)); }
    // the enamel band
    float band = abs(r - 246.0) - 12.0;
    if (band < 3.0) {
        float ba = atan(q.x, -q.y), t1 = TAU / 240.0, tk = r * sin(mod(ba + t1 * 0.5, t1) - t1 * 0.5), t2 = TAU / 24.0, tb = r * sin(mod(ba + t2 * 0.5, t2) - t2 * 0.5);
        float clear_ = 1.0; if (lettersOn > 0.004) { float s = TAU / max(letters, 1.0); clear_ = mix(1.0, smoothstep(9.0, 12.5, r * abs(sin(mod(ba + s * 0.5, s) - s * 0.5))), lettersOn); }
        vec3 c = mix(mix(glass.rgb, enamel.rgb, 0.34), mix(glass.rgb, enamel.rgb, 0.62), smoothstep(236.0, 257.0, r)) * (0.90 + 0.22 * cos(ba + 0.8));
        o = over(o, c, fillS(band) * 0.93 * sweep * max(gPour, 0.12)); o = over(o, ink.rgb, lineS(tk, 0.55) * step(238.5, r) * step(r, 253.5) * 0.16 * sweep * clear_); o = over(o, ink.rgb, lineS(tb, 1.0) * step(238.0, r) * step(r, 254.0) * 0.30 * sweep * clear_);
        float gl = mod(an - time * 0.42 + PI, TAU) - PI; o = over(o, ink.rgb, exp(-gl * gl * 14.0) * 0.13 * fillS(band) * smoothstep(0.9, 1.0, open));     // a gleam that walks round once in 15 s
        o = over(o, ink.rgb, max(lineS(r - 234.0, 1.3), lineS(r - 258.0, 1.3)) * 0.80 * sweep); o = over(o, gold.rgb, lineS(r - 255.0, 0.6) * 0.45 * sweep);
    }
    // the light: from the time (or the menu's own hour) round to the choice, evening red to moonlight
    float da = mod(an - handA + PI, TAU) - PI, near = smoothstep(0.52, 0.0, abs(da)) * handOn;
    { float al = mod(an - arcA, TAU), u = clamp(al / max(arcL, 0.02), 0.0, 1.0), aa = 1.2 / max(r, 1.0), on = smoothstep(-aa, aa, al) * smoothstep(aa, -aa, al - arcL) * handOn * arcOn, soft = smoothstep(0.0, 0.10, al) * smoothstep(0.05, -0.10, al - arcL) * handOn * arcOn;
      vec3 ac = u < 0.5 ? mix(warm.rgb, high.rgb, smoothstep(0.0, 0.5, u)) : mix(high.rgb, low.rgb, smoothstep(0.5, 1.0, u)); float run = exp(-pow((fract(time * 0.16) * 1.4 - 0.2 - u) * 7.0, 2.0));
      if (r < 236.0) o = over(o, ac, exp(-(236.0 - r) / 15.0) * (0.42 + 0.25 * run) * soft); else if (r < 262.0) o = over(o, ac, (0.16 + 0.10 * run) * soft * smoothstep(262.0, 250.0, r));
      o = over(o, mix(ac, ink.rgb, 0.14 + 0.45 * run), fillS(abs(r - 234.6) - 2.3) * on); }
    // twelve faces of the moon, full at the top, small stars between
    if (marks > 0.004) { float mk = sweep * marks, s = TAU / 12.0, ba = atan(q.x, -q.y), i = floor(ba / s + 0.5), b = ba - i * s; vec2 e = vec2(sin(b), cos(b)) * r - vec2(0.0, 258.0); e = rot(e, -(i * s)); float card = step(abs(mod(i, 3.0)), 0.1), R = 5.2 + 2.6 * card, d = length(e) - R;
      if (d < 5.0) { float ph = i * s, z = sqrt(max(1.0 - dot(e, e) / (R * R), 0.0)), litS = e.x / R * -sin(ph) + z * cos(ph); if (abs(i) > 5.5) litS = -1.0; if (abs(i) < 0.5) litS = 1.0;
        float sel = smoothstep(0.20, 0.05, abs(mod(i * s - handA + PI, TAU) - PI)) * handOn; o = over(o, enamel.rgb * 0.42, fillS(d - 2.0) * mk); o = over(o, ink.rgb, fillS(d) * smoothstep(-0.06, 0.06, litS) * mk); o = over(o, ink.rgb, lineS(d, 1.0) * 0.85 * mk); o = over(o, mix(high.rgb, ink.rgb, 0.4), exp(-max(d, 0.0) / 2.2) * 0.5 * sel * marks * step(0.0, d)); }
      float hb = mod(ba, s) - s * 0.5; vec2 h = vec2(sin(hb), cos(hb)) * r - vec2(0.0, 258.0); float hd = star4(h, vec2(3.0, 5.6)); if (hd < 3.0) { o = over(o, enamel.rgb * 0.42, fillS(hd - 1.3) * mk); o = over(o, ink.rgb, fillS(hd) * 0.95 * mk); } }
    // the hands
    if (r < 182.0 && heart > 0.004) for (int n = 0; n < 2; n++) {
        float on = (n == 0 ? nowOn : handOn) * heart, aa = n == 0 ? nowA : handA; vec2 h = rot(p, aa); h = vec2(-h.y, h.x); vec2 hs = rot(p - vec2(2.6, 4.0), aa); hs = vec2(-hs.y, hs.x); if (h.x < 0.0) continue;
        vec2 row = vec2(0.0, n == 0 ? 384.0 : 128.0), S = vec2(1024.0, 512.0), lim = vec2(1.0, 124.0); vec2 u1 = (row + vec2(clamp(h.x * 6.0, 1.0, 1023.0), clamp(h.y * 6.0, -lim.y, lim.y))) / S, u2 = (row + vec2(clamp(hs.x * 6.0, 1.0, 1023.0), clamp(hs.y * 6.0, -lim.y, lim.y))) / S, d = vec2(3.0, 0.0);
        float hl = max(log2(6.0 * px) - 0.35, 0.0); vec3 t = textureLod(hands, u1, hl).rgb; float sh = textureLod(hands, u2, max(hl, 1.5)).r;      // painted six times as large: read as coarse as it is shown, else every edge is a staircase
        vec2 gr = vec2(textureLod(hands, u1 + d.xy / S, max(hl - 0.5, 0.5)).g - textureLod(hands, u1 - d.xy / S, max(hl - 0.5, 0.5)).g, textureLod(hands, u1 + d.yx / S, max(hl - 0.5, 0.5)).g - textureLod(hands, u1 - d.yx / S, max(hl - 0.5, 0.5)).g); gr = rot(vec2(gr.y, -gr.x), -aa); float l = clamp(0.80 + 0.75 * dot(-gr, vec2(-0.6, -0.8)), 0.30, 1.25);
        o.rgb *= 1.0 - 0.60 * sh * on; vec3 c = n == 0 ? mix(brass(), ink.rgb, 0.15) : ink.rgb; o = over(o, mix(mix(enamel.rgb, c, 0.45), c, clamp(l, 0.0, 1.0)) + ink.rgb * max(l - 1.0, 0.0) * 0.5, t.r * on);
    }
    if (heart > 0.004) { o = over(o, glass.rgb * 0.55, fillS(r - hub) * 0.90 * smoothstep(0.1, 0.6, open) * heart); o = over(o, ink.rgb, lineS(r - hub, 1.5) * 0.85 * sweep * heart); o = over(o, gold.rgb, lineS(r - hub + 4.0, 0.7) * 0.5 * sweep * heart); }
    fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity;
}
