#version 300 es
// contrast.frag - a screen filter (ScreenFilter.qml): darker darks, lighter lights. Hyprland compiles it itself, nothing to bake.
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 p = texture(tex, v_texcoord);
    vec3 c = clamp(p.rgb, 0.0, 1.0);
    vec3 s = c * c * (3.0 - 2.0 * c);
    fragColor = vec4(mix(c, s, 0.75), p.a);
}
