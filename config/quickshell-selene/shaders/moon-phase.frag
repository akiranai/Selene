#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;     // painted lunar albedo (assets/moon-surface.png)
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float phase;        // 0 = new .. 0.25 first quarter .. 0.5 full .. 0.75 last quarter .. 1 = new
    float softness;     // terminator penumbra half-width (in N·L units)
    float limb;         // limb-darkening amount 0..1
    float glowStrength; // outer bloom intensity
    vec3  litWarm;      // lit-side HIGH tone (bright highlands) — moonstone
    vec3  shadowCool;   // multiply tint on the shadow side (earthshine, faint) — deep astral/navy
    vec3  glowColor;    // outer halo colour
    vec3  litLow;       // lit-side LOW tone (dark maria) — lavender/astral; duotone with litWarm
};

const float PI = 3.14159265359;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p  = (uv - 0.5) * 2.0;          // -1..1 across the item
    float r = length(p);
    if (r > 1.3) { fragColor = vec4(0.0); return; }

    // soft anti-aliased disc edge
    float aa   = fwidth(r) + 0.003;
    float disc = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);

    // reconstruct a sphere normal for the visible hemisphere
    float z = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));
    vec3  n = normalize(vec3(p.x, p.y, z));

    // light direction from phase: 0 -> away (new), 0.5 -> toward viewer (full).
    // first quarter (0.25) lights the right limb (waxing); last quarter (0.75) the left.
    float a = phase * 2.0 * PI;
    vec3  L = normalize(vec3(sin(a), 0.0, -cos(a)));

    float ndl = dot(n, L);
    float t   = smoothstep(-softness, softness, ndl);   // 0 = shadow, 1 = lit

    vec3 surf = texture(source, uv).rgb;
    // DUOTONE: drive surface colour from albedo LUMINANCE mapped into the palette
    // (not a warm multiply) — dark maria → litLow (lavender/astral), bright highlands
    // → litWarm (moonstone). Keeps real lunar detail but in the Selene palette.
    float lum = dot(surf, vec3(0.299, 0.587, 0.114));
    // stretch the albedo's narrow range so maria read clearly as litLow and
    // highlands as litWarm — gives the duotone its stylized contrast
    float d   = smoothstep(0.34, 0.92, lum);
    vec3 lit  = mix(litLow, litWarm, d);
    vec3 dark = mix(litLow, litWarm, d) * shadowCool;    // earthshine: same tones, dimmed & cooled
    vec3 col  = mix(dark, lit, t);

    // painterly relief along the terminator — the smooth albedo's slope toward
    // the light gently brightens/darkens near the shadow line, suggesting large
    // relief without photoreal crater noise
    float h0 = dot(surf, vec3(0.3333));
    float h1 = dot(texture(source, uv - vec2(sign(L.x) * 0.02, 0.0)).rgb, vec3(0.3333));
    float nearTerm = 1.0 - smoothstep(0.0, 0.4, abs(ndl));
    col *= 1.0 + (h1 - h0) * 3.0 * nearTerm;

    // luminous rim-light just inside the lit limb (anime-style edge glow) — cool starlight
    float rim = smoothstep(0.74, 0.99, r) * t * disc;
    col += vec3(0.75, 0.89, 1.0) * rim * 0.30;

    // limb darkening toward the edge of the sphere
    col *= mix(1.0, smoothstep(0.0, 0.55, z), limb);

    // ── composite with PREMULTIPLIED alpha (Qt ShaderEffect expects premult) ──
    // Output ONLY the disc: rgb and alpha are both scaled by `disc`, so every pixel
    // outside the circle is fully transparent — no glow/colour can spill into the
    // square widget bounds. The soft outer glow is provided by the QML halo ring.
    // (glowColor/glowStrength are kept as uniforms for compatibility but unused here.)
    fragColor = vec4(col * disc, disc) * qt_Opacity;
}
