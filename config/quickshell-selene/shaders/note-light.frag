#version 440
// note-light.frag - a small round light, gone before its edge
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o note-light.frag.qsb note-light.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec4 light; };
void main() { float r = length(qt_TexCoord0 * 2.0 - 1.0), a = pow(max(1.0 - r, 0.0), 2.0); fragColor = vec4(light.rgb * a, a * 0.6) * qt_Opacity; }
