#version 440
// lock-wood.frag — the painted twigs of the login corner, coloured by the palette.
// The pictures are grey: light and shadow only. Dark bark takes the night, lit edges take the warm light.
// shade > 0 draws the shadow the twig throws on the wood below it.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lock-wood.frag.qsb lock-wood.frag   (lock-grow.vert the same)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 1) in float moon;              // how much moonlight reaches this place
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float grown;
    float sway;
    float shade;
    vec2  middle;
    vec4  weave;
    vec4  bark;
    vec4  mid;
    vec4  light;
};
void main() {
    vec4 s = texture(source, qt_TexCoord0);
    float v = s.a > 0.004 ? min(1.0, s.r / s.a * moon) : 0.0;                       // the picture arrives premultiplied
    vec3 c = mix(bark.rgb, mid.rgb, smoothstep(0.08, 0.48, v));
    c = mix(c, light.rgb, smoothstep(0.42, 0.90, v));
    float a = s.a * smoothstep(0.0, 0.06, grown) * (1.0 - 0.45 * shade);
    fragColor = vec4(mix(c, vec3(0.0), shade) * a, a) * qt_Opacity;
}
