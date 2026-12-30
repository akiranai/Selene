#version 440
// trail-petal.frag - what falls from the pointer, lit from the upper left: a petal of the cherry, notched and veined; a whole blossom; a painted leaf in the colours of the season; a crystal
// of snow. All of it goes in crumbs of light. See trail-petal.vert
layout(location = 0) in vec4 on_;
layout(location = 1) in vec4 n;
layout(location = 2) in vec4 eye;
layout(location = 3) in vec4 dice;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D leaves;      // four of them side by side: two maples, ginkgo, cherry. r light, g how far it has turned, b veins, all times a
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float unit;        // the size of the trail
    vec2  blown;       // px the air has gone since the last piece was let go
    vec2  breath;      // px a second it goes now
    float stir;        // 0 an even wind that takes all alike, 1 a real one: a large piece more than a small one, and each a little late
    float own;         // 1: colours of one's own
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11; mat4 a12; mat4 a13; mat4 a14; mat4 a15;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11; mat4 b12; mat4 b13; mat4 b14; mat4 b15;
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm; vec4 gold;
};
const float TAU = 6.2831853;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
// it goes in crumbs: how much is left here, how brightly it burns along the edge. inward: how much sooner the rim goes than the heart
vec2 crumbs(vec2 p, vec2 q, float inward) { float z = on_.z * 1.32, grain = mix(0.62 * wave(vec2(p.x + fract(on_.w) * 71.0, p.y)) + 0.38 * wave(vec2(q.x, q.y + fract(on_.w) * 37.0)), 1.0 - min(length(on_.xy), 1.0), inward); return vec2(smoothstep(z - 0.30, z - 0.12, grain), (1.0 - smoothstep(z - 0.12, z + 0.10, grain)) * step(0.001, on_.z)); }
// a petal, a across, b along (0 its base), d how far inside: deep at its base, light at the tip, with veins
vec3 cherry(float a, float b, float d, vec3 N, vec3 L, vec3 V, float back) {
    float lit = 0.5 + 0.5 * dot(N, L), row = a / (0.32 + b) * 3.5, vein = abs(fract(row + 0.5) - 0.5) * 2.0, near = 1.0 - smoothstep(0.16, 0.42, fwidth(row));      // no veins where they would only be dots
    vec3 deep = mix(middle.rgb, high.rgb, 0.40) * 1.12, half_ = mix(middle.rgb, light.rgb, 0.60), c = mix(mix(deep, half_, smoothstep(0.02, 0.30, b)), mix(light.rgb, vec3(1.0), 0.35), smoothstep(0.18, 0.78, b)); c = mix(c, half_, 0.34 * back);
    c *= 0.58 + 0.56 * lit; c = mix(c, half_ * (0.62 + 0.40 * lit), smoothstep(0.20, 0.0, vein) * smoothstep(0.08, 0.45, b) * 0.34 * near + 0.46 * (1.0 - smoothstep(0.0, 0.20, d))); return c + light.rgb * pow(max(dot(N, normalize(L + V)), 0.0), 26.0) * 0.22;
}
float notch(float a) { return 1.0 - 0.13 * exp(-a * a * 34.0); }
float wide(float a, float y) { return 1.90 * pow(max(y, 0.0001), 0.62) * pow(max(1.0 - y / notch(a), 0.0), 0.36); }      // half of its width
// five petals, two below, two above, one between; when it goes they come apart, and the heart is left
vec4 blossom(vec2 p) {
    float px = length(fwidth(p)) * 0.7; vec4 o = vec4(mix(middle.rgb, high.rgb, 0.45) * 0.72, 1.0) * smoothstep(0.5 * px, -0.5 * px, length(p) - 0.17 - 0.035 * cos(5.0 * atan(p.y, p.x) + dice.x * TAU));
    for (int j = 0; j < 5; j++) {
        float f = float(j), r = fract(dice.x * 5.3 + f * 0.618), an = (2.0 * f + 0.22 * (r - 0.5)) * TAU / 5.0, len = 0.90 + 0.10 * r; vec2 to = vec2(cos(an), sin(an)), side = vec2(-to.y, to.x);
        float a = dot(p, side) / (0.50 * len), y = (dot(p, to) - 0.42 * smoothstep(0.55 * r, 1.0, dice.w)) / len, out_ = 2.1 * ((y > 0.0 ? pow(y, 1.722) : y) * (1.0 - max(y, 0.0) / notch(a)) - pow(abs(a) / 1.90, 2.778)), al = clamp(out_ / max(fwidth(out_), 0.001) + 0.5, 0.0, 1.0);      // the same outline as wide(), but as steep at the tip as at the sides
        vec3 N = normalize(vec3(-2.0 * eye.w * p - side * (0.55 * a + 0.5 * (r - 0.5)), 1.0)); float back = step(dot(N, eye.xyz), 0.0); N = mix(N, -N, back);
        o.rgb *= mix(vec3(1.0), mix(middle.rgb, light.rgb, 0.45), 0.62 * smoothstep(-0.42, 0.0, out_) * step(0.0, y)); o = mix(o, vec4(cherry(a, max(y, 0.0), max(wide(a, y) - abs(a), 0.0), N, n.xyz, eye.xyz, back), 1.0), al);
    }
    if (dot(p, p) < 0.5) {      // stamens stand up from the heart
        vec2 up = eye.xy / max(eye.z, 0.35) * 0.22;
        for (int j = 0; j < 9; j++) { float f = float(j), r = fract(dice.y * 7.7 + f * 0.618), an = (f + 0.6 * r) * TAU / 9.0; vec2 tip = vec2(cos(an), sin(an)) * (0.20 + 0.17 * r) - up * (0.8 + 0.4 * r); float h = clamp(dot(p, tip) / dot(tip, tip), 0.0, 1.0), l = length(p - tip * h), e = max(0.052, 0.62 * px);
            o = mix(o, vec4(mix(middle.rgb, light.rgb, 0.80), 1.0), 0.55 * smoothstep(0.012 + px, 0.012, l)); o = mix(o, vec4(mix(gold.rgb, warm.rgb, 0.35) * (0.80 + 0.30 * r), 1.0), smoothstep(e + 0.5 * px, e - 0.5 * px, length(p - tip))); }
    }
    return vec4(o.rgb / max(o.a, 0.001), o.a);
}
vec3 tones(vec3 a, vec3 b, vec3 c, float k) { return k < 0.5 ? mix(a, b, k * 2.0) : mix(b, c, k * 2.0 - 1.0); }
vec4 leaf(vec2 p, float kind) {
    vec4 h = texture(leaves, vec2((floor(dice.x * 3.999) + clamp(p.x * 0.5 + 0.5, 0.012, 0.988)) * 0.25, clamp(p.y * 0.5 + 0.5, 0.012, 0.988)), -0.5); if (h.a < 0.01) return vec4(0.0); h.rgb /= h.a;
    vec3 N = normalize(vec3(-(2.0 * eye.w * p.x + dice.w * p.y), -(1.2 * eye.w * p.y + dice.w * p.x), 1.0)); float back = step(dot(N, eye.xyz), 0.0); N = mix(N, -N, back); float lit = 0.5 + 0.5 * dot(N, n.xyz), k; vec3 c;
    if (own > 0.5) { k = clamp(0.95 - 0.60 * h.g - 0.55 * dice.y + 0.40 * h.r, 0.0, 1.0); c = tones(middle.rgb, low.rgb, high.rgb, k); }
    else if (kind < 2.5) { k = clamp(0.05 + 0.62 * dice.y + 0.45 * h.r - 0.10 * h.g, 0.0, 1.0); c = tones(vec3(0.16, 0.46, 0.44), vec3(0.38, 0.66, 0.50), vec3(0.62, 0.84, 0.56), k); }
    else if (kind < 3.5) { k = clamp((dice.x < 0.5 ? 0.92 : dice.x < 0.75 ? 1.25 : 1.05) - 0.55 * h.g - 0.80 * dice.y * step(0.125, abs(dice.x - 0.625)) + 0.30 * h.r, 0.0, 1.0); c = warm.rgb * tones(vec3(0.56, 0.15, 0.15), vec3(0.98, 0.47, 0.19), vec3(1.0, 0.86, 0.52), k); }
    else { k = clamp(0.80 - 0.45 * h.g - 0.40 * dice.y + 0.45 * h.r, 0.0, 1.0); c = warm.rgb * tones(vec3(0.34, 0.20, 0.13), vec3(0.64, 0.42, 0.24), vec3(0.92, 0.72, 0.42), k); }
    c = c * (0.44 + 0.74 * h.r) + mix(light.rgb, warm.rgb, 0.6) * h.b * 0.30; c = mix(c, vec3(dot(c, vec3(0.3, 0.55, 0.15))) * 1.1, 0.22 * back); return vec4(c * (0.62 + 0.62 * lit), h.a);
}
// six arms with side arms, all alike; l how far it is to the nearest of them
vec4 crystal(vec2 p) {
    float px = length(fwidth(p)) * 0.7, r = length(p), f = abs(mod(atan(p.y, p.x), TAU / 6.0) - TAU / 12.0), e = max(0.042, 0.62 * px); vec2 q = r * vec2(cos(TAU / 12.0 - f), sin(TAU / 12.0 - f)); float l = length(vec2(max(q.x - 0.96, 0.0), q.y));
    for (int j = 0; j < 3; j++) { float g = float(j); vec2 d = q - vec2(0.30 + 0.21 * g + 0.08 * dice.x, 0.0), to = vec2(0.5, 0.8660254); l = min(l, length(d - to * clamp(dot(d, to), 0.0, (0.29 - 0.07 * g) * (0.70 + 0.6 * fract(dice.y * 3.7 + g * 0.618)))) + 0.2 * e); }
    l = min(l, abs(q.x - 0.17) + 0.3 * e); float k = exp(-l * l / (e * e)) * mix(1.0, 0.72, r), air = 0.17 * exp(-r * r * 2.6) * smoothstep(1.3, 0.8, r); return vec4(mix(mix(middle.rgb, light.rgb, 0.52), light.rgb, k * exp(-r * r * 2.0)), k + air * (1.0 - k));
}
void main() {
    float kind = floor(on_.w), al; bool leafy = kind > 1.5 && (kind < 3.5 || kind > 4.5); vec2 left; vec3 c, burnt = mix(leafy && own < 0.5 ? warm.rgb : light.rgb, vec3(1.0), leafy ? 0.35 : 0.6) * 1.15;
    if (n.w < 0.004 || kind > 0.5 && (leafy ? max(abs(on_.x), abs(on_.y)) > 0.97 : dot(on_.xy, on_.xy) > (kind < 1.5 ? 2.1 : 1.6))) { fragColor = vec4(0.0); return; }      // nothing at the very end of a sheet: there the mesh leads to the next one
    if (kind < 0.5) {
        float a = on_.x, b = on_.y / notch(a), d = wide(a, on_.y) - abs(a); al = clamp(d / max(fwidth(d), 0.001) + 0.5, 0.0, 1.0); if (al < 0.004) { fragColor = vec4(0.0); return; }
        vec3 N = normalize(n.xyz); float back = step(N.z, 0.0); N = mix(N, -N, back); c = cherry(a, b, d, N, normalize(vec3(-0.50, -0.62, 0.60)), vec3(0.0, 0.0, 1.0), back); left = crumbs(vec2(a * 2.6, b * 4.2), vec2(a * 6.0, b * 9.0), 0.0); al *= smoothstep(0.02, 0.22, abs(n.z));
    } else {
        vec4 o = leafy ? leaf(on_.xy, kind) : kind < 1.5 ? blossom(on_.xy) : crystal(on_.xy); al = o.a; if (al < 0.004) { fragColor = vec4(0.0); return; } c = o.rgb; left = crumbs(on_.xy * 3.4, on_.xy * 7.6, 0.45); al *= smoothstep(0.02, 0.22, abs(eye.z));
    }
    al *= left.x * n.w; c = mix(c, burnt, left.y * 0.8); fragColor = vec4(c * al, al) * qt_Opacity;
}
