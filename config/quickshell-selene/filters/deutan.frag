#version 300 es
// deutan.frag - a screen filter (ScreenFilter.qml): for eyes that do not see green. Hyprland compiles it itself, nothing to bake.
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
// The part of the picture this eye loses (seen minus simulated) is moved to colours it does see.
vec3 seen(vec3 c) { return clamp(mat3(0.367322, 0.280085, -0.011820, 0.860646, 0.672501, 0.042940, -0.227968, 0.047413, 0.968881) * c, 0.0, 1.0); }
void main() {
    vec4 p = texture(tex, v_texcoord);
    vec3 lost = p.rgb - seen(p.rgb);
    vec3 moved = vec3(0.0, lost.r * 0.7 + lost.g, lost.r * 0.7 + lost.b);
    fragColor = vec4(clamp(p.rgb + moved, 0.0, 1.0), p.a);
}
