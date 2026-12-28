#version 440
// moon-wings.frag - the colours of a butterfly of light: see moon-wings.vert.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o moon-wings.frag.qsb moon-wings.frag
layout(location = 0) in vec2 uv;
layout(location = 1) in vec4 a;
layout(location = 2) in vec4 b;
layout(location = 3) in vec2 scr;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D wingTex;    // the right half of the painting: r tone, g colour (low .. high), b fine lines, a alpha
layout(binding = 2) uniform sampler2D greys;
layout(binding = 3) uniform sampler2D branchA;
layout(binding = 4) uniform sampler2D branchB;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float part;
    float who;
    vec2  res;
    float span;
    float tall;
    float root;
    float grains;
    float show;
    float turn;
    float wave;
    vec2  lean;
    vec4  light;
    vec4  warm;
    vec4  low;
    vec4  high;
    vec4  shade;
};
const float LIFE = 30.0;      // as in moon-wings.vert
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return textureLod(greys, (mod(i, 256.0) + f + 0.5) / 257.0, 0.0).r; }
float fbm(vec2 p) { float v = 0.0, k = 0.5; for (int i = 0; i < 4; i++) { v += k * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; k *= 0.5; } return v / 0.94; }
float glint(vec2 p, float t) { vec2 q = p + (vec2(fbm(p * 3.0 + t * 0.10), fbm(p * 3.0 + 9.0 - t * 0.08)) - 0.5) * vec2(0.10, 0.035); float w = sin(q.y * 210.0 + 5.0 * vn(q * vec2(7.0, 11.0) + t * 0.3)) * 0.5 + 0.5, m = fbm(q * vec2(5.0, 24.0) + vec2(t * 0.05, -t * 0.16)); return pow(w, 3.0) * smoothstep(0.36, 0.70, m); }
// the branches of menu-lake.frag hang nearer to us than whoever flies: the same places, the same sway
vec4 branch(sampler2D t, vec2 u) { if (any(lessThan(u, vec2(0.0))) || any(greaterThan(u, vec2(1.0)))) return vec4(0.0); return textureLod(t, u, 0.6); }
vec2 swayed(vec2 u, vec2 stem, float sp) { float far = clamp(length(u - stem) - 0.10, 0.0, 1.0);
    return u + vec2(sin(wave * 0.42 * sp + u.y * 4.0), 0.7 * sin(wave * 0.33 * sp + u.x * 5.0 + 1.0)) * far * far * 0.011 + (vec2(vn(u * 30.0 + wave * 0.4), vn(u * 30.0 + 30.0 - wave * 0.35)) - 0.5) * far * 0.0025; }
