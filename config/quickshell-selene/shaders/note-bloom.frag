#version 440
// note-bloom.frag - colours of the blossoms and small lights of the notification journal's branch.
// Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec2 q;
layout(location = 1) in vec4 what;
layout(location = 2) in float dim;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D bloom;      // assets/painted/dial-blossom.png: r tone, g petal, b gold, a coverage; 8 steps, 4 views and the petals
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;
    float kind; float count; float cols; float long_; float scroll; float more; float time; float clock; float grow; float path; float start; float open; float dust;
    mat4  b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11; mat4 b12; mat4 b13; mat4 b14; mat4 b15; mat4 b16;
    vec4  mid; vec4 light; vec4 glass; vec4 haze; vec4 gold; vec4 ink;
};
vec4 cell(float x, float row, vec2 p, float lod) { if (max(abs(p.x), abs(p.y)) > 0.985) return vec4(0.0); return texture(bloom, (vec2(x, row) + p * 0.5 + 0.5) / vec2(8.0, 5.0), lod); }      // Qt has multiplied it by its coverage already
void main() {
    if (what.z < 0.004) discard;
    if (what.y < -0.5) { float d = length(q), k = (exp(-d * d * 26.0) + exp(-d * 5.0) * 0.40) * smoothstep(1.0, 0.72, d) * what.z; fragColor = vec4(mix(gold.rgb, ink.rgb, 0.25 + 0.5 * exp(-d * d * 60.0)) * k, k * 0.3) * qt_Opacity; return; }
    float s = clamp(what.x, 0.0, 7.0), i = floor(s), f = smoothstep(0.15, 0.85, s - i), nx = min(i + 1.0, 7.0);
    vec4 c = mix(cell(i, what.y, q, -0.4), cell(nx, what.y, q, -0.4), f); float a = c.a * what.z; vec3 v = c.rgb / max(c.a, 0.004);
    float sh = mix(cell(i, what.y, q - vec2(0.05, 0.16), 2.2), cell(nx, what.y, q - vec2(0.05, 0.16), 2.2), f).a * 0.55 * what.z * (1.0 - a);          // its shadow on the wood
    vec3 deep = mix(mid.rgb, haze.rgb, 0.35), pet = mix(deep, mix(deep, light.rgb, 0.86), smoothstep(0.14, 0.56, v.r)); pet = mix(pet, mix(light.rgb, vec3(1.0), 0.75), smoothstep(0.54, 0.92, v.r)); pet = mix(pet, mix(deep, light.rgb, 0.30) * 0.86, 0.55 * dim);
    float d = length(q); pet += gold.rgb * 0.38 * what.w * (1.0 - 0.75 * dim) * exp(-d * d * 9.0);
    vec3 grey = mix(haze.rgb, ink.rgb, 0.45), o = mix(mix(glass.rgb, grey, v.r * 1.3), pet, v.g); o = mix(o, mix(gold.rgb, ink.rgb, 0.15) * (0.62 + 0.55 * v.r), v.b);
    fragColor = (vec4(o * a, a) + vec4(glass.rgb * 0.3 * sh, sh)) * qt_Opacity; if (fragColor.a < 0.003) discard;
}
