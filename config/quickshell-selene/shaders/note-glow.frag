#version 440
// note-glow.frag - the chosen notification: moonlight that falls on it from where it hangs, without an edge
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o note-glow.frag.qsb note-glow.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 res; float at; vec4 light; };
void main() { vec2 q = qt_TexCoord0 * res; float v = abs(qt_TexCoord0.y * 2.0 - 1.0), a = (1.0 - smoothstep(0.52, 1.0, v)) * smoothstep(0.0, at + 14.0, q.x) * (1.0 - smoothstep(at, res.x, q.x)); a = a * 0.20 + 0.16 * exp(-pow(length((q - vec2(at, 30.0)) / vec2(46.0, 34.0)), 2.0)); fragColor = vec4(light.rgb * a, a * 0.75) * qt_Opacity; }
