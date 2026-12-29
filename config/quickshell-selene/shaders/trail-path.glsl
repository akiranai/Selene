// trail-path.glsl - the path of the pointer, newest point first: x, y, when, how far; 64 points in p0..p15 of the uniform block (overlays/trails/PathArt.qml).
vec4 point_(int i) {
    i = int(clamp(float(i), 0.0, count - 1.0)); int m = i / 4, c = i - 4 * m;
    if (m < 8) { if (m < 4) { if (m < 2) return m == 0 ? p0[c] : p1[c]; return m == 2 ? p2[c] : p3[c]; } if (m < 6) return m == 4 ? p4[c] : p5[c]; return m == 6 ? p6[c] : p7[c]; }
    if (m < 12) { if (m < 10) return m == 8 ? p8[c] : p9[c]; return m == 10 ? p10[c] : p11[c]; } if (m < 14) return m == 12 ? p12[c] : p13[c]; return m == 14 ? p14[c] : p15[c];
}
// is there a line between these two (p the newer one)? Where the pen was lifted, "how far" runs on by 1000 px more than they lie apart (PointerTrail.qml)
bool joined(vec4 p, vec4 q) { return p.w - q.w - distance(p.xy, q.xy) < 500.0; }
// a smooth line through the points: where (x, y, when, how far), which way it goes there (towards the pointer), and how wide it may be: nothing in a gap, tapered beside one
void curve(float u, out vec4 p, out vec2 dir, out float open) {
    float i = min(floor(u), count - 2.0), f = u - i; int k = int(i + 0.5); vec4 b = point_(k), c = point_(k + 1), a = k > 0 ? point_(k - 1) : b, d = point_(k + 2);
    if (!joined(b, c)) { p = f < 0.5 ? b : c; dir = vec2(1.0, 0.0); open = 0.0; return; }
    float e = f * f * (3.0 - 2.0 * f); open = 1.0; bool first = k == 0; if (!first && !joined(a, b)) { first = true; open = e; } if (!joined(c, d)) { d = c; open *= 1.0 - e; }
    float lb = max(distance(b.xy, c.xy), 0.01), la = max(distance(a.xy, b.xy), 0.01), lc = max(distance(c.xy, d.xy), 0.01);      // points lie unevenly: slopes by length, so the line never swings out
    vec2 mb = !first ? ((b.xy - a.xy) / la * lb + (c.xy - b.xy) / lb * la) / (la + lb) : (c.xy - b.xy) / lb, mc = distance(c.xy, d.xy) > 0.02 ? ((c.xy - b.xy) / lb * lc + (d.xy - c.xy) / lc * lb) / (lb + lc) : (c.xy - b.xy) / lb;
    float f2 = f * f, f3 = f2 * f; p = mix(b, c, f); p.xy = (2.0 * f3 - 3.0 * f2 + 1.0) * b.xy + (f3 - 2.0 * f2 + f) * lb * mb + (3.0 * f2 - 2.0 * f3) * c.xy + (f3 - f2) * lb * mc;
    vec2 t = (6.0 * f2 - 6.0 * f) * b.xy + (3.0 * f2 - 4.0 * f + 1.0) * lb * mb + (6.0 * f - 6.0 * f2) * c.xy + (3.0 * f2 - 2.0 * f) * lb * mc; float l = length(t); dir = l > 0.001 ? -t / l : vec2(1.0, 0.0);
}
float h1(float n) { return fract(sin(n * 127.1 + 11.9) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wave(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
