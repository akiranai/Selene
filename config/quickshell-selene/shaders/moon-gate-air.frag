#version 440
// moon-gate-air.frag — the soft, slow things in the air of the painted lake: mist, milky way, northern light, the drift of the clouds, haze, moonlight between
// the branches. PaintedLake.qml draws them small, moon-gate.frag only looks them up: worked out for every pixel of the screen they were two thirds of its cost.
// Three sheets, one above the other, each as wide as the screen and AIR_H heights tall:
//   first   milky way, mist, northern light: low colour, high colour
//   second  the clouds: whole heaps rising and sinking x, y, where they wear thin; how much moonlight comes past them, and below FREE how much of the moon is free
//   third   haze over the water, rain clouds, fog, how much moonlight comes through ring and branches
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o moon-gate-air.frag.qsb moon-gate-air.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D hills;      // as in moon-gate.frag
layout(binding = 2) uniform sampler2D clouds;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    vec2  res;          // of the screen
    vec2  moonAt;
    float gx;
    vec4  spray;
    float moonR;
    float phase;
};
const float AIR_H = 0.79, FREE = 0.72, BASE = 0.782, G = 0.730, FOOT = 0.982, TAU = 6.2831853; const vec2 HOLE = vec2(0.524, 0.755);      // as in moon-gate.frag
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
vec2 treeUV(vec2 p) { if (spray.z > 0.0) return (p - vec2(res.x / res.y + spray.x, spray.y)) / spray.zw;
    return vec2((p.x - gx * res.x / res.y) / G + HOLE.x, (p.y - BASE) / G + FOOT); }
