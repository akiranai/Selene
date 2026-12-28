#version 440
// lock-hollow.frag — the portrait lies deeper than the wreath: the soft shadow of the wood on its edge.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lock-hollow.frag.qsb lock-hollow.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float grown;
    vec4  bark;
};
void main() {
    float r = length(qt_TexCoord0 * 2.0 - 1.0) * 50.0;                 // pixels of the lock screen
    float a = 0.72 * smoothstep(30.0, 42.5, r) * (1.0 - smoothstep(43.5, 45.5, r)) * smoothstep(0.1, 0.7, grown);
    fragColor = vec4(bark.rgb * 0.4 * a, a) * qt_Opacity;
}
