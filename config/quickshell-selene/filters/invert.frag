#version 300 es
// invert.frag - a screen filter (ScreenFilter.qml): light becomes dark, colours keep their hue. Hyprland compiles it itself, nothing to bake.
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 p = texture(tex, v_texcoord);
    float hi = max(p.r, max(p.g, p.b)), lo = min(p.r, min(p.g, p.b));
    fragColor = vec4(p.rgb + 1.0 - hi - lo, p.a);        // lightness turned over, hue and strength kept
}
