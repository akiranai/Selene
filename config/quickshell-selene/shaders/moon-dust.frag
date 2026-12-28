#version 440
// moon-dust.frag - one grain of silver dust: a bright point in a little light. Same uniforms as moon-dust.vert
layout(location = 0) in vec2 q;
layout(location = 1) in vec2 how;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float way; float there; float phase; float time; float cols; vec2 mid; vec4 ink; vec4 light; };
void main() {
    float d = length(q), k = (exp(-d * d * 26.0) + exp(-d * 5.0) * 0.42) * smoothstep(1.0, 0.72, d) * how.x;
    fragColor = vec4(mix(mix(ink.rgb, light.rgb, how.y), ink.rgb, exp(-d * d * 60.0) * 0.6) * k, k * 0.22) * qt_Opacity;
}
