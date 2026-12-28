#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// glow-tint.frag — gives a baked glow (only its alpha counts) the preset's fire colour.
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float gain; vec4 glow; vec4 hot; };
void main() { float a = texture(source, qt_TexCoord0).a; vec2 e = min(qt_TexCoord0, 1.0 - qt_TexCoord0); float g = clamp(max(a - 0.02, 0.0) * gain, 0.0, 1.0) * smoothstep(0.0, 0.16, e.x) * smoothstep(0.0, 0.10, e.y);
    fragColor = vec4(mix(glow.rgb, hot.rgb, pow(a, 3.0)) * g, g) * qt_Opacity; }
