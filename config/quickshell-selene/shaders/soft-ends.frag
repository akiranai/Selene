#version 440
// soft-ends.frag - a list whose rows go out of sight softly at its ends, over any ground (they lose their coverage, nothing is painted over them)
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o soft-ends.frag.qsb soft-ends.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float tall;        // of the list
    float soft;        // how far from its end a row begins to fade
    float above;       // 0..1: there is more above
    float below;       // 0..1: there is more below
};
void main() { float y = qt_TexCoord0.y * tall; fragColor = texture(source, qt_TexCoord0) * mix(1.0, smoothstep(0.0, soft, y), above) * mix(1.0, smoothstep(0.0, soft, tall - y), below) * qt_Opacity; }
