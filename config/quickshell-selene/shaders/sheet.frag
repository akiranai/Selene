#version 440
// sheet.frag - how a window of the shell opens and closes (overlays/Sheet.qml): the moon on its upper edge lights up, two lights run from it
// round the frame to the foot, behind them the night spreads from the moon with the words in it. The same backwards when it closes.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o sheet.frag.qsb sheet.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float p;          // 0 away .. 1 there
    float radius;
    float px;         // one screen pixel
    float marg;       // room outside the window
    float at;         // the moon, from the middle of the upper edge
    float bead;       // 1: there is a moon, 0: only a spark of light
    vec2  size;       // the item, room included
    vec4  ink;
    vec4  light;
    vec4  glass;
};
layout(binding = 1) uniform sampler2D source;
float ease(float a, float b, float x) { x = clamp((x - a) / (b - a), 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
void main() {
    vec2 q = qt_TexCoord0 * size, h = size * 0.5 - marg, c = q - size * 0.5, moon = vec2(at, -h.y + 3.0);
    // the night with the words, a wave that spreads from the moon
    float far = length(vec2(h.x + abs(at), 2.0 * h.y)), soft = clamp(far * 0.42, 60.0, 220.0);
    vec2 o = c - moon; float r = length(o), a = ease(0.0, soft, ease(0.12, 1.0, p) * (far + soft) - r);
    vec4 s = texture(source, qt_TexCoord0) * a;
    // the way along the frame, from the moon to the foot, 0..1 on each side
    float right = step(at, c.x), top = right > 0.5 ? h.x - at : h.x + at, x = right > 0.5 ? c.x - at : at - c.x, whole = top + 2.0 * h.y + h.x;
    float up = c.y + h.y, down = h.y - c.y, side = h.x - abs(c.x);
    float s0 = side < min(up, down) ? top + clamp(up, 0.0, 2.0 * h.y) : up < down ? clamp(x, 0.0, top) : top + 2.0 * h.y + clamp(h.x - abs(c.x), 0.0, h.x);
    float run = ease(0.02, 0.74, p) * (whole + 60.0), gap = run - s0;
    vec2 k = abs(c) - h + radius; float d = length(max(k, 0.0)) + min(max(k.x, k.y), 0.0) - radius;
    float drawn = smoothstep(0.0, 14.0, gap), head = exp(-max(gap, 0.0) / 46.0) * drawn, end = 1.0 - ease(0.70, 0.98, p);
    float line = clamp(0.5 + (0.65 - abs(d + 0.6)) / px, 0.0, 1.0) * (0.42 + 0.58 * head), halo = exp(-abs(d + 0.6) / 5.0) * head * 0.55;
    // its own band covers the line of light as the night reaches it
    float l = drawn * (line * (1.0 - a) + halo * end);
    vec4 res = s; res += vec4(ink.rgb, 1.0) * l * (1.0 - res.a * 0.35);
    // a breath of light at the edge of the night, only inside
    float rim = a * (1.0 - a) * 4.0 * step(d, 0.0) * end; res.rgb += light.rgb * rim * 0.10 * res.a;
    // the moon is there first
    float on = ease(0.0, 0.10, p) * (1.0 - ease(0.35, 0.60, a)), m = r - (bead > 0.5 ? 5.2 : 2.0);
    float glow = exp(-max(m, 0.0) / 7.0) * 0.5 * ease(0.0, 0.10, p) * end;
    res += vec4(ink.rgb, 1.0) * glow * (1.0 - res.a * 0.5); res = mix(res, vec4(ink.rgb, 1.0), clamp(0.5 - m / px, 0.0, 1.0) * on);
    fragColor = res * qt_Opacity;
}
