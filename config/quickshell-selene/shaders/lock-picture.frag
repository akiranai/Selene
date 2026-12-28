#version 440
// lock-picture.frag: the user's own picture behind the lock screen. Fills the screen, is a little darker where
// the clock and the login stand, and parts like the painted night when the lock opens.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o lock-picture.frag.qsb lock-picture.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float dawn;
    float open;
    float gain;
    vec2  res;
    vec2  moonAt;       // where the parting begins
    vec2  crop;         // share of the picture that is shown
    vec4  shade;
    vec4  mid;
    vec4  light;
};
float h1(vec2 p) { p = mod(p, 1021.0); p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
void main() {
    float asp = res.x / res.y; vec2 p = vec2(qt_TexCoord0.x * asp, qt_TexCoord0.y);
    vec3 c = texture(source, 0.5 + (qt_TexCoord0 - 0.5) * crop).rgb;
    float low = smoothstep(0.50, 1.0, p.y), side = abs(qt_TexCoord0.x - 0.5) * 2.0;
    c = mix(c, shade.rgb * 0.6, low * (0.42 + 0.26 * side)); c *= gain * (1.0 + 0.30 * dawn);
    float al = 1.0;
    if (open > 0.0) {
        vec2 dm = p - vec2(moonAt.x * asp, moonAt.y); float far = length(dm * vec2(0.85, 1.15)) / (asp * 0.95);
        float e = far + (fbm(p * 3.2 + vec2(time * 0.05, 0.0)) - 0.5) * 0.50, edge = open * 1.75 - 0.32;
        float soft = smoothstep(0.0, 0.10, open);      // the edge grows from nothing: half there at the first step it jumped
        al *= mix(1.0, smoothstep(edge - 0.06, edge + 0.24, e), soft);
        float rim = soft * smoothstep(edge + 0.46, edge + 0.08, e) * (0.45 + 0.75 * fbm(p * 5.0 + 9.0));
        c = mix(c, mix(mid.rgb, light.rgb, 0.35), rim * 0.62); c *= 1.0 - 0.30 * open;
    }
    fragColor = vec4(c * al, al) * qt_Opacity;
}
