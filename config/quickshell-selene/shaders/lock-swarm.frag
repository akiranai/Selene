#version 440
layout(location = 0) in vec2 at;
layout(location = 1) in vec2 who;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float time; float gather; float beat; vec2 size; vec2 tree; float k; vec4 warm; };
void main() {
    if (abs(who.x - floor(who.x + 0.5)) > 0.002) { fragColor = vec4(0.0); return; }      // the strip between two fireflies
    float d = length(at) * 46.0, v = who.y * (exp(-d * d / 9.0) * 1.5 + 0.55 * exp(-d / 13.0)) * smoothstep(1.0, 0.55, length(at));
    fragColor = vec4(mix(warm.rgb, vec3(1.0, 0.86, 0.45), 0.45) * v, 0.0) * qt_Opacity;
}
