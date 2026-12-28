#version 440
// bar-silver.frag - a program's icon toned to the bar's own silver; pointed at (own 1) in its full colours. What is clearly red in a right corner stays red: a mark that something waits there.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o bar-silver.frag.qsb bar-silver.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float own; vec4 silver; };
void main() {
    vec4 s = texture(source, qt_TexCoord0); vec3 c = s.a > 0.004 ? s.rgb / s.a : vec3(0.0); float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b));
    float grey = dot(c, vec3(0.30, 0.52, 0.18)), red = smoothstep(0.45, 0.70, c.r - max(c.g, c.b)) * step(0.55, c.r) * smoothstep(0.27, 0.20, min(length(qt_TexCoord0 - vec2(0.82, 0.80)), length(qt_TexCoord0 - vec2(0.82, 0.20))));
    vec3 metal = silver.rgb * mix(0.36, 1.0, smoothstep(0.02, 0.92, mix(grey, hi, 0.45)));
    fragColor = vec4(mix(metal, c, max(mix(0.42, 1.0, own), red)) * s.a, s.a) * qt_Opacity;
}
