#version 440
// lock-blossom.frag — the painted blossoms of the login corner, coloured by the palette.
// The pictures are grey: light and shadow only. Dark bark takes the night, lit edges take the warm light.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lock-blossom.frag.qsb lock-blossom.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec4  bark;
    vec4  mid;
    vec4  light;
};
void main() {
    vec4 s = texture(source, qt_TexCoord0);
    float v = s.a > 0.004 ? s.r / s.a : 0.0;                       // the picture arrives premultiplied
    vec3 c = mix(bark.rgb, mid.rgb, smoothstep(0.08, 0.48, v));
    c = mix(c, light.rgb, smoothstep(0.42, 0.90, v));
    float a = s.a;
    fragColor = vec4(c * a, a) * qt_Opacity;
}
