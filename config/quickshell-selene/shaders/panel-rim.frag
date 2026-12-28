#version 440
// panel-rim.frag - the frame of a window-shaped menu: the clock's enamel band made narrow, with a moon on each side.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o panel-rim.frag.qsb panel-rim.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float radius;
    float px;         // one screen pixel
    float open;       // the band is drawn from the top moon round to the foot
    float marg;       // room outside the panel
    float at;         // the upper moon, from the middle
    vec2  size;       // the item, room included
    vec4  beads;      // moons: top (full), right and left (half), bottom (new)
    vec4  ink;
    vec4  gold;
    vec4  enamel;
    vec4  glass;
};
float fillS(float d) { return clamp(0.5 - d / px, 0.0, 1.0); }
float lineS(float d, float w) { return clamp(0.5 + (w * 0.5 - abs(d)) / px, 0.0, 1.0) * min(1.0, w / px + 0.25); }
float star4(vec2 p, vec2 r) { p = abs(p) / r; return (pow(pow(p.x + 1e-4, 0.72) + pow(p.y + 1e-4, 0.72), 1.3889) - 1.0) * min(r.x, r.y) * 0.85; }
vec4 over(vec4 a, vec3 c, float k) { return vec4(mix(a.rgb, c, k), a.a + (1.0 - a.a) * k); }
vec4 moon(vec4 o, vec2 p, float lit, float on) {     // lit: 1 full, 0.5 its right half, 0 new
    float r = length(p) - 5.2; on *= step(0.5, on);
    o = over(o, glass.rgb * 0.3, exp(-max(r, 0.0) / 2.6) * 0.55 * on); o = over(o, glass.rgb * 0.8, fillS(r) * on);
    float l = lit > 0.9 ? 1.0 : lit > 0.4 ? fillS(-p.x) : 0.0; o = over(o, ink.rgb, fillS(r + 0.6) * l * on); return over(o, ink.rgb, lineS(r, 1.0) * 0.95 * on);
}
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size, h = size * 0.5 - marg, q = abs(p) - h + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius; vec4 o = vec4(0.0);
    if (d < -14.0 && abs(p.x) > 14.0) discard;
    float way = abs(atan(p.x * h.y / h.x, -p.y)) / 3.14159, k = smoothstep(way - 0.02, way + 0.02, open * 1.06 - 0.02);
    // light falls from the upper left
    vec2 n = normalize(max(q, 0.0) * sign(p) + vec2(1e-4) + (q.x > q.y ? vec2(sign(p.x), 0.0) : vec2(0.0, sign(p.y))) * step(max(q.x, q.y), 0.0));
    float lit = 0.62 + 0.38 * dot(n, vec2(-0.55, -0.83));
    o = over(o, mix(enamel.rgb, glass.rgb, 0.45 - 0.30 * lit), clamp(fillS(d) - fillS(d + 6.0), 0.0, 1.0) * 0.92 * k);
    bool side = q.x > q.y; float along = side ? p.y : p.x, c = mod(along + 5.0, 10.0) - 5.0, big = step(abs(mod(along + 25.0, 50.0) - 25.0), 2.0);
    if (max(q.x, q.y) - radius < 1.0 && min(q.x, q.y) < 0.0) o = over(o, ink.rgb, lineS(c, 0.8) * smoothstep(px, -px, abs(d + 3.0) - 1.3 - 0.9 * big) * (0.24 + 0.30 * big) * k);
    o = over(o, ink.rgb, lineS(d + 0.6, 1.3) * (0.55 + 0.40 * lit) * k);
    o = over(o, gold.rgb, lineS(d + 6.0, 0.9) * (0.35 + 0.30 * lit) * k);
    // a small star in every corner, inside the band
    vec2 a = h - abs(p) - vec2(13.0); float s = star4(a, vec2(3.2, 3.2)); o = over(o, gold.rgb, fillS(s) * 0.75 * k * step(d, -6.0));
    float in_ = smoothstep(0.0, 0.25, open), mid = smoothstep(0.45, 0.6, open), end = smoothstep(0.85, 1.0, open); float e = 3.0;
    o = moon(o, p + vec2(-at, h.y - e), 1.0, beads.x * (0.5 + 0.5 * in_)); if (mid > 0.5) { o = moon(o, p - vec2(h.x - e, 0.0), 0.5, beads.y); vec2 l = p + vec2(h.x - e, 0.0); o = moon(o, beads.w > 1.5 ? l : -l, beads.w > 1.5 ? 1.0 : 0.5, min(1.0, beads.w)); }
    if (end > 0.5) o = moon(o, p - vec2(0.0, h.y - e), 0.0, beads.z);
    fragColor = vec4(o.rgb * o.a, o.a) * qt_Opacity;
}
