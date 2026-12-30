#version 440
// bar-pane.frag - one of the bar's three panes: dark water held together like glass, its rim lit by the moon in the middle of the bar, more light below
// where it gathers. The pane in the middle flows round the moon that lies in it. Tonight's northern light shines through softly.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o bar-pane.frag.qsb bar-pane.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;         // of the item, a little larger than the pane
    vec4  box;         // the pane in it: left, top, right, bottom
    vec4  moon;        // the moon in it: middle, radius (0: none), how far the water climbs to it
    float from;        // where the item's left edge lies, from the middle of the bar
    float solid;       // how solid the glass is
    float aurora;      // how strong the northern light in it
    float time;
    float flash;       // 0..1: news, a light runs out from the moon
    float far;         // how far that light goes
    vec4  glass; vec4 low; vec4 haze; vec4 light; vec4 hem; vec4 tip; vec4 news;
};
const float SAG = 1.5;   // a drop is a little fuller at its ends
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float n1(float x) { float i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), f); }
float shape(vec2 p) {
    vec2 c = (box.xy + box.zw) * 0.5, h = (box.zw - box.xy) * 0.5; float r = min(h.x, h.y); h.y -= SAG * smoothstep(0.0, 44.0, h.x - r - abs(p.x - c.x)); vec2 q = abs(p - c) - h + min(r, h.y); float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - min(r, h.y);
    if (moon.z < 0.5) return d;
    float m = length(p - moon.xy) - moon.z, k = max(0.01, moon.w * smoothstep(c.y - 2.0, box.w - 1.0, p.y)), e = max(k - abs(d - m), 0.0) / k; return min(d, m) - e * e * k * 0.25;
}
void main() {
    vec2 p = qt_TexCoord0 * res; float d = shape(p), in_ = clamp(0.5 - d, 0.0, 1.0);
    // a breath of shadow under it, so that it floats; further out there is nothing else
    vec4 o = vec4(glass.rgb * 0.5, in_ < 1.0 ? 0.34 * exp(-max(shape(p - vec2(0.0, 2.5)), 0.0) / 4.5) * (1.0 - in_) : 0.0); if (d > 0.6) { fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity; return; }
    vec2 n = vec2(shape(p + vec2(0.5, 0.0)) - shape(p - vec2(0.5, 0.0)), shape(p + vec2(0.0, 0.5)) - shape(p - vec2(0.0, 0.5))); n /= max(length(n), 0.001);
    float x = from + p.x, y = clamp((p.y - box.y) / (box.w - box.y), 0.0, 1.0), away = abs(x);
    // the light comes in at the end that faces the moon, or from the moon itself, and grows faint on its way along the glass
    float way = max(moon.z > 0.5 ? abs(p.x - moon.x) - moon.z : x > 0.0 ? p.x - box.x : box.z - p.x, 0.0), along = exp(-way / (moon.z > 0.5 ? 58.0 : 130.0));
    vec2 l = vec2(x > 0.0 ? -1.0 : 1.0, 0.0); float side = moon.z > 0.5 ? max(n.y, 0.0) * exp(-way / 13.0) : max(dot(n, l), 0.0), back = max(-dot(n, l), 0.0);
    // the water: nearly night above, a little lighter below, where the light gathers in slow wandering spots
    float deep = smoothstep(0.10, 1.0, y), spots = 0.45 + 1.10 * n1(x / 41.0 + time * 0.06) * (0.5 + 0.7 * n1(x / 19.0 - time * 0.08));
    vec3 body = mix(glass.rgb, low.rgb, 0.14 + 0.36 * deep); body += haze.rgb * (0.06 + 0.17 * along) * spots * exp(min(d, 0.0) / 6.0) * smoothstep(0.30, 1.0, y);
    body += mix(haze.rgb, light.rgb, 0.30) * exp(min(d, 0.0) / 4.0) * (0.20 * side * side + 0.10 * back * back);
    // tonight's northern light behind it: wide and slow, no rays
    float veil = smoothstep(0.35, 0.95, n1(x / 210.0 + time * 0.030) * 0.65 + n1(x / 83.0 - time * 0.047) * 0.45); body += mix(hem.rgb, tip.rgb, 0.25 + 0.55 * (1.0 - y)) * veil * (0.25 + 0.75 * deep) * aurora * 0.42;
    // the rim
    float lit = 0.10 + 0.10 * max(-n.y, 0.0) + along * (0.17 + 0.13 * max(n.y, 0.0)) + 0.52 * side * side + 0.16 * back * back;
    float ev = sin(3.14159 * clamp(flash, 0.0, 1.0)), gleam = exp(-pow((away - flash * far) / 80.0, 2.0)) * ev * smoothstep(1.0, 0.75, flash);
    body += news.rgb * gleam * 0.10; o = mix(o, vec4(body, solid), in_);
    float line = clamp(1.15 - abs(d + 0.55) / mix(0.72, 0.98, clamp(lit * 1.6, 0.0, 1.0)), 0.0, 1.0); vec3 shine = mix(mix(haze.rgb, light.rgb, 0.42), light.rgb, clamp(lit * 1.1, 0.0, 1.0)); shine = mix(shine, news.rgb, clamp(gleam * 0.8, 0.0, 1.0));
    float k = line * clamp(lit + 0.75 * gleam, 0.0, 0.95); o = vec4(mix(o.rgb, shine, k / max(k + o.a * (1.0 - k), 0.001)), k + o.a * (1.0 - k));
    fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity;
}
