#version 440
// engrave-tint.frag — maps an engraved TONE map (grey = tone, alpha = coverage) through the
// Theme gold ramp: shadow → body → highlight → pale crown (break points 0, .667, .843, 1).
// Applied as a layer.effect by EngravedTitle.qml, so the gold follows the accent colour live.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o engrave-tint.frag.qsb engrave-tint.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec4  deep;
    vec4  body;
    vec4  hi;
    vec4  pale;
};
void main() {
    vec4 t = texture(source, qt_TexCoord0);          // premultiplied (layer texture)
    float a = t.a;
    float tone = a > 0.0001 ? clamp(t.r / a, 0.0, 1.0) : 0.0;
    vec3 c;
    if (tone < 0.667)      c = mix(deep.rgb, body.rgb, tone / 0.667);
    else if (tone < 0.843) c = mix(body.rgb, hi.rgb, (tone - 0.667) / 0.176);
    else                   c = mix(hi.rgb, pale.rgb, (tone - 0.843) / 0.157);
    fragColor = vec4(c * a, a) * qt_Opacity;
}
