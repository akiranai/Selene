#version 440
// moon-gate-air.frag — the soft, slow things in the air of the painted lake: mist, milky way, northern light, the drift of the clouds, haze, moonlight between
// the branches. PaintedLake.qml draws them small, moon-gate.frag only looks them up: worked out for every pixel of the screen they were two thirds of its cost.
// Three sheets, one above the other, each as wide as the screen and AIR_H heights tall:
//   first   milky way, mist, northern light: low colour, high colour
//   second  drift of the upper clouds x, y, of the lower clouds x, y
//   third   haze over the water, rain clouds, fog, how much moonlight comes through ring and branches
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o moon-gate-air.frag.qsb moon-gate-air.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D hills;      // as in moon-gate.frag
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    vec2  res;          // of the screen
    vec2  moonAt;
    float gx;
    vec4  spray;
};
const float AIR_H = 0.79, BASE = 0.782, G = 0.730, FOOT = 0.982; const vec2 HOLE = vec2(0.524, 0.755);      // as in moon-gate.frag
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
vec2 treeUV(vec2 p) { if (spray.z > 0.0) return (p - vec2(res.x / res.y + spray.x, spray.y)) / spray.zw;
    return vec2((p.x - gx * res.x / res.y) / G + HOLE.x, (p.y - BASE) / G + FOOT); }
float solid(vec2 u) { return u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0 ? textureLod(hills, u, 4.5).a : 0.0; }
vec2 drift(vec2 p, float wide, float sp) {      // the billows travel with their cloud and slowly turn over
    vec2 go = p + vec2(time * sp * wide, 0.0);
    return (vec2(fbm(go * 5.0 + vec2(0.0, time * 0.016)), fbm(go * 5.0 + vec2(31.0, 31.0 - time * 0.013))) - 0.5) * vec2(0.045, 0.15) + (vec2(vn(go * 46.0), vn(go * 46.0 + 9.0)) - 0.5) * vec2(0.005, 0.035);
}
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
    } else if (k < 1.5) o = vec4(drift(p, 2.3, 0.0022), drift(p, 1.6, 0.0046));
    else {
        o.r = fbm(vec2(p.x * 1.5 + time * 0.022, p.y * 7.0 + time * 0.010)); o.g = fbm(p * vec2(1.3, 2.6) + vec2(time * 0.05, 0.0) + 20.0); o.b = fbm(vec2(p.x * 1.3 - time * 0.020, p.y * 4.5) + 40.0);
        // from here towards the moon: how often does stone, wood or blossom stand in the way
        vec2 d = (m - p) / 9.0, q = p; float w = 0.0; if (length(m - p) < 1.1) { for (int i = 0; i < 9; i++) { float f = 1.0 - float(i) * 0.05; o.a += (1.0 - solid(treeUV(q + d * 0.5))) * f; w += f; q += d; } o.a /= w; }
    }
    fragColor = o * qt_Opacity;
}
