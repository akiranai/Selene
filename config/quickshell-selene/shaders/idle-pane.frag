#version 440
// idle-pane.frag - the picture of a window behind the glass of its card, where Super+Tab shows it: as wide as the art, its middle at 44 % of the height.
// Its upper and lower edge melt into the painted water. Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o idle-pane.frag.qsb idle-pane.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D win;
layout(binding = 2) uniform sampler2D maskTex;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float half_; vec4 glass; vec4 foot; };      // half_: half the picture's height on the art
void main() {
    vec2 u = qt_TexCoord0; float m = texture(maskTex, u).a, y = (u.y - 0.44) / (2.0 * half_) + 0.5, e = smoothstep(0.0, 0.10, y) * smoothstep(1.0, 0.90, y);
    vec4 c = texture(win, vec2(u.x, clamp(y, 0.0, 1.0))); c = vec4(c.rgb + (1.0 - c.a) * glass.rgb, 1.0) * e * 0.94;
    float f = smoothstep(0.62, 1.0, u.y) * 0.80; c = c * (1.0 - f) + vec4(foot.rgb, 1.0) * f; fragColor = c * m * qt_Opacity;
}
