#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float intensity;
};
void main() {
    vec2 uv = qt_TexCoord0 - 0.5;
    float r = length(uv);
    if (intensity < 0.01 || r > 0.4) { fragColor = vec4(0.0); return; }
    vec3 gold = vec3(0.886, 0.725, 0.416);
    vec3 starlight = vec3(0.961, 0.929, 0.894);
    vec3 color = mix(gold, starlight, intensity * 0.5);
    float core = exp(-r * 30.0);
    float halo = exp(-r * 10.0) * 0.5;
    float field = (core + halo) * intensity;
    fragColor = vec4(color * field, field) * qt_Opacity;
}
