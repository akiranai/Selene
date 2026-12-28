#version 440
// note-branch.frag - the wood of the notification journal's branch (scripts/build-note-branch.py: r tone, g when it grows, b how far from the
// middle of its limb, a coverage), coloured like the bar's twig, and the light that draws it. Its blossoms: note-bloom.
// The bough (long 0) is one picture. The stem: a picture that repeats downwards for as long as the list is, thinner towards its end; it moves with
// the list, only where it leaves the bough it stands still. A side twig: a piece (`part`) of a picture.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o note-branch.frag.qsb note-branch.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;         // of this piece
    float long_;       // how long the stem is; 0: this is the bough; below 0: a side twig
    float scroll;      // how far the list has gone
    float lod;         // which size of the picture
    float time;
    float clock;       // seconds since the journal began to come; backwards when it goes
    float grow;        // in so many seconds the light has gone ...
    float path;        // ... so far
    float start;       // how far it had gone where this piece begins
    float more;        // the stem goes on below: it fades there instead of ending
    vec4  part;        // x, y, width, height in the picture, 0..1
    vec4  shade; vec4 mid; vec4 light; vec4 glass; vec4 haze; vec4 gold; vec4 ink;
};
const float PERIOD = 880.0;
float line_(float y) { float a = 6.2831853 * y / PERIOD; return 3.4 * sin(2.0 * a + 0.6) + 2.2 * sin(5.0 * a + 2.0) + 0.9 * sin(13.0 * a + 4.0); }
float due(float s) { return grow * asin(clamp(s / path, 0.0, 1.0)) * 0.63662; }
float since(float g, float y) { return long_ > 0.0 ? clock - due(start + y) - max(g * 128.0 - 32.0, 0.0) / 110.0 : long_ < 0.0 ? clock - due(start) - g * 128.0 / 210.0 : clock - due(start + g * 800.0); }      // seconds since the light went by here
void main() {
    vec2 q = qt_TexCoord0 * res, u = qt_TexCoord0; float veil = 1.0;
    if (long_ > 0.0) {
        float left = long_ - q.y; if (left < 0.0) discard;
        float Y = q.y + scroll, c = line_(Y), still = smoothstep(4.0, 80.0, q.y), slim = mix(0.26 + 0.74 * smoothstep(0.0, 190.0, left), 1.0, more);
        float sway = 1.6 * sin(time * 0.55 + q.y * 0.006) * smoothstep(60.0, 900.0, q.y), x = q.x - 70.0 - c * still - sway;
        u = vec2((70.0 + c + x / mix(1.0, slim, smoothstep(8.0, 2.0, abs(x)))) / res.x, fract(Y / PERIOD));
        veil = mix(1.0, smoothstep(0.0, 26.0, q.y), smoothstep(5.0, 8.0, abs(x))) * smoothstep(0.0, mix(5.0, 70.0, more), left);
    } else if (long_ < 0.0) u = part.xy + u * part.zw;
    else u.y += sin(time * 0.55 + u.x * 5.0) * 1.3 / res.y * sin(3.14159 * clamp(u.x * 1.05, 0.0, 1.0)) * smoothstep(0.98, 0.80, u.x);
    vec4 s = textureLod(source, u, lod); vec3 v = s.rgb / max(s.a, 0.004); float t = since(v.g, q.y), a = s.a * veil, k;
    k = smoothstep(0.12, 0.85, t); a *= smoothstep(v.b - 0.45, v.b + 0.01, k * 1.02) * smoothstep(0.0, 0.10, k);          // out of the line of light, thin at first
    vec3 grey = mix(haze.rgb, ink.rgb, 0.45), bark = mix(glass.rgb, mix(shade.rgb, grey, 0.42), smoothstep(0.05, 0.42, v.r)); bark = mix(bark, grey * 0.96, smoothstep(0.36, 0.84, v.r));
    vec4 o = vec4(bark, 1.0) * a;
    if (clock < grow + 1.6) {             // the light itself: a fine line, its glow, brightest at its head
        vec4 far = textureLod(source, u, 4.2); float tf = since(far.g / max(far.a, 0.004), q.y), on = smoothstep(-0.012, 0.012, t) * s.a * veil * smoothstep(0.62, 0.10, v.b);
        float line = on * (exp(-max(t, 0.0) * 2.6) * 0.95 + 0.8 * exp(-t * t * 260.0)), halo = far.a * veil * smoothstep(-0.05, 0.02, tf) * (0.34 * exp(-max(tf, 0.0) * 2.3) + 0.75 * exp(-tf * tf * 130.0));
        vec3 l = mix(gold.rgb, light.rgb, 0.42); o += vec4(mix(l, vec3(1.0), 0.45) * line + l * halo, 0.35 * line + 0.12 * halo) * (1.0 - 0.45 * a);
    }
    if (o.a < 0.003 && o.r < 0.003) discard; fragColor = o * qt_Opacity;
}
