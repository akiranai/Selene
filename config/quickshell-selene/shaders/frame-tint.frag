#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
// frame-tint.frag — the enamel of the card's frame follows the preset, its gold stays gold.
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec4 shade; vec4 mid; };
void main() { vec4 t = texture(source, qt_TexCoord0); vec3 c = t.rgb / max(t.a, 1e-4);
    float gold = smoothstep(-0.02, 0.16, c.r - c.b);
    float l = dot(c, vec3(0.3, 0.45, 0.25));
    vec3 e = mix(shade.rgb * 0.9, mid.rgb * 0.80, clamp((l - 0.07) * 4.2, 0.0, 1.0));
    fragColor = vec4(mix(e, c, gold) * t.a, t.a) * qt_Opacity; }
