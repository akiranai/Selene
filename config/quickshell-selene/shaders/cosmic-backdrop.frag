#version 440
// cosmic-backdrop.frag — animated nebula for Selene surfaces.
// Replaces the static SpaceBackdrop starfield: fBm nebula clouds through a
// 5-stop palette ramp + 3 parallax star layers. Tints are per-surface.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O cosmic-backdrop.frag -o cosmic-backdrop.frag.qsb

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float iTime;          // PHASE seconds — already advanced at driftSpeed by the QML clock
    vec2  iResolution;    // surface size in px
    vec4  tintPrimary;    // surface signature primary (rgb used)
    vec4  tintAccent;     // surface signature accent  (rgb used)
    float intensity;      // 0 = barely there, 1 = full nebula
    float driftSpeed;     // 0 = static, 1 = normal, 2 = fast
    float starAmount;     // 0 = no procedural stars (e.g. Sky Chart), 1 = full
    float seed;           // per-open random offset so streaks differ each time a surface opens
    float sweep;          // carousel comet progress 0..1 (<0 = no comet)
    float sweepDir;       // carousel nav direction: +1 = left→right, -1 = right→left
    float sweepSeed;      // per-swap random seed (varies comet path / brightness)
    vec2  skyOffset;      // sky position: workspace parallax + pointer drift (uv shift)
    float pulse;          // music bass amplitude 0..1 — the nebula breathes with it
    float overlayMode;    // 1 = translucent overlay over a sky.png decor image (alpha follows brightness)
    float sweepFlight;    // carousel comet flight duration in SECONDS (sweep is in seconds too)
    vec4  tintPrimaryFrom; // outgoing surface tints during a carousel swap — the comet's
    vec4  tintAccentFrom;  // wake recolors the sky from these to tintPrimary/tintAccent
    float starDensity;     // 0..2 — star-field crowding (1 = default thresholds)
    float meteorFreq;      // 0..2 — shooting-star frequency (0 = none, 1 = default)
    float nebulaDetail;    // 0.5..2 — cloud fineness / fBm scale (1 = default)
    float heartSat;        // 0..1 — magenta spine strength (default 0.55)
    float auroraAmt;       // 0..2 — aurora-ribbon strength (0 = none, 1 = default)
    vec4  auroraColor;     // aurora curtain base tint (rgb used — Theme.aurora)
    float nebulaVibrance;  // 0..2 — master saturation of the final nebula colour (1 = current)
    float vignetteAmt;     // 0..1 — centre-calm strength (1 = current 0.45 floor, 0 = none)
    float auroraSpeed;     // 0..2 — aurora drift-speed multiplier (1 = current)
    float meteorBright;    // 0..2 — meteor brightness scale (1 = current)
    float meteorTrail;     // 0..2 — meteor tail-length scale (1 = current)
    float overlayStrength; // 0..2 — nebula opacity over a sky image in overlay mode (1 = current)
    vec4  hourTop;         // SkyHours: the hour's colour at the top of the sky
    vec4  hourHorizon;     //           …and at the horizon
    vec4  hourGlow;        //           horizon glow colour (power's ember, the green hour…)
    float hourGlowAmt;     // 0..1 — horizon glow strength
    float hourWash;        // 0..1 — how much the hour colour covers the sky (high w/o a picture)
    float hourStarAngle;   // degrees — the star field's rotation for this hour (15° per hour)
    float hourSmoke;       // 0..1 — abyss smoke pooled low in the sky
    float hourDip;         // 0..1 — wrap-swap darkening (pre-dawn → nightfall skips the day)
    float hourOn;          // 0..1 — 0 = no hour: today's sky, bit-for-bit
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i + vec2(0,0)), hash(i + vec2(1,0)), f.x),
               mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 5; i++) { v += a * noise(p); p = rot * p * 2.0; a *= 0.5; }
    return v;
}

