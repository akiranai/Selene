#version 300 es
// protan.frag - a screen filter (ScreenFilter.qml): for eyes that do not see red. Hyprland compiles it itself, nothing to bake.
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
// The part of the picture this eye loses (seen minus simulated) is moved to colours it does see.
vec3 seen(vec3 c) { return clamp(mat3(0.152286, 0.114503, -0.003882, 1.052583, 0.786281, -0.048116, -0.204868, 0.099216, 1.051998) * c, 0.0, 1.0); }
void main() {
    vec4 p = texture(tex, v_texcoord);
    vec3 lost = p.rgb - seen(p.rgb);
    vec3 moved = vec3(0.0, lost.r * 0.7 + lost.g, lost.r * 0.7 + lost.b);
    fragColor = vec4(clamp(p.rgb + moved, 0.0, 1.0), p.a);
}
