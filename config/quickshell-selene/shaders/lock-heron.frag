#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float flap; vec4 ink; };
float seg(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 q = p - a, e = b - a; float k = clamp(dot(q, e) / dot(e, e), 0.0, 1.0); return length(q - e * k) - mix(ra, rb, k); }
float wing(vec2 p, float f, float back) {      // from the shoulder up or down, bent at the wrist
    vec2 s0 = vec2(0.06 + back, -0.02), w0 = s0 + vec2(0.02, -0.26 * f), t0 = w0 + vec2(-0.24, -0.24 * f - 0.05 * (1.0 - abs(f)) * -sign(f)); float best = 9.0;
    for (int i = 0; i < 22; i++) { float k = float(i) / 21.0; vec2 a = k < 0.5 ? mix(s0, w0, k * 2.0) : mix(w0, t0, k * 2.0 - 1.0); best = min(best, seg(p, a, a + vec2(-0.21 * (1.0 - k * k * 0.72), 0.03 * f), 0.026, 0.012)); }
    return best; }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(1.6, 1.6); p.y += 0.03 * flap;
    float d = seg(p, vec2(0.16, 0.0), vec2(-0.16, 0.03), 0.050, 0.030);
    d = min(d, seg(p, vec2(0.16, 0.0), vec2(0.235, 0.045), 0.034, 0.020)); d = min(d, seg(p, vec2(0.235, 0.045), vec2(0.27, -0.03), 0.020, 0.018)); d = min(d, seg(p, vec2(0.27, -0.03), vec2(0.30, -0.035), 0.024, 0.018)); d = min(d, seg(p, vec2(0.30, -0.035), vec2(0.44, -0.015), 0.012, 0.002));
    d = min(d, seg(p, vec2(-0.14, 0.03), vec2(-0.52, 0.075), 0.009, 0.006)); float n = wing(p, flap, 0.0), fr = wing(p, flap * 0.86 + 0.1, 0.035);
    float px = fwidth(p.x) * 1.2, a = max(smoothstep(px, -px, min(d, n)), 0.72 * smoothstep(px, -px, fr)); fragColor = vec4(ink.rgb * a, a) * qt_Opacity;
}
