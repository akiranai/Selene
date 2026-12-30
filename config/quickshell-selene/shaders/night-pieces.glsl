// night-pieces.glsl — single pieces of the painted lake on nothing, for programs that put the scene together themselves (web pages, themes).
// Only the last part of a shader: scripts/night-kit.sh bake puts it behind the functions of moon-gate.frag, so a piece is always what the wallpaper draws.
// Drawn over black and over white, the difference tells how much of the ground shows through. Used by scripts/night-kit.qml.
vec4 apart(vec3 onBlack, vec3 onWhite) { vec3 through = clamp(onWhite - onBlack, 0.0, 1.0); float a = 1.0 - min(through.r, min(through.g, through.b)); return vec4(max(onBlack, 0.0), clamp(a, 0.0, 1.0)); }
vec4 glowing(vec3 c) { c = max(c, 0.0); return vec4(c, clamp(max(c.r, max(c.g, c.b)), 0.0, 1.0)); }
struct Wave { float d, wv, n1, n2, n3; };
Wave wave(vec2 p) {                                          // the same water as in moon-gate.frag, without the rings of the islet
    float asp = res.x / res.y; Wave w; w.d = (p.y - HZ) / (1.0 - HZ); float dep = 1.0 / (w.d + 0.10); vec2 g = vec2((p.x - asp * 0.5) * dep * 0.7, dep * 2.0);
    w.n1 = vn(g * vec2(1.4, 3.4) + vec2(time * 0.10, time * 0.32)) - 0.5; w.n2 = vn(g * vec2(3.6, 9.0) + vec2(-time * 0.13, time * 0.55)) - 0.5; w.n3 = vn(g * vec2(9.0, 24.0) + vec2(time * 0.2, time * 0.9)) - 0.5; w.wv = w.n1 + 0.6 * w.n2 + 0.5 * w.n3; return w; }
vec2 mirrored(vec2 p, Wave w) { vec2 q = vec2(p.x + w.wv * 0.018 * (0.25 + w.d), HZ - (p.y - HZ) * 1.35 + w.wv * 0.070 * (0.12 + w.d)); q.y = min(q.y, HZ - 0.002); return q; }
vec3 air_(vec2 p) {                                          // the sky with its clouds, no land
    vec4 far = soft(p, 0.0), turn = soft(p, 1.0), low = soft(p, 2.0); vec3 c = sky(p, 0.74, far);
    c = mix(c, haze.rgb * 0.8 + light.rgb * 0.14, 0.62 * exp(-pow((p.y - 0.655) / 0.045, 2.0)) * (0.45 + 0.8 * low.r)); return c; }
vec3 watery(vec3 c, Wave w) { float br = dot(c, vec3(0.3, 0.5, 0.2)); c = mix(c, mix(haze.rgb, light.rgb, 0.45) * br * 1.15, 0.75 * smoothstep(0.20, 0.55, br)); return mix(mix(shade.rgb, skyTop.rgb, 0.5), c, mix(0.90, 0.52, w.d)); }
vec3 land(vec3 c, vec2 p) {                                  // the far hills of one side
    float asp = res.x / res.y; return part.x < 0.5 ? ridge(c, p, 0.690, -0.10, 1.15, 0.205, 0.52) : ridge(c, vec2(asp - p.x, p.y), 0.695, -0.16, 0.92, 0.150, 0.30); }
