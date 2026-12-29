#version 440
#extension GL_GOOGLE_include_directive : enable
// trail-dust.frag - one grain of star dust; a few are stars with four fine rays. See trail-dust.vert
layout(location = 0) in vec2 q;
layout(location = 1) in vec3 how;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float each;        // grains of one puff
    float life;        // seconds, the longest
    float fall;        // px a second, downwards
    float spread;      // px
    float size;
    float ground;      // how much of what lies behind it a grain covers. From 1 on its glow has the clear colour of the palette, and is seen on white too
    float down;
    mat4  a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11;      // 48 puffs: x, y, when, seed (below 0: it does not follow the one before)
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
void main() {
    float d = length(q); vec2 e = abs(q); if (how.x < 0.004 || d > 1.0) { fragColor = vec4(0.0); return; }
    float grain = exp(-d * d * 9.0) + 0.30 * exp(-d * 3.2), star = exp(-d * d * 60.0) * 1.2 + exp(-e.x * 26.0 - e.y * 3.6) + exp(-e.y * 26.0 - e.x * 3.6) + 0.16 * exp(-d * 4.0), k = mix(grain, star, how.z) * smoothstep(1.0, 0.65, d) * how.x;
    vec3 c = how.y < 0.46 ? mix(middle.rgb, light.rgb, 0.62) : how.y < 0.70 ? mix(low.rgb, light.rgb, 0.30) : how.y < 0.86 ? mix(high.rgb, light.rgb, 0.32) : warm.rgb * vec3(1.0, 0.84, 0.56); if (ground >= 1.0) { vec3 t = how.y < 0.46 ? middle.rgb : how.y < 0.70 ? low.rgb : how.y < 0.86 ? high.rgb : warm.rgb * vec3(1.0, 0.80, 0.46); c = t / max(max(t.r, t.g), max(t.b, 0.01)); }
    c = mix(c, vec3(1.0), clamp(1.25 * exp(-d * d * 16.0), 0.0, 1.0) * (ground < 1.0 ? 0.9 : mix(0.38, 0.9, how.z)));      // a white heart alone would be a hole on white
    fragColor = vec4(c * k, min(k * ground, 1.0)) * qt_Opacity;
}
