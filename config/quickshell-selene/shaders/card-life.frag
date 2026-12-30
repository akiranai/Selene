#version 440
// card-life.frag — the living crystal card (arcanum-collection look): the border
// BURNS — blue flame tongues lick inward and upward from the rim with bright cyan
// tips and the rim edge wavers in the heat — while a warm gold highlight travels
// around it, tiny gold sparkles pop along the border, and the interior smoke
// rises like heat above the flame. Samples the pre-rendered rim + mask art
// (assets/switcher/crystal-rim*.png / crystal-mask*.png) so one shader fits every
// card variant. Phase clock advanced in QML (0 → 200π loop: the head angle and
// the sin/cos smoke drift both wrap near-seamlessly).
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O card-life.frag -o card-life.frag.qsb

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;       // phase seconds (advanced by the QML clock)
    float boost;      // 0..1 rim-life strength (selected/front cards loudest)
    float smokeAmp;   // 0..1 interior haze strength
    float flash;      // 0..1 landing flare — whole-rim surge when the launch streak arrives
    float topExt;     // fraction of the quad that is EXTRA headroom above the texture canvas
    float seed;       // per-card variation — de-syncs noise domains, phases and speeds
    float surge;      // 0..1 one-shot selection wave — a flare laps the rim once
    float fireAmp;    // 0..1 rim fire + embers amplitude (1 = crystal cards)
    float plumeAmp;   // 0..1 crown plume amplitude (1 = crystal cards)
    vec4  goldC;      // Theme.gold
    vec4  starC;      // Theme.starlight
    vec4  astralC;    // Theme.astral
    vec4  crystalC;   // Theme.crystal — the burning-blue flame
};
layout(binding = 1) uniform sampler2D rimTex;   // rim-only glow art (same padded canvas)
layout(binding = 2) uniform sampler2D maskTex;  // hex alpha mask (same padded canvas)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.55;
    for (int i = 0; i < 3; i++) { v += noise(p) * a; p = p * 2.07 + 13.0; a *= 0.5; }
    return v;
}