vec3 cloudy(vec3 c, vec2 p) { vec4 turn = soft(p, 1.0), b = part.x < 0.5 ? bank(p, 0.60, 2.3, 0.58, 0.0050, 0.0, turn, 0.0) : shoals(p, turn); return mix(c, b.rgb, b.a); }      // the high ones smaller, so that they fit into the strip the skins know
void main() {
    float asp = res.x / res.y; vec2 p = mix(view.xy, view.zw, qt_TexCoord0), m = vec2(moonAt.x * asp, moonAt.y); vec4 o = vec4(0.0);
    skyTop = skyLow = haze = shade = mid = light = warm = auroraA = auroraB = vec4(0.0); over(n0a, n0b, 1.0);
    if (piece < 0.5) {                                       // 0 sky and its reflection, all one ground
        vec3 c; if (p.y < HZ) c = air_(p); else { Wave w = wave(p); c = watery(air_(mirrored(p, w)), w); c = mix(c, mix(haze.rgb, light.rgb, 0.35), 0.42 * exp(-w.d * 26.0)); }
        o = vec4(c, 1.0);
    } else if (piece < 1.5) {                                // 1 the moon with its light in the air
        vec2 dm = p - m; float r = length(dm) / moonR, ou = max(r - 1.0, 0.0), edge = smoothstep(1.0, 0.30, length(qt_TexCoord0 - 0.5) * 2.0);
        vec3 halo = (light.rgb * 0.30 * exp(-ou * 2.6) + mix(haze.rgb, light.rgb, 0.35) * 0.26 * exp(-ou * 0.55)) * part.x * edge; o = glowing(halo);
        if (r < 1.03) {
            vec2 q = dm / moonR; float z = sqrt(max(1.0 - r * r, 0.0)), an = phase * TAU, cs = cos(0.34), sn = sin(0.34); vec2 k = vec2(q.x * cs - q.y * sn, q.x * sn + q.y * cs);
            float sun = k.x * sin(an) - z * cos(an), lit = smoothstep(-0.05, 0.30, sun), t = texture(moonTex, 0.5 + q * 0.5 * moonFit).r;
            vec3 mc = mix(mix(light.rgb * 0.70, vec3(0.70, 0.69, 0.70), 0.45), mix(light.rgb, vec3(1.0, 0.985, 0.95), 0.60), smoothstep(0.25, 0.97, t)); mc *= 0.80 + 0.20 * z;
            float e = smoothstep(1.0 + 1.2 / (moonR * res.y), 1.0 - 1.2 / (moonR * res.y), r), a = e * lit;
            // the dark side: a breath of light from the earth, so that the whole ball is there
            vec3 dark = mix(shade.rgb, mid.rgb, 0.42) * (0.30 + 0.70 * t); float da = e * (1.0 - lit) * part.y; o = vec4(o.rgb * (1.0 - da) + dark * da, o.a + da * (1.0 - o.a)); o = vec4(mix(o.rgb, mc, a), mix(o.a, 1.0, a));
        }
    } else if (piece < 2.5) o = apart(cloudy(vec3(0.0), p), cloudy(vec3(1.0), p));      // 2 clouds: part.x 0 the upper, 1 the lower bank
    else if (piece < 3.5) {                                  // 3 far hills with their reflection
        if (p.y < HZ) { vec3 h = haze.rgb * 0.8 + light.rgb * 0.14; float f = 0.62 * exp(-pow((p.y - 0.655) / 0.045, 2.0)) * (0.45 + 0.8 * soft(p, 2.0).r); vec4 l = apart(land(vec3(0.0), p), land(vec3(1.0), p)); o = vec4(mix(l.rgb, h * l.a, f), l.a); }
        else { Wave w = wave(p); vec2 q = mirrored(p, w); vec3 h = haze.rgb * 0.8 + light.rgb * 0.14; float f = 0.62 * exp(-pow((q.y - 0.655) / 0.045, 2.0)) * (0.45 + 0.8 * soft(q, 2.0).r); vec4 l = apart(land(vec3(0.0), q), land(vec3(1.0), q));
            if (l.a > 0.0) { vec3 c = mix(l.rgb / l.a, h, f); c = watery(c, w); c = mix(c, mix(haze.rgb, light.rgb, 0.35), 0.42 * exp(-w.d * 26.0)); o = vec4(c * l.a, l.a); } }
    } else if (piece < 4.5) {                                // 4 the moon's path on the water, and glints beside it
        if (p.y > HZ) { Wave w = wave(p); float path = exp(-pow((p.x - m.x + w.wv * 0.05) / (0.030 + 0.085 * w.d), 2.0)), sp = smoothstep(0.10, 0.42, w.n2 + 0.8 * w.n3 + 0.25 * w.n1); vec3 c = mix(haze.rgb, light.rgb, 0.75) * path * sp * part.x * (0.70 - 0.42 * w.d);
            c += mix(haze.rgb, light.rgb, 0.5) * smoothstep(0.30, 0.62, w.wv + 0.2) * 0.07 * exp(-abs(p.x - m.x) * 1.6); float side = smoothstep(0.0, 0.12, qt_TexCoord0.x) * smoothstep(1.0, 0.88, qt_TexCoord0.x); o = glowing(c * side * smoothstep(HZ, HZ + 0.008, p.y)); }
    } else if (piece < 5.5) { if (p.y > HZ) { vec2 at = view.xy; float wide = view.z - view.x; vec3 a, b;      // 5 a bank of lilies
        if (part.x < 0.5) { a = lilies(vec3(0.0), p, bankL, at, wide); b = lilies(vec3(1.0), p, bankL, at, wide); } else { a = lilies(vec3(0.0), p, bankR, at, wide); b = lilies(vec3(1.0), p, bankR, at, wide); } o = apart(a, b); } }
    else if (piece < 6.5) o = apart(front(vec3(0.0), p, 1.0), front(vec3(1.0), p, 1.0));                        // 6 the branch
    else if (piece < 7.5) { vec4 far = soft(p, 0.0); o = glowing((auroraA.rgb * far.b + auroraB.rgb * far.a) * part.x * smoothstep(0.0, 0.10, qt_TexCoord0.x) * smoothstep(1.0, 0.90, qt_TexCoord0.x)); }      // 7 northern light
    else {                                                   // 8 one petal
        vec2 d = (qt_TexCoord0 - 0.5) * 2.3; float an = part.x, tn = part.y; d = vec2(d.x * cos(an) - d.y * sin(an), d.x * sin(an) + d.y * cos(an)); d.y /= tn; float a = petal(d, 1.0, 0.02);
        vec3 col = mix(mix(mid.rgb, light.rgb, 0.80), mix(light.rgb, warm.rgb, 0.2), 0.55) * (0.70 + 0.30 * smoothstep(-0.8, 0.9, d.x)); o = vec4(col * a, a);
    }
    // a grain finer than one step of brightness, against rings and bands; soft light needs it in its transparency too
    float grain = (h1(floor(qt_TexCoord0 * (view.zw - view.xy) * res.y) + 0.37) - 0.5) / 255.0, thin = piece > 0.5 && piece < 1.5 || piece > 6.5 && piece < 7.5 ? smoothstep(0.0, 2.0 / 255.0, o.a) : o.a;
    o.rgb += grain * thin; if (thin != o.a) o.a += grain * thin;
    fragColor = vec4(clamp(o.rgb, 0.0, 1.0), o.a) * qt_Opacity;
}