float solid(vec2 u) { return u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0 ? textureLod(hills, u, 4.5).a : 0.0; }
vec4 turning(vec2 p) {      // whole heaps rise and sink (x, y); here and there the cloud wears thin and closes again (z)
    vec2 g = p + vec2(time * 0.0062, 0.0), swell = vec2(vn(g * vec2(2.6, 3.1) + vec2(time * 0.0031, -time * 0.0068)), vn(g * vec2(2.9, 2.7) + vec2(31.0 - time * 0.0052, 31.0 + time * 0.0049))) - 0.5;      // one wide wave, so that no stroke of the brush is pulled long
    return vec4(swell * 0.075, smoothstep(0.42, 0.68, fbm(g * vec2(2.5, 4.0) + vec2(7.0 + time * 0.0060, 50.0 - time * 0.0085))), 0.0);
}
// how much of the light passes the clouds at p: the banks of moon-gate.frag, seen without their fine detail and without their changes
float gap(vec2 p, float foot, float slot, float sp, float n, float lod, float second) {
    float X = p.x + time * sp + n * 7.0, i = floor(X / slot), r2 = h1(vec2(i, 17.0 + n)); vec2 sz = (n < 0.5 ? vec2(2048.0, 576.0) : vec2(1024.0, 288.0)) / 1440.0 * (0.84 + 0.16 * r2), u = vec2(X - i * slot - (slot - sz.x) * h1(vec2(i, 3.0 + n)), p.y - foot + sz.y) / sz;
    if (u.x <= 0.0 || u.x >= 1.0 || u.y <= 0.0 || u.y >= 1.0) return 1.0; if (r2 < 0.5) u.x = 1.0 - u.x;
    vec4 h = textureLod(clouds, (n < 0.5 ? vec2(u.x, (mod(i, 3.0) + u.y) * 0.25) : vec2((mod(i, 2.0) + u.x) * 0.5, 0.75 + (mod(floor(i * 0.5), 2.0) + u.y) * 0.125) + vec2(0.0, second)) * vec2(1.0, 0.5), lod); return smoothstep(0.62, 0.14, h.b / h.a);
}
float past(vec2 p, float lod, float second) { return gap(p, spray.z > 0.0 ? 0.575 : 0.545, 2.75, 0.0050, 0.0, lod, second) * gap(p, 0.700, 1.35, 0.0074, 1.0, lod, second); }      // second: 0 the first painting of a bank, 1 the second; asked in turn, for the cloud is somewhere between them
void main() {
    float asp = res.x / res.y, k = floor(qt_TexCoord0.y * 3.0); vec2 p = vec2(qt_TexCoord0.x * asp, fract(qt_TexCoord0.y * 3.0) * AIR_H), m = vec2(moonAt.x * asp, moonAt.y); vec4 o = vec4(0.0);
    if (k < 0.5) {
        float band = dot(p - vec2(asp * 0.30, 0.18), normalize(vec2(0.52, 1.0)));
        o.r = exp(-band * band * 34.0) * smoothstep(0.30, 0.78, fbm(p * vec2(3.0, 3.6) + 4.0));
        // thin mist on the night wind: it drifts the way the petals fly, and changes its shape on the way
        vec2 bend = vec2(fbm(p * 1.7 + vec2(time * 0.016, 3.0)), fbm(p * 1.7 + vec2(9.0, -time * 0.013))) - 0.5;
        o.g = smoothstep(0.42, 0.86, fbm(p * vec2(2.3, 3.1) + bend * 1.9 + vec2(time * 0.042, time * 0.007) + 4.0)) * exp(-band * band * 7.0);
        // northern light: two slow curtains, brightest away from the moon
        for (int i = 0; i < 2; i++) { float fi = float(i), x = p.x * (0.9 + 0.35 * fi) + fi * 3.1, fold = (fbm(vec2(x * 1.1 + time * 0.010, time * 0.012 + fi * 7.0)) - 0.5) * 0.42 + 0.05 * sin(x * 3.0 + time * 0.05), foot = 0.43 - 0.10 * fi + fold * 0.55, v = (foot - p.y) / (0.34 + 0.12 * fi);
            if (v < -0.12) continue; float ray = 0.55 + 0.45 * vn(vec2(x * 15.0 + fold * 16.0 + time * 0.05, fi * 9.0 + time * 0.03)) + 0.35 * (vn(vec2(x * 46.0 + fold * 40.0, time * 0.06)) - 0.5), body = smoothstep(-0.12, 0.10, v) * exp(-max(v, 0.0) * 2.7) * ray, part = smoothstep(0.30, 0.68, fbm(vec2(x * 0.8 - time * 0.008, 5.0 + fi * 4.0 + time * 0.006)));
            float much = body * part * (0.46 - 0.12 * fi) * smoothstep(0.12, 0.75, length(p - m)), up = clamp(v * 1.15, 0.0, 1.0); o.ba += much * vec2(1.0 - up, up); }
    } else if (k < 1.5) {
        o = turning(p); vec2 c = m + moonR * 0.40 * sin(phase * TAU) * vec2(0.94, -0.33), d = c - p; float l = length(d); o.w = 1.0;      // c: the middle of its lit side
        if (p.y > FREE) { o.w = 0.0; for (int i = 0; i < 12; i++) { float f = float(i) * 2.4; o.w += past(c + moonR * 0.75 * sqrt((float(i) + 0.5) / 12.0) * vec2(cos(f), sin(f)), 3.5, mod(float(i), 2.0)) / 12.0; } }
        else if (l < 1.2) { float w = 0.0, lod = clamp(log2(l * 150.0), 3.2, 5.0); o.w = 0.0; for (int i = 0; i < 9; i++) { float f = (float(i) + 0.5) / 9.0; o.w += past(p + d * f, lod, mod(float(i), 2.0)) * (0.6 + f); w += 0.6 + f; } o.w = mix(o.w / w, 1.0, smoothstep(0.9, 1.2, l)); }
    } else {
        o.r = fbm(vec2(p.x * 1.5 + time * 0.022, p.y * 7.0 + time * 0.010)); o.g = fbm(p * vec2(1.3, 2.6) + vec2(time * 0.05, 0.0) + 20.0); o.b = fbm(vec2(p.x * 1.3 - time * 0.020, p.y * 4.5) + 40.0);
        // from here towards the moon: how often does stone, wood or blossom stand in the way
        vec2 d = (m - p) / 9.0, q = p; float w = 0.0; if (length(m - p) < 1.1) { for (int i = 0; i < 9; i++) { float f = 1.0 - float(i) * 0.05; o.a += (1.0 - solid(treeUV(q + d * 0.5))) * f; w += f; q += d; } o.a /= w; }
    }
    fragColor = o * qt_Opacity;
}
