// Void — smoke spiralling into the singularity, the accretion ring and the lightless core.
// Premultiplied output over the pieces.
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

vec4 over(vec4 top, vec4 under) { return top + under * (1.0 - top.a); }

void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }   // light and smoke, not glass
    vec2 px = hypr_window_uv() * hypr_size;
    vec2 rel = px - voidCentre();
    float g = fxGone();
    float spin = hypr_seed.z < 0.5 ? 1.0 : -1.0;
    float R0 = 0.5 * min(hypr_size.x, hypr_size.y);
    float rc = voidCore();
    float dn = length(rel) / R0;

    // smoke: two noise layers wound into spiral arms (inner turns faster), drawn inward
    float strength = smoothstep(0.02, 0.3, g) * (1.0 - smoothstep(0.7, 1.0, g));
    vec4 smoke = vec4(0.0);
    if (strength > 0.0) {
        float sw = spin * (1.7 / (dn + 0.22) + hypr_elapsed * 1.3);
        vec2 q = fxRot(sw) * (rel / R0);
        float n1 = fxFbm(q * 2.6 + hypr_seed.xy * 13.0 + vec2(0.0, hypr_elapsed * 0.35));
        float n2 = fxFbm(fxRot(spin * 0.9 / (dn + 0.3)) * (rel / R0) * 5.0 - hypr_elapsed * 0.5);
        float inner = rc > 0.5 ? smoothstep(rc / R0 * 0.9, rc / R0 * 1.7, dn) : smoothstep(0.0, 0.1, dn);
        float env = inner * (1.0 - smoothstep(0.45, 1.35, dn)) * strength;
        float dens = smoothstep(0.3, 0.75, n1 * 0.75 + n2 * 0.35) * env;
        vec3 tone = mix(uVoid * 1.5 + uAstral * 0.5, uMagenta, smoothstep(0.4, 0.85, n2));
        tone += mix(uMagenta, uStarlight, 0.5) * 0.45 * smoothstep(0.6, 0.9, n1);            // lit wisp edges
        smoke = vec4(tone, 1.0) * min(dens * 1.15, 0.9);
    }

    vec4 o = smoke;
    if (rc >= 0.5) {
        float d = length(rel) / rc;
        float a = atan(rel.y, rel.x) + hypr_elapsed * 3.0 * spin;
        float streak = 0.55 + 0.45 * fxNoise(vec2(a * 3.0 / FX_PI + 7.0, d * 3.0 - hypr_elapsed * 2.0));
        float ring = exp(-pow((d - 1.15) * 3.2, 2.0)) * streak;
        float glow = exp(-max(d - 1.0, 0.0) * 1.6) * 0.35;
        vec3 col = mix(uMagenta, uStarlight, ring * 0.45) * ring * 1.4 + uAstral * glow;
        o = over(vec4(col, clamp(ring * 0.8 + glow * 0.4, 0.0, 1.0)), o);
        float core = 1.0 - smoothstep(0.92, 1.05, d);
        o = over(vec4(uVoid, 1.0) * core, o);                                // the core swallows all light
    }
    color = o * fxEnds() * fxInTarget(px);
}
