#version 440
// sky-grade — colour-grades the user's sky picture to the current hour of the night
// (SkyHours). Recolours toward the hour's top→horizon gradient keeping each pixel's
// luminance, scales the whole picture to `picture` (how much survives, ≥ 0.25), lifts the
// shadows a little into the hour colour (so darkness has the hour's hue, not grey), then
// gives the picture's highlights (its moon) back by `highlight` so they stay luminous.
// gradeOn = 0 → pass-through.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec4  gradeTop;       // hour colour at the top of the sky
    vec4  gradeHorizon;   // hour colour at the horizon
    float picture;        // 0.25..1 — luminance survival
    float highlight;      // 0..1 — how much of the brightest parts return
    float gradeOn;        // 0 = pass-through
    float dip;            // 0..1 — wrap swap darkening (pre-dawn → nightfall)
};
layout(binding = 1) uniform sampler2D source;

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void main() {
    vec4 src = texture(source, qt_TexCoord0);
    if (gradeOn < 0.5) { fragColor = src * qt_Opacity; return; }
    vec3 c = src.a > 0.0 ? src.rgb / src.a : vec3(0.0);
    float L = lum(c);
    vec3 grad = mix(gradeTop.rgb, gradeHorizon.rgb, smoothstep(0.0, 0.85, qt_TexCoord0.y));
    vec3 hue = grad / max(lum(grad), 1e-3);                 // the hour's hue at unit luminance
    vec3 tinted = mix(c, hue * L, 0.65);                    // recolour, keep luminance
    vec3 g = tinted * picture;                              // the hour's darkness
    g += grad * 0.35 * (1.0 - L);                           // shadows lean into the hour
    float hl = smoothstep(0.55, 0.92, L);                   // the picture's moon / bright sky
    g = mix(g, mix(tinted, c, 0.35), hl * highlight);       // highlights return, faintly tinted
    g *= 1.0 - 0.9 * clamp(dip, 0.0, 1.0);
    fragColor = vec4(g * src.a, src.a) * qt_Opacity;
}
