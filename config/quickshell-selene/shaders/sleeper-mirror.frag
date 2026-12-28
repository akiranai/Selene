#version 440
// sleeper-mirror.frag — the lock screen's sleeper mirrored in the water: upside down, rippled, fading with depth.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o sleeper-mirror.frag.qsb sleeper-mirror.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; float strength; vec4 water; };
void main() {
    vec2 uv = qt_TexCoord0; float d = uv.y;
    float w = sin(uv.y * 38.0 - time * 1.5 + sin(uv.x * 5.0 + time * 0.4) * 1.6) * 0.0075 * (0.3 + 2.0 * d) + sin(uv.y * 91.0 - time * 2.3) * 0.0028;
    vec4 t = texture(source, clamp(vec2(uv.x + w, 1.0 - uv.y), 0.0, 1.0));
    float a = strength * smoothstep(0.75, 0.0, d);
    vec3 c = mix(t.rgb, water.rgb * t.a, 0.45 + 0.3 * d);
    fragColor = vec4(c, t.a) * a * qt_Opacity;
}
