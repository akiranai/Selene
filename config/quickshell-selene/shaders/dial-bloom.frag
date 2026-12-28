#version 440
// dial-bloom.frag - colours of the blossoms, petals and small lights of a control line. Bake: see dial-twig.vert
layout(location = 0) in vec2 q;
layout(location = 1) in vec4 what;
layout(location = 2) in vec4 tone;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D bloom;      // assets/painted/dial-blossom.png: r tone, g petal, b gold, a coverage
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float way; float from; float unit; float grown; float v; float lit; float warm; float time; float cols; float grip; float seat; float drift;
    vec2  mid;
    mat4  b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 e0; mat4 e1; mat4 e2;
    vec4  enamel; vec4 glass; vec4 haze; vec4 ink; vec4 tint; vec4 gold; vec4 light;
};
vec4 cell(float x, float row) { return texture(bloom, (vec2(x, row) + clamp(q * 0.5 + 0.5, 0.01, 0.99)) / vec2(8.0, 5.0), -0.4); }     // Qt has multiplied it by its coverage already
void main() {
    if (what.z < 0.004) { fragColor = vec4(0.0); return; }
    if (what.y < -0.5) {                                    // a small light
        float d = length(q), k = (exp(-d * d * 26.0) + exp(-d * 5.0) * 0.42) * smoothstep(1.0, 0.72, d) * what.z; fragColor = vec4(mix(tone.rgb, ink.rgb, exp(-d * d * 60.0) * mix(0.35, 0.6, step(0.16, tone.a)) * step(0.001, tone.a)) * k, k * tone.a) * qt_Opacity; return;
    }
    float s = clamp(what.x, 0.0, what.y > 3.5 ? 8.0 : 7.0), i = floor(s), f = s - i; float nx = what.y > 3.5 ? mod(i + 1.0, 8.0) : min(i + 1.0, 7.0); vec4 c = mix(cell(mod(i, 8.0), what.y), cell(nx, what.y), smoothstep(0.15, 0.85, f)); if (c.a < 0.003) { fragColor = vec4(0.0); return; } c.rgb /= c.a;
    vec3 deep = mix(tint.rgb, enamel.rgb, 0.40) * 0.80, mid_ = mix(deep, light.rgb, 0.74), pet = c.r < 0.58 ? mix(deep, mid_, smoothstep(0.16, 0.58, c.r)) : mix(mid_, ink.rgb, smoothstep(0.58, 0.98, c.r));
    pet = mix(pet * vec3(0.62, 0.66, 0.80), pet, 0.30 + 0.70 * lit); float d = length(q); pet += (tint.rgb * 0.30 + gold.rgb * 0.30) * what.w * exp(-d * d * 9.0);
    vec3 wood = mix(glass.rgb * 0.8, mix(mix(enamel.rgb, haze.rgb, 0.5), ink.rgb, 0.34), c.r * 1.3), col = mix(wood, pet, c.g); col = mix(col, gold.rgb * (0.70 + 0.55 * c.r), c.b);
    float a = c.a * what.z; fragColor = vec4(col * a, a) * qt_Opacity;
}
