#version 440
// trail-mist.frag - how the mist looks: folds like silk in the moonlight. See trail-smoke.frag
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D smoke;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  size;        // cells
    float grain;       // how large a cell is: 1 = 3 px
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm;
};
// a picture between its dots, sharp: Catmull-Rom with five looks
vec4 sharp(sampler2D t, vec2 at, vec2 size) {
    vec2 p = at * size - 0.5, f = fract(p), i = floor(p) + 0.5, w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f), w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f), m = w1 + w2;
    vec2 a = (i - 1.0) / size, b = (i + w2 / m) / size, c = (i + 2.0) / size; float s = m.x * w0.y + w0.x * m.y + m.x * m.y + w3.x * m.y + m.x * w3.y;
    return (texture(t, vec2(b.x, a.y)) * m.x * w0.y + texture(t, vec2(a.x, b.y)) * w0.x * m.y + texture(t, b) * m.x * m.y + texture(t, vec2(c.x, b.y)) * w3.x * m.y + texture(t, vec2(b.x, c.y)) * m.x * w3.y) / s;
}
void main() {
    vec2 uv = qt_TexCoord0, e = 1.2 / size; vec4 c = max(sharp(smoke, uv, size), 0.0); if (c.x < 0.002) { fragColor = vec4(0.0); return; }
    float l = texture(smoke, uv - vec2(e.x, 0.0)).x, r = texture(smoke, uv + vec2(e.x, 0.0)).x, b = texture(smoke, uv - vec2(0.0, e.y)).x, t = texture(smoke, uv + vec2(0.0, e.y)).x;
    float d = 1.0 - exp(-c.x * 1.45), hue = clamp(c.y / max(c.x, 0.002), 0.0, 1.0), fresh = clamp(c.z, 0.0, 1.0); vec3 n = normalize(vec3((l - r) * 2.1 / grain, (b - t) * 2.1 / grain, 1.0)), moon = normalize(vec3(-0.50, -0.66, 0.56)); float lit = dot(n, moon);
    vec3 thin = mix(mix(middle.rgb, high.rgb, 0.55), low.rgb, hue * 0.75), full = mix(thin, light.rgb, 0.62), body = mix(thin, full, smoothstep(0.10, 0.80, d)) * (0.62 + 0.62 * clamp(lit, 0.0, 1.0));
    vec3 col = body + light.rgb * (pow(clamp(lit, 0.0, 1.0), 9.0) * 0.34 * d + fresh * 0.30 * d); float a = d * (0.44 + 0.30 * d); fragColor = vec4(min(col, 1.35) * a, a) * qt_Opacity;
}
