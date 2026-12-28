#version 440
// dial-twig.frag - the wood of a control line: painted, coloured by the palette. In the moonlight as far as the level goes, in the dark beyond it.
// Bake: see dial-twig.vert
layout(location = 0) in vec2 uv;
layout(location = 1) in vec3 at_;
layout(location = 2) in vec2 along;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D wood;       // r tone, g when it grows, b how far from the middle of its limb, a coverage
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float way; float from; float unit; float row; float grown; float v; float lit; float rim; float curl;
    vec2  mid;
    vec4  enamel; vec4 glass; vec4 haze; vec4 ink; vec4 tint;
};
vec4 pic(float lod, vec2 at) { vec4 w = lod < 0.0 ? texture(wood, at, lod) : textureLod(wood, at, lod); return vec4(w.rgb / max(w.a, 0.004), w.a); }      // Qt multiplies a picture by its coverage: undone
float there(vec4 w) { float k = clamp((grown * 1.12 - w.g) / 0.12, 0.0, 1.0); return w.a * smoothstep(w.b - 0.35, w.b + 0.01, k * 1.02) * smoothstep(0.0, 0.02, k); }      // thin at first, then thicker
void main() {
    float d = rim > 0.0 ? rim - length(at_.yz) : rim < 0.0 ? at_.y - rim : 100.0, in_ = smoothstep(-0.5, 0.5, d); if (in_ < 0.004) { fragColor = vec4(0.0); return; }      // out from behind the rim
    vec4 w = pic(-0.4, uv); float a = there(w), on = lit * smoothstep(v + 0.02, v - 0.06, at_.x), t = w.r * mix(0.45, 1.0, smoothstep(0.0, 20.0 * unit, d));      // the rim throws its shadow on it
    vec3 body = mix(mix(enamel.rgb, haze.rgb, 0.30) * 0.56, mix(tint.rgb * 0.56, enamel.rgb * 0.80, 0.30), on), high = mix(mix(haze.rgb, ink.rgb, 0.40) * 0.70, mix(ink.rgb, tint.rgb, 0.18), on);
    vec3 c = mix(mix(glass.rgb * 0.60, body, smoothstep(0.10, 0.52, t)), high, smoothstep(0.44, 0.92, t));
    // its shadow on the plate, and a little light round it
    vec2 px = vec2(1.0 / 432.0, 1.0 / 180.0) / unit, out_ = vec2(along.y, -along.x), fall = vec2(dot(vec2(1.0, 1.8), along), -dot(vec2(1.0, 1.8), out_));
    float sh = there(pic(2.4, uv - fall * px)) * 0.60, g = there(pic(4.6, uv)) * on * 0.36;
    vec4 o = vec4(glass.rgb * 0.22 * sh, sh); o = vec4(o.rgb + tint.rgb * g * (1.0 - 0.5 * o.a), max(o.a, g * 0.35)); o = vec4(mix(o.rgb, c, a), o.a + (1.0 - o.a) * a);
    fragColor = o * in_ * qt_Opacity;
}