vec4 boughs(vec2 p) { float asp = res.x / res.y, hh = 0.70, ww = hh * 1.3333; vec4 A = branch(branchA, swayed((p - vec2(asp - ww * 0.80, -hh * 0.17) - lean * 0.010) / vec2(ww, hh), vec2(1.0, 0.1), 1.0)), B = branch(branchB, swayed((p - vec2(-ww * 0.30, 0.635) + lean * -0.014) / vec2(ww, hh), vec2(0.0, 0.6), 0.85)); return A.a > B.a ? A : B; }
float petal(vec2 d, float sz) { float yy = abs(d.y) / (sz * 0.55), xx = d.x / sz, sh = 1.0 - xx * xx - yy * yy * (1.35 - 0.6 * clamp(xx, -1.0, 1.0)) - 0.55 * smoothstep(0.25, 0.0, yy) * smoothstep(0.62, 1.0, xx); return smoothstep(-0.02, 0.30, sh); }
void main() {
    vec4 bough = boughs(scr), o = vec4(0.0); float open_ = 1.0 - 0.96 * bough.a, age = fract(time / LIFE + who * 0.27 + 0.13) * LIFE;
    vec3 own = mix(low.rgb, high.rgb, 0.35 + 0.30 * sin(who * 2.1)), pearl = mix(light.rgb, vec3(1.0), 0.55);
    if (part < 0.5) {                                                                // its light on the water, broken by the ripple
        vec2 e = a.xy, h = (scr - b.zw) / span + vec2(0.0, a.z * 0.5); float near = 1.0 / (1.0 + a.z * 0.45), d2 = dot(e * vec2(0.55, 0.95), e * vec2(0.55, 0.95)), end = smoothstep(1.0, 0.75, max(abs(uv.x * 2.0 - 1.0), abs(uv.y * 2.0 - 1.0)));
        vec3 c = mix(own, light.rgb, 0.35) * (exp(-d2 * 0.8) * 0.10 + glint(scr, time) * exp(-d2 * 0.42) * 0.46) * near * a.w * open_;
        c += mix(mix(low.rgb, high.rgb, 0.45), light.rgb, 0.22) * bough.r * mix(0.30, 1.0, bough.g) * exp(-dot(h, h) * 0.42) * 0.62 * a.w;       // the blossom lights up as it passes
        float k = b.x - 1.0, big = 4.4 * (1.0 - exp(-max(k, 0.0) * 0.50)), rr = length(e * vec2(1.0, 1.22)), broken = 0.12 + 0.88 * smoothstep(0.34, 0.72, vn(vec2(scr.x * 11.0, scr.y * 74.0) + vec2(time * 0.15, -time * 0.6))), q = 0.0;      // rings where it left the water
        for (int n = 0; n < 3; n++) { float f = float(n), d = (rr - big * (1.0 - 0.27 * f)) / (0.050 + 0.020 * f); q += exp(-d * d) * (1.0 - 0.32 * f) * smoothstep(0.35 * f, 0.35 * f + 0.4, k); }
        c += mix(own, light.rgb, 0.65) * q * broken * exp(-max(k, 0.0) * 0.72) * 0.85 * open_; o = vec4(c * end, 0.0);
    } else if (part < 2.5) {
        vec2 w = b.xy; float r = a.w, grain = vn(w * vec2(38.0, 72.0) + vec2(who * 9.0, time * 0.35)), gone = smoothstep(LIFE - 5.0, LIFE - 0.6, age);
        if (part < 1.5) { float cy = (root - w.y) * tall, m = exp(-pow((w.x - 0.46) / 0.27, 2.0) - pow((cy - 0.24 * w.x - 0.10) / 0.27, 2.0)) + 0.8 * exp(-pow((w.x - 0.26) / 0.19, 2.0) - pow((cy + 0.38) / 0.24, 2.0)) + 0.7 * exp(-r * r * 14.0);      // in the water only a glow of its shape, cut into stripes by the ripple
            o = vec4(mix(own, light.rgb, 0.50) * m * (0.05 + 0.60 * smoothstep(0.40, 0.72, vn(vec2(scr.x * 8.0, scr.y * 105.0) + vec2(time * 0.10, -time * 0.5)))) * 0.42 * (1.0 - gone), 0.0) * open_; }
        else {
            vec4 h = texture(wingTex, w, 0.4); float al = max(h.a, 0.02), tone = clamp(h.r / al, 0.0, 1.0), face = a.x, back = 0.5 + 0.5 * a.y;
            vec3 tint = mix(low.rgb * 1.15, mix(high.rgb, vec3(1.0, 0.72, 0.95), 0.22), clamp(h.g * 1.1 - 0.05 + 0.55 * (face - 0.6), 0.0, 1.0));      // the colour turns with the wing
            float run = exp(-pow((r - fract(time / 3.75 + who * 0.21) * 3.4 + 0.3) / 0.22, 2.0));      // a wave of light runs out through the veins
            float in_ = smoothstep(0.40, 0.92, textureLod(wingTex, w, 3.4).a), broad = vn(w * vec2(13.0, 25.0) + vec2(who * 9.0, time * 0.30)), crumb = mix(mix(0.40, 1.0, smoothstep(0.26, 0.86, broad + in_ * 0.55)), 1.0, in_);      // the edge fades into light here and there: crumbs of one or two pixels looked like stairs
            float hold = 0.55 * vn(w * vec2(26.0, 48.0) + who) + 0.45 * grain - 0.28 * (r - 0.6); crumb *= smoothstep(gone * 1.5 - 0.30, gone * 1.5 - 0.12, hold); in_ = min(in_, 1.0 - smoothstep(0.02, 0.0, abs(hold - gone * 1.5 + 0.16) - 0.05) * step(0.02, gone));      // and at the end the whole wing
            vec3 glass = mix(tint, light.rgb, 0.12 + 0.62 * smoothstep(0.55, 1.0, tone)); float body = pow(tone, 1.55);
            vec3 c = glass * (0.10 + body) * (0.48 + 0.46 * back) * (1.0 - 0.34 * exp(-r * 2.6)) + mix(tint, pearl, 0.60) * h.b * (0.13 + 0.10 * in_ + 0.85 * run) + mix(pearl, warm.rgb, 0.25) * exp(-r * 5.6) * 0.30 + tint * run * body * 0.38 + pearl * (1.0 - in_) * smoothstep(0.52, 0.95, broad) * 0.30;
            float dim = 0.55 + 0.45 * smoothstep(0.05, 0.55, face); o = vec4(c, 0.34 + 0.40 * body) * h.a * crumb * dim * open_; }
    } else if (part < 3.5) {
        if (abs(fract(a.w + 0.5) - 0.5) > 0.001) discard; float r = length(a.xy) * 4.0; vec3 c = mix(mix(own, light.rgb, 0.55), warm.rgb, step(0.80, b.y) * 0.75); float star = b.x > 0.82 && b.x <= 0.94 ? exp(-abs(a.x) * 26.0) * exp(-abs(a.y) * 3.2) + exp(-abs(a.y) * 26.0) * exp(-abs(a.x) * 3.2) : 0.0;
        float core = b.x > 0.94 ? smoothstep(1.05, 0.55, r / 2.6) * 0.10 : smoothstep(1.15, 0.55, r) * 0.95 + 0.30 * exp(-r * 1.1); o = vec4(mix(c, vec3(1.0), 0.35) * (core + star * 0.55) * a.z * b.z * smoothstep(1.0, 0.7, length(a.xy)) * open_, 0.0);
    } else {                                                                         // the heart: a small star, and before it the petal
        float r = length(a.xy); vec2 e = abs(a.xy); float rays = exp(-e.x * 60.0) * exp(-e.y * 6.5) + exp(-e.y * 60.0) * exp(-e.x * 6.5); vec3 c = mix(warm.rgb, vec3(1.0), 0.55) * (exp(-r * r * 900.0) * 1.1 + rays * 0.40) + mix(warm.rgb, light.rgb, 0.45) * exp(-r * 13.0) * 0.36 + own * exp(-r * 4.2) * 0.15;
        o = vec4(c * (0.85 + 0.15 * sin(time * 1.7 + who * 2.0)) * a.w * (1.0 - smoothstep(LIFE - 1.6, LIFE - 0.2, age)) * smoothstep(1.0, 0.6, r), 0.0) * open_;
        float an = 0.6 + who + 0.5 * age; vec2 d = mat2(cos(an), sin(an), -sin(an), cos(an)) * a.xy; float wake = smoothstep(0.5, 2.2, age), al = petal(d, 0.115 * (1.0 + 0.35 * wake)) * smoothstep(0.0, 0.6, age) * (1.0 - smoothstep(1.9, 2.9, age)) * open_;
        vec3 pc = mix(mix(shade.rgb, light.rgb, 0.72), mix(light.rgb, vec3(1.0), 0.7) * 1.15, wake) * (0.80 + 0.20 * d.x / 0.115); o = vec4(mix(o.rgb, pc, al), al); o.rgb += mix(own, light.rgb, 0.5) * exp(-r * 5.0) * wake * 0.7 * (1.0 - smoothstep(2.2, 3.6, age)) * open_;
    }
    fragColor = o * qt_Opacity * show;
}