// independent 2D random in [0,1)² — used so star X and Y jitter separately
vec2 hash2(vec2 p) {
    return fract(sin(vec2(dot(p, vec2(127.1, 311.7)),
                          dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float starLayer(vec2 uv, float density, float threshold) {
    vec2 cellID = floor(uv);
    vec2 cellF  = fract(uv);
    float seed  = hash(cellID);
    if (seed < threshold) return 0.0;
    // place the star anywhere in the cell (independent x/y) — no diagonal grid
    vec2  pos = 0.12 + 0.76 * hash2(cellID + 1.7);
    float d   = length(cellF - pos);
    // per-star twinkle: varied rate, phase, depth — so they don't blink in lockstep
    float r1   = hash(cellID + 7.3);
    float r2   = hash(cellID + 19.1);
    float rate = 0.35 + 2.4 * r1;                 // slow ↔ fast
    float ph   = seed * 6.2831853;                // random phase
    float amp  = 0.20 + 0.5 * r2;                 // some barely shimmer, some pulse hard
    float tw   = (1.0 - amp) + amp * sin(iTime * rate + ph);
    float size = 0.035 + 0.05 * r2;               // small, varied apparent size (crisp dots)
    return (1.0 - smoothstep(0.0, size, d)) * tw * density;
}

// ─── occasional shooting stars (meteor streaks) ─────────────────────
// Three independent "lanes"; each fires on ~half its periods at a random
// position/direction (~one streak every ~10 s). Returns the bright streak
// colour AND, via `warp`, a displacement that drags the nebula "smoke" along
// each streak's direction of travel (a wake). `seed` shifts the whole timeline
// per open so the sequence/positions differ every time a surface is shown.
vec3 streaks(vec2 uv, vec2 ar, out vec2 warp) {
    vec3 acc = vec3(0.0);
    warp = vec2(0.0);
    if (meteorFreq < 0.01) return acc;
    vec2 a = uv * vec2(ar.x, 1.0);                  // aspect-corrected coord
    float st = iTime + seed * 13.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float period = 11.0 + 5.0 * fi;             // ~11, 16, 21 s lanes
        float tnorm  = st / period + fi * 0.37;
        float idx    = floor(tnorm);
        float local  = fract(tnorm);
        if (hash(vec2(idx * 1.93 + fi * 7.1 + seed, 4.0)) >= 0.5 * meteorFreq) continue;  // fire chance rides the knob
        vec2  rnd = hash2(vec2(idx * 1.7 + seed * 2.0, fi * 3.3 + 11.0));
        float dur = 0.045 + 0.04 * rnd.x;           // short flight (fraction of the period)

        // per-streak brightness — skewed so most are modest, the rare one is brilliant
        float br     = hash(vec2(idx * 3.7 + seed, fi + 2.0));
        float bright = (0.55 + 2.6 * br * br) * meteorBright;

        vec2  start   = vec2(mix(0.04, 0.96, rnd.y) * ar.x, mix(-0.08, 0.34, rnd.x));
        float dirSign = hash(vec2(idx + seed, fi + 9.0)) < 0.5 ? -1.0 : 1.0;
        vec2  dir     = normalize(vec2(dirSign * mix(0.45, 1.05, rnd.x), 0.85));
        float travel  = 1.25;
        float headProg = min(local / dur, 1.0);     // head position (freezes at flight end)
        float headDist = headProg * travel;

        // ── bright streak — only while in flight ──
        if (local <= dur) {
            float prog = local / dur;
            vec2  head = start + dir * prog * travel;
            float tailLen = (0.10 + 0.09 * rnd.y) * (0.7 + 0.5 * bright) * meteorTrail;
            vec2  tail = head - dir * tailLen;
            vec2  pa = a - tail, ba = head - tail;
            float h    = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
            float dist = length(pa - ba * h);
            float w    = 0.003 + 0.0022 * bright;          // brighter meteors read thicker
            float core = (1.0 - smoothstep(0.0, w, dist));
            float life = sin(prog * 3.14159265);
            // per-lane tint (i=0 cool-blue, 1 magenta, 2 warm-gold) → warm end with rnd.x
            vec3  laneCol = i == 0 ? vec3(0.72, 0.85, 1.0)
                          : i == 1 ? vec3(0.86, 0.60, 1.0)
                                   : vec3(1.0, 0.86, 0.62);
            vec3  sc   = mix(laneCol, vec3(1.0, 0.97, 0.9), rnd.x * 0.5);
            acc += sc * core * pow(h, 1.6) * life * 1.6 * bright;
        }

        // ── smoke wake along the WHOLE traveled path ──
        // The disturbance is created as the head passes a point, then keeps drifting in
        // `dir` and slowly dissipates over a few seconds (it doesn't snap back).
        float s  = dot(a - start, dir);                    // arc position along the path
        float sc = clamp(s, 0.0, headDist);
        float perp     = length((a - start) - dir * sc);
        float perpFall = (1.0 - smoothstep(0.0, 0.17, perp));
        // smooth along-path window — fade in from the start, fade out *just behind* the
        // head, so there's no hard edge where the disturbance ends.
        float alongFall = smoothstep(0.0, 0.07, s) * (1.0 - smoothstep(headDist - 0.12, headDist, s));
        float passLocal = (sc / travel) * dur;             // local time the head was at sc
        float elapsed   = max(0.0, (local - passLocal) * period);  // seconds since passing
        float fade  = exp(-elapsed / 2.4);                 // slow dissipation, no snap-back
        float push  = 1.0 - exp(-elapsed / 0.45);          // smoke eases outward once hit
        float adv   = push + 0.10 * elapsed;               // …and keeps drifting along
        warp += dir * perpFall * alongFall * fade * (0.3 + 0.7 * adv) * (0.5 + 0.5 * bright) * 0.22;
    }
    return acc;
}

// ─── scripted carousel comet ────────────────────────────────────────
// A single brilliant comet crosses the sky as `sweep` goes 0→1 (the carousel swap).
// Direction follows the nav direction (sweepDir ±1). `sweep` is SECONDS since the
// swap started; flight lasts `sweepFlight` seconds. Pure light streak — it never
// warps the nebula (see note at the bottom); the tint wipe rides its head instead.
vec3 carouselComet(vec2 uv, vec2 ar, out vec2 warp) {
    warp = vec2(0.0);
    vec2 a = uv * vec2(ar.x, 1.0);
    bool ltr = sweepDir >= 0.0;

    // per-swap randoms — entry/exit heights (angle + crossing point), brightness, tail, tint
    float r1 = hash(vec2(sweepSeed * 1.7 + 0.3, 1.3));
    float r2 = hash(vec2(sweepSeed * 2.3 + 4.1, 7.7));
    float r3 = hash(vec2(sweepSeed * 3.1 + 9.2, 4.9));
    float r4 = hash(vec2(sweepSeed * 4.7 + 2.6, 8.4));

    float y0 = mix(-0.05, 0.42, r1);                       // varied entry height
    float y1 = mix(0.55, 1.05, r2);                        // varied exit height
    vec2 startP = vec2(ltr ? -0.30 : ar.x + 0.30, y0);
    vec2 endP   = vec2(ltr ? ar.x + 0.30 : -0.30, y1);
    vec2 dir    = normalize(endP - startP);
    float flightT = max(sweepFlight, 0.05);
    float fl    = clamp(sweep / flightT, 0.0, 1.0);        // flight progress (head freezes at exit)
    vec2 head   = mix(startP, endP, fl);
    float life  = smoothstep(0.0, 0.12, fl) * (1.0 - smoothstep(0.82, 1.0, fl));

    float bright  = 1.3 + 2.0 * r3 * r3;                   // mostly bright, occasionally brilliant
    float tailLen = 0.22 + 0.22 * r4;
    // carry the incoming surface accent so the comet paints the new sky's hue as it crosses
    vec3  tint    = mix(mix(vec3(0.92, 0.96, 1.0), vec3(1.0, 0.96, 0.85), r4), tintAccent.rgb, 0.4);

    // bright streak: head + tail
    vec2  tail = head - dir * tailLen;
    vec2  pa = a - tail, ba = head - tail;
    float h    = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
    float dist = length(pa - ba * h);
    float w    = 0.004 + 0.004 * r3;                       // brighter reads a touch thicker
    float core = (1.0 - smoothstep(0.0, w, dist));
    vec3  col  = tint * core * pow(h, 1.5) * life * bright;

    // NO smoke wake: any decaying warp must eventually return the displaced smoke
    // to its origin, which reads as the nebula "resetting" after each swap. The
    // comet is a pure light streak; the tint wipe carries the transition instead.
    return col;
}

// ─── tint wipe ──────────────────────────────────────────────────────
// Recolor front that travels with the comet head: sky behind it wears the NEW
// surface tints, sky ahead keeps the OLD (tint*From) — the comet brings the new
// sky with it instead of the whole screen recoloring at once. Geometry MUST stay
// in sync with carouselComet() above (same randoms → same path). Returns 0 = old
// palette, 1 = new; `wob` is an fbm offset so the front is a tide, not a ruler.
float cometWipe(vec2 a, vec2 ar, float wob) {
    bool ltr = sweepDir >= 0.0;
    float r1 = hash(vec2(sweepSeed * 1.7 + 0.3, 1.3));
    float r2 = hash(vec2(sweepSeed * 2.3 + 4.1, 7.7));
    float y0 = mix(-0.05, 0.42, r1);
    float y1 = mix(0.55, 1.05, r2);
    vec2 startP = vec2(ltr ? -0.30 : ar.x + 0.30, y0);
    vec2 endP   = vec2(ltr ? ar.x + 0.30 : -0.30, y1);
    vec2 dir    = normalize(endP - startP);
    // the recolor TRAILS the comet at ~half its speed with a wide feather — a tide
    // following the streak, so each spot eases through the change instead of flipping
    float wipeT = max(sweepFlight, 0.05) * 2.2;
    float wfl   = clamp(sweep / wipeT, 0.0, 1.0);
    float curS  = dot(mix(startP, endP, wfl) - startP, dir);
    float s     = dot(a - startP, dir);
    float m     = (1.0 - smoothstep(curS - 0.45, curS + 0.45, s + wob));
    // off-axis corners can sit past the exit point — force-complete by wipe end
    return max(m, smoothstep(0.88, 1.0, wfl));
}

// star field turned about a pole above the top edge — each hour owns its angle, so a
// swap visibly wheels the sky (never accumulates → never resets)
vec2 starTurn(vec2 u, vec2 ar) {
    float a = radians(hourStarAngle) * clamp(hourOn, 0.0, 1.0);
    vec2 pole = vec2(0.5 * ar.x, -0.9);
    vec2 q = u * ar - pole;
    float c = cos(a), sn = sin(a);
    return (vec2(c * q.x - sn * q.y, sn * q.x + c * q.y) + pole) / ar;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 ar = vec2(iResolution.x / max(iResolution.y, 1.0), 1.0);   // square up the cells

    // shooting stars + carousel comet — bright streak colour (added at the end) + a wake
    // displacement that drags the nebula sampling along each streak's direction of travel.
    vec2 warp = vec2(0.0);
    vec3 meteorCol = vec3(0.0);
    if (starAmount > 0.0 && driftSpeed > 0.0) { vec2 w; meteorCol = streaks(uv, ar, w); warp += w; }
    vec3 cometCol = vec3(0.0);
    if (sweep >= 0.0) { vec2 w; cometCol = carouselComet(uv, ar, w); warp += w; }

    // sky-shifted coord — workspace switches / pointer drift turn the heavens
    vec2 uvs = uv + skyOffset;

    // nebula sample coord, pushed by the wake (sample "behind" → smoke moves with it)
    vec2 p = ((uvs - 0.5) * ar - warp) * 2.5;

    float t = iTime * 0.015;

    // ── milky-way band — a diagonal river of light (Nebula_a reference): clouds
    // and stars concentrate inside a gaussian band around a slowly precessing axis
    float bang = 0.62 + sin(iTime * 0.002) * 0.10;                     // ~35° diagonal, slow sway
    vec2  bnorm = vec2(-sin(bang), cos(bang));                         // band normal
    float bd    = dot((uvs - 0.5) * ar, bnorm);                        // signed distance to band axis
    bd += (fbm(p * 0.6 + vec2(t * 0.3, -t * 0.2)) - 0.5) * 0.35;       // wavy edges, not a ruler line
    float band  = exp(-bd * bd / 0.055);                               // wide glow
    float core  = exp(-bd * bd / 0.009);                               // bright spine

    float n1 = fbm(p * nebulaDetail + vec2(t, t * 0.4));
    float n2 = fbm(p * 1.8 * nebulaDetail + vec2(-t * 1.7, t * 0.9));
    float density = n1 * 0.65 + n2 * 0.35;
    density = pow(density, 1.3 - 0.2 * pulse);   // bass swells the clouds slightly
    density *= 0.45 + 0.95 * band;               // clouds gather along the band

    // surface tints — during a carousel swap the comet's front wipes them
    // spatially from the outgoing palette (tint*From) to the incoming one
    vec3 tp = tintPrimary.rgb, ta = tintAccent.rgb;
    if (sweep >= 0.0) {
        float wob = (fbm(p * 0.8) - 0.5) * 0.25;
        float m = cometWipe(uv * vec2(ar.x, 1.0), ar, wob);
        tp = mix(tintPrimaryFrom.rgb, tp, m);
        ta = mix(tintAccentFrom.rgb,  ta, m);
    }

    vec3 VOID      = vec3(0.024, 0.031, 0.094);
    vec3 INDIGO    = vec3(0.078, 0.114, 0.267);
    vec3 STARLIGHT = vec3(0.749, 0.890, 1.000);
    vec3 MAGENTA   = vec3(0.62, 0.36, 0.82);
    vec3 col;
    if (density < 0.28)      col = mix(VOID,   INDIGO, density / 0.28);
    else if (density < 0.55) col = mix(INDIGO, tp,     (density - 0.28) / 0.27);
    else if (density < 0.78) col = mix(tp,     ta,     (density - 0.55) / 0.23);
    else                     col = mix(ta,     STARLIGHT, (density - 0.78) / 0.22);
    // magenta-violet heart along the spine, like the reference's dense dust core
    col = mix(col, MAGENTA, core * smoothstep(0.35, 0.8, density) * heartSat);

    // aspect-corrected, finer cells → small round (not stretched) stars.
    // Density rides the band (0.35× in the void, up to ~1.6× inside the river),
    // so the stars CLUSTER along the milky way like the reference.
    float starBoost = 0.35 + 1.25 * band + 0.5 * core;
    // thresholds ride starDensity: 0 → no stars, 1 → defaults, 2 → twice the crowd.
    // hue per layer (far magenta-violet, mid cyan, near warm gold, micro cool) so the
    // field reads nebular rather than plain white/gold.
    vec2 su = starTurn(uv, ar);
    vec3 stc = vec3(0.0);   // stars: inside the nebula today; above the hour wash when an hour shows
    stc += starAmount * starBoost * vec3(0.60,0.50,0.74)  * starLayer((su + skyOffset * 0.5) * ar * 150.0 + vec2(t * 0.3, 0.0),   0.4, 1.0 - 0.03  * starDensity);
    stc += starAmount * starBoost * vec3(0.66,0.90,1.0)   * starLayer((su + skyOffset * 0.75) * ar * 90.0  + vec2(t * 0.6, t*0.2), 0.7, 1.0 - 0.012 * starDensity);
    stc += starAmount * starBoost * vec3(1.0,0.94,0.78)   * starLayer((su + skyOffset) * ar * 55.0  + vec2(t * 1.0, t*0.5), 1.0, 1.0 - 0.004 * starDensity);
    // dense micro-star dust inside the spine only
    stc += starAmount * core * vec3(0.78, 0.86, 1.0) * starLayer((su + skyOffset * 0.9) * ar * 230.0 + vec2(t * 0.4, t * 0.1), 0.5, 1.0 - 0.038 * starDensity);

    // occasional shooting stars (gated on stars enabled + motion on)
    stc += starAmount * meteorCol;
    bool hourStars = hourOn > 0.001;
    if (!hourStars) col += stc;

    // (the aurora is its own layer now — overlays/AuroraLayer.qml)

    // master nebula saturation — pull toward/away from luminance-grey (1 = current look)
    col = mix(vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), col, nebulaVibrance);

    // soft center vignette: keep the nebula loud at the screen edges, calm
    // behind the centered surface so content stays legible (PSP-XMB feel).
    // vignetteAmt scales the centre dip: 1 = current 0.45 floor, 0 = no vignette.
    float vig = mix(1.0 - 0.55 * clamp(vignetteAmt, 0.0, 1.0), 1.0, smoothstep(0.18, 0.72, length(uv - 0.5)));
    col *= vig;

    // carousel comet rides ON TOP of the vignette so it stays bright across the centre
    col += cometCol;

    col *= 1.0 + 0.16 * pulse;   // the whole sky breathes faintly with the bass

    col = mix(VOID, col, clamp(intensity, 0.0, 1.0));

    // overlay mode: sit translucently over a sky.png decor image — alpha follows
    // brightness so the image shows through the void while clouds/stars/meteors
    // still live on top (premultiplied output)
    float a = mix(1.0, clamp(max(col.r, max(col.g, col.b)) * 1.15 * overlayStrength, 0.0, 1.0), clamp(overlayMode, 0.0, 1.0));
    vec4 base = vec4(min(col, vec3(a)), a);

    // ── the hour (SkyHours): wash of the hour's colours, a horizon glow, abyss smoke pooled
    // low; composited OVER the nebula (premultiplied) so it reads the same over a picture.
    // hourOn = 0 → zero layer (today's sky).
    vec4 night = vec4(0.0);
    if (hourOn > 0.001) {
        float on = clamp(hourOn, 0.0, 1.0);
        float v = uv.y;                                            // 0 top → 1 bottom
        vec3 washC = mix(hourTop.rgb, hourHorizon.rgb, smoothstep(0.0, 0.85, v));
        float washA = clamp(hourWash, 0.0, 1.0) * on;
        night = vec4(washC * washA, washA);
        // horizon glow — a band on the horizon line, rising faintly from below it
        float hz = (v - 0.62) / 0.10;
        float gl = exp(-hz * hz) + 0.35 * smoothstep(0.62, 0.95, v) * exp(-max(v - 0.62, 0.0) * 3.0);
        night.rgb += hourGlow.rgb * gl * hourGlowAmt * on * 0.55;
        // the abyss: smoke pooled at the bottom of the sky
        float sm = fbm(vec2(uv.x * 4.0 * ar.x / max(ar.y, 1e-3) + iTime * 0.04, v * 3.0 - iTime * 0.20));
        float pool = smoothstep(0.40, 1.0, v);
        float smoke = smoothstep(0.42, 0.82, sm * (0.5 + pool)) * pool * on * hourSmoke * 0.85;
        smoke = clamp(smoke, 0.0, 0.92);
        vec3 smokeC = mix(vec3(0.063, 0.024, 0.118), vec3(0.463, 0.196, 0.659), smoothstep(0.6, 0.95, sm) * 0.5);
        night = vec4(smokeC * smoke, smoke) + night * (1.0 - smoke);
    }
    vec4 outc = night + base * (1.0 - night.a);
    if (hourStars) {
        // stars + meteors ride above the wash (premultiplied add), calmer behind the disc
        vec3 sa = stc * mix(0.55, 1.0, smoothstep(0.18, 0.72, length(uv - 0.5))) * clamp(intensity, 0.0, 1.0);
        outc.rgb += sa;
        outc.a = min(1.0, outc.a + max(sa.r, max(sa.g, sa.b)));
    }
    fragColor = outc * (1.0 - 0.9 * clamp(hourDip, 0.0, 1.0)) * qt_Opacity;
}
