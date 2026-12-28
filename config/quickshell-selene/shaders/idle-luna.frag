#version 440
// idle-luna.frag - the painted moon of the lake scenes, free in the sky, with tonight's phase and its light in the air. Straight from moon-gate.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D moonTex;     // assets/painted/lake-moon.png
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float phase; float side; float time; vec4 mid; vec4 light; vec4 haze; };
const float TAU = 6.28318530718;
void main() {
    vec2 q = (qt_TexCoord0 - 0.5) * 2.0 * side; float r = length(q), px = max(length(vec2(dFdx(q.x), dFdy(q.x))), 0.002), pow1 = 0.35 + 0.65 * sin(3.14159265 * clamp(phase, 0.0, 1.0));
    float z = sqrt(max(1.0 - r * r, 0.0)), an = phase * TAU, cs = cos(0.34), sn = sin(0.34); vec2 k = vec2(q.x * cs - q.y * sn, q.x * sn + q.y * cs);
    float sun = k.x * sin(an) - z * cos(an), lit = smoothstep(-0.05, 0.30, sun), t = texture(moonTex, 0.5 + q * 0.4925).r, e = smoothstep(1.0 + px, 1.0 - px, r), o = max(r - 1.0, 0.0);
    vec3 mc = mix(mix(light.rgb * 0.70, vec3(0.70, 0.69, 0.70), 0.45), mix(light.rgb, vec3(1.0, 0.985, 0.95), 0.60), smoothstep(0.25, 0.97, t)) * (0.80 + 0.20 * z);
    vec3 air = (light.rgb * 0.26 * exp(-o * 3.4) + mix(haze.rgb, light.rgb, 0.35) * 0.20 * exp(-o * 1.2)) * pow1 * smoothstep(side, side * 0.45, r) * (0.93 + 0.07 * sin(time * 0.5));
    vec3 dark = haze.rgb * 0.05 + mid.rgb * (0.10 + 0.14 * t) * (0.6 + 0.4 * z);
    fragColor = vec4(mix(air, mix(dark, mc, lit), e), mix(0.0, 1.0, e)) * qt_Opacity;
}
