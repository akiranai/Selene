#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-veil.frag - one ray of the curtain: bright at the hem, green-blue below and violet above. See trail-veil.vert
layout(location = 0) in vec4 at_;
layout(location = 1) in vec3 more;
layout(location = 2) in vec3 hair;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float drift;       // the clock of what glimmers in it
    float count;       // points of the hem
    float cols;        // columns of the mesh
    float unit;        // its size
    float tall;        // how high it stands, 1 = as it was made
    float life;        // seconds until a piece of it has gone out
    float quick;       // how much faster than usual it grows
    float reach;       // how much higher than usual its lower colour reaches, part of the height
    mat4 p0; mat4 p1; mat4 p2; mat4 p3; mat4 p4; mat4 p5; mat4 p6; mat4 p7;
    mat4 p8; mat4 p9; mat4 p10; mat4 p11; mat4 p12; mat4 p13; mat4 p14; mat4 p15;
    mat4 p16; mat4 p17; mat4 p18; mat4 p19; mat4 p20; mat4 p21; mat4 p22; mat4 p23;
    mat4 p24; mat4 p25; mat4 p26; mat4 p27; mat4 p28; mat4 p29; mat4 p30; mat4 p31;
    mat4 q0; mat4 q1; mat4 q2; mat4 q3; mat4 q4; mat4 q5; mat4 q6; mat4 q7;
    mat4 q8; mat4 q9; mat4 q10; mat4 q11; mat4 q12; mat4 q13; mat4 q14; mat4 q15;
    mat4 q16; mat4 q17; mat4 q18; mat4 q19; mat4 q20; mat4 q21; mat4 q22; mat4 q23;
    mat4 q24; mat4 q25; mat4 q26; mat4 q27; mat4 q28; mat4 q29; mat4 q30; mat4 q31;
    vec4  low; vec4 high; vec4 fresh; vec4 rose; vec4 clear;
};
// every fine line glows up and down in its own time, -1 .. 1
float glow(float i) { float a = fract(i * 0.1031), t; a *= a + 33.33; a = fract(a * (a + a)); t = abs(2.0 * fract(a + drift * (0.08 + 0.15 * a)) - 1.0); return 2.0 * t * t * (3.0 - 2.0 * t) - 1.0; }
float lines(float s) { float i = floor(s), f = s - i; return mix(glow(i), glow(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void main() {
    if (at_.x * at_.w < 0.0003) { fragColor = vec4(0.0); return; }
    float v = at_.y, across = at_.x * at_.x * (3.0 - 2.0 * at_.x), fine = 0.0;
    if (hair.y > 0.01) fine = (hair.y * 0.28 * lines(hair.x / 7.0) + hair.z * 0.18 * lines(hair.x / 2.6)) * smoothstep(-0.08, 0.30, v);
    float w = v / (at_.z * (1.0 + 0.5 * fine)), w_ = max(w, 0.0), h = (v - 0.015) / more.y - 1.0;
    float body = smoothstep(-1.5 * more.y, 2.4 * more.y, v) * (0.62 * exp(-w_ * 2.6) + 0.30 * exp(-w_ * 1.1)) * (1.0 - smoothstep(0.55, 1.0, v)) * (1.0 - smoothstep(0.75, 1.35, w));
    float hem = exp(-h * h) * min(1.0, 0.035 / more.y) * (1.0 - smoothstep(0.6, 1.0, v)) * (0.4 + 0.6 * more.z), k = (body * 1.45 * (1.0 + 1.5 * fine) + hem * 0.62 * (1.0 + 0.6 * fine)) * at_.w * across;
    vec3 green = mix(low.rgb, fresh.rgb, 0.34), c = mix(green, high.rgb * 1.25, smoothstep(0.10 + reach, 0.62 + reach, w)); c = mix(c, rose.rgb, 0.34 * smoothstep(0.55, 1.1, w));
    c = mix(c, high.rgb, 0.30 * max(-more.x, 0.0));      // further away it is bluer
    c = mix(c, clear.rgb, min(hem * 0.5, 0.75));
    k = 1.0 - exp(-0.62 * k); fragColor = vec4(c * k / 0.62, k) * qt_Opacity;      // like mist: two halves are as much as a whole, so one does not see where the rays meet
}