void main() {
    vec2  uv   = qt_TexCoord0;
    // the quad extends ABOVE the texture canvas by topExt (plume headroom):
    // uvT is texture space — negative above the canvas, where the art samples
    // transparent and only the plume lives
    vec2  uvT  = vec2(uv.x, (uv.y - topExt) / max(1.0 - topExt, 1e-4));
    vec2  uvC  = vec2(uvT.x, clamp(uvT.y, 0.0, 1.0));
    // every card lives its own life: offset phase, shift noise domains, vary speed
    float t    = time * (0.88 + 0.24 * fract(seed * 0.371)) + seed * 5.13;
    vec2  dOff = vec2(seed * 7.31, seed * 3.77);
    float rimA = texture(rimTex, uvC).a * step(0.0, uvT.y);
    float mask = texture(maskTex, uvC).a * step(0.0, uvT.y);

    // ── traveling rim light: a hot gold head orbits the border, a fainter
    // echo rides the opposite side, and the whole rim breathes slowly ──
    vec2  c    = uvT - 0.5;
    float ang  = atan(c.y, c.x);
    float ph   = mod(t * 0.9, 6.2831853);
    float d1   = abs(mod(ang - ph + 3.14159265, 6.2831853) - 3.14159265);
    float d2   = abs(mod(ang - ph + 6.28318530, 6.2831853) - 3.14159265); // opposite side
    float head = exp(-d1 * d1 * 9.0) + 0.35 * exp(-d2 * d2 * 9.0);
    float breath = 0.35 + 0.30 * sin(t * 1.2);
    vec3  headC  = mix(goldC.rgb, starC.rgb, 0.35);
    // the rim itself wavers in the heat of the fire below
    float waver  = rimA > 0.0 ? 0.8 + 0.4 * noise(uvT * vec2(7.0, 12.0) + dOff + vec2(0.0, t * 1.1)) : 0.0;
    float rimLit = rimA * (breath * 0.45 + head * 1.30) * waver * boost;
    rimLit      += rimA * flash * 2.0;              // landing flare: the whole rim surges
    // selection surge: a one-shot flare laps the rim once, starting at the crown
    float sAng   = mod(-1.5707963 + surge * 6.2831853, 6.2831853);
    float sd     = abs(mod(ang - sAng + 3.14159265, 6.2831853) - 3.14159265);
    float sWave  = exp(-sd * sd * 14.0) * sin(3.14159265 * clamp(surge, 0.0, 1.0));
    rimLit      += rimA * sWave * 2.0;
    vec3  col    = headC * rimLit;

    // ── burning blue: flame tongues licking inward and upward from the rim.
    // The rim glow is already a smooth field around the border — its inner side
    // (inside the mask) is the band the fire lives in. Vertically-stretched fbm
    // scrolled upward, sharpened into tongues, cyan-bright at the tips. ──
    float fireBand = smoothstep(0.03, 0.5, rimA) * mask;
    // (here and below: no noise where its light would be 0 anyway, which is most of the card)
    float fn    = fireBand * fireAmp > 0.0 ? fbm(uvT * vec2(8.0, 15.0) + dOff + vec2(0.0, t * 1.4))
                + 0.35 * noise(uvT * vec2(16.0, 30.0) + dOff + vec2(0.0, t * 2.3)) : 0.0;
    float flame = pow(clamp(fn * 1.9 - 0.55, 0.0, 1.0), 1.6) * fireBand;
    vec3  flameC = mix(crystalC.rgb, starC.rgb, flame * 0.75);
    float fireAmt = flame * (0.55 + 0.45 * boost) * fireAmp;
    col += flameC * fireAmt * 1.9;

    // ── crown plume: a soft, out-of-focus flame billowing UP from the top point
    // (low-frequency fbm, no sharpening → blurry by construction), living in the
    // glow pad above the hex. Dissolves with height; the landing flare spits a
    // taller plume. ──
    vec2  pc    = (uvT - vec2(0.5, 0.08)) / vec2(0.16, 0.13);
    // anchored to the crown in texture space; the quad's extra headroom (topExt)
    // gives it sky to bloom into — the gaussian dies naturally before the edge,
    // with a thin guard at the very border as belt-and-suspenders
    float env   = exp(-dot(pc, pc)) * smoothstep(0.0, 0.02, uv.y) * (1.0 - smoothstep(0.06, 0.30, uvT.y));
    float pn    = env * plumeAmp > 0.0 ? fbm(uvT * vec2(4.5, 7.0) + dOff + vec2(0.0, t * 1.9)) : 0.0;
    float plume = env * pn * pn * (0.5 + 0.5 * boost) * (1.0 + 1.5 * flash) * plumeAmp;
    col += mix(crystalC.rgb, starC.rgb, pn * 0.6) * plume * 1.8;

    // ── rising embers: sparks detach from the burning rim and the crown plume,
    // swaying upward through the headroom (cell particles in texture space) ──
    vec2  ep    = uvT * vec2(16.0, 9.0);
    ep.y       += t * 0.9;
    ep.x       += 0.35 * sin(t * 0.8 + uvT.y * 6.0 + seed);
    vec2  ecell = floor(ep);
    float eh    = hash(ecell + seed);
    vec2  epos  = fract(ep) - 0.5;
    float espark = step(0.94, eh) * exp(-dot(epos, epos) * 26.0);
    float etwk   = 0.5 + 0.5 * sin(eh * 40.0 + t * 3.0);
    float egate  = smoothstep(0.05, 0.5, rimA + exp(-dot(pc, pc)));
    float ember  = espark * etwk * egate * (0.5 + 0.5 * boost) * fireAmp;
    col += mix(goldC.rgb, crystalC.rgb, step(0.5, fract(eh * 3.0))) * ember * 1.6;

    // gold sparkle pops riding the highlight (the flash showers extra pops everywhere):
    // round points that swell and fade, not whole cells that switch
    float cellSeed = hash(floor(uvT * 40.0) + floor(t * 3.0) + seed);
    vec2  sp       = fract(uvT * 40.0) - 0.5;
    float pop      = (step(0.995, cellSeed) * rimA * head * boost
                   + step(0.96, cellSeed) * rimA * flash)
                   * exp(-dot(sp, sp) * 18.0) * sin(3.14159265 * fract(t * 3.0));
    col += goldC.rgb * pop * 2.2;
    float popA = pop * 0.9;

    // ── interior smoke RISES like heat above the flame (slight lateral sway;
    // the 0→200π clock wrap causes one subtle pattern jump per ~12 min — inaudible
    // at this alpha) ──
    vec2  drift = vec2(0.06 * sin(t * 0.35), t * 0.35) + dOff;
    // thin out with height so rising tendrils dissolve well before the crown
    // instead of being chopped by the hex mask's upper edge
    float hazeEnv = smoothstep(0.12, 0.45, uvT.y);
    float n     = mask * hazeEnv * smokeAmp > 0.0 ? fbm(uvT * vec2(3.0, 5.6) + drift + 7.0) : 0.0;
    float haze  = smoothstep(0.42, 0.85, n) * mask * hazeEnv * smokeAmp * 0.20;
    vec3  hazeC = mix(astralC.rgb * 1.3, starC.rgb, n * n * 0.5);
    col += hazeC * haze;

    float a = clamp(rimLit * 0.85 + popA + fireAmt * 0.8 + plume * 0.9 + ember * 0.8 + haze, 0.0, 1.0);
    fragColor = vec4(col, a) * qt_Opacity;
}
