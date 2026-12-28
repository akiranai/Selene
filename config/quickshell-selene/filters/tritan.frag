#version 300 es
// tritan.frag - a screen filter (ScreenFilter.qml): for eyes that do not see blue. Hyprland compiles it itself, nothing to bake.
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
// The part of the picture this eye loses (seen minus simulated) is moved to colours it does see.
vec3 seen(vec3 c) { return clamp(mat3(1.255528, -0.078411, 0.004733, -0.076749, 0.930809, 0.691367, -0.178779, 0.147602, 0.303900) * c, 0.0, 1.0); }
void main() {
    vec4 p = texture(tex, v_texcoord);
    vec3 lost = p.rgb - seen(p.rgb);
    vec3 moved = vec3(lost.r + lost.b * 0.7, lost.g + lost.b * 0.7, 0.0);
    fragColor = vec4(clamp(p.rgb + moved, 0.0, 1.0), p.a);
}
