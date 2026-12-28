#version 440
// moonrise.frag - the wallpaper change: the new picture rises as a small moon, then its disc opens
// over the whole screen. Outside the disc nothing is drawn (the old wallpaper stays visible) but the glow.
// Bake: see docs/MODULES/shaders.md
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float p;            // 0..1
    float aspect;       // width / height
    float px;           // one pixel, in heights
    vec4  glow;
};
float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
void main() {
    float rise = 1.0 - pow(1.0 - clamp(p / 0.52, 0.0, 1.0), 3.0);
    float open = pow(clamp((p - 0.42) / 0.58, 0.0, 1.0), 2.2);
    vec2 c = vec2(0.5 * aspect, mix(1.2, 0.44, rise));
    float full = length(vec2(0.5 * aspect, 0.58)) + 0.06;      // far corner
    float r = mix(0.115, full, open);
    vec2 d = vec2(qt_TexCoord0.x * aspect, qt_TexCoord0.y) - c;
    float l = length(d);
    float inside = 1.0 - smoothstep(r - 1.5 * px, r + 1.5 * px, l);
    float moon = 1.0 - ease(open * 6.0);                       // how much it still looks like a moon
    vec3 pic = texture(source, qt_TexCoord0).rgb;
    float limb = sqrt(max(0.0, 1.0 - min(1.0, (l * l) / (r * r))));
    vec3 pale = mix(vec3(0.80, 0.84, 0.95), glow.rgb, 0.18) * (0.55 + 0.45 * limb);
    pic = mix(pic, mix(pale, pic, 0.38), moon);
    float fade = 1.0 - ease((p - 0.82) / 0.18);
    float rim = exp(-abs(l - r) / (0.004 + 0.010 * open)) * fade;
    float halo = exp(-max(0.0, l - r) / mix(0.10, 0.05, open)) * 0.42 * fade * smoothstep(0.0, 0.15, p);
    vec3 light = mix(glow.rgb, vec3(1.0), 0.45);
    vec3 rgb = pic * inside + light * rim * 0.8 + glow.rgb * halo * (1.0 - inside);
    float a = clamp(inside + (rim * 0.8 + halo) * (1.0 - inside), 0.0, 1.0);
    fragColor = vec4(min(rgb, vec3(1.0)), a) * qt_Opacity;
}
