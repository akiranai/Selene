// SPDX-License-Identifier: GPL-3.0-or-later
#define MOVE 0
#define ROUGH 0.030
#define SHUT 0.80
float fxSq(float x) { return x * x; }
vec2 fxSq(vec2 x) { return x * x; }
// moves.glsl : how an effect goes over the window. MOVE 0 portal (closes from the edges to the middle), 1 whirl, 2 wind.
// edge(px, g) = how far a place lies outside of what is left of the window, in px (> 0: gone). path() = where a piece is that left it.
// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SHUT
#define SHUT 0.86
#endif
#ifndef ROUGH
#define ROUGH 0.12
#endif
#ifndef TURN
#define TURN 1.2
#endif
#ifndef LAG
#define LAG 0.5
#endif
#ifndef FREE
#define FREE 0.0
#endif
#ifndef GO
#define GO 1.5
#endif
#ifndef FALL
#define FALL 0.0
#endif
#ifndef RISE
#define RISE 0.75
#endif
float U() { return min(hypr_size.x, hypr_size.y); }
float spin() { return fxSign(3.0); }
vec2 heart() { return hypr_size * (0.5 + (vec2(fxDice(1.0), fxDice(2.0)) - 0.5) * vec2(0.26, 0.20)); }
float reach() { vec2 h = heart(); return length(max(h, hypr_size - h)); }
vec2 wind() { float a = (fxDice(5.0) - 0.62) * 0.9; return vec2(fxSign(6.0) * cos(a), sin(a)); }
float rag(vec2 px) { return fxFbm(px / U() * 3.2 + hypr_seed.xy * 17.0) - 0.5; }
#if MOVE == 0
vec2 ringSize(float g) { float k = 1.0 - pow(fxSat(g / SHUT), 1.45); return max(mix(vec2(U() * 0.62), hypr_size * 0.545, smoothstep(0.25, 1.0, k)) * k, vec2(0.01)); }
vec2 ringHeart(float g) { return mix(hypr_size * 0.5, heart(), smoothstep(0.0, 0.75, g)); }
float edge(vec2 px, float g) { vec2 h = ringSize(g), q = abs(px - ringHeart(g)) / h + 1e-4; float n = mix(2.0, 8.0, smoothstep(0.55, 1.0, h.x / (hypr_size.x * 0.545))); return (pow(pow(q.x, n) + pow(q.y, n), 1.0 / n) - 1.0) * min(h.x, h.y); }
#elif MOVE == 1
float edge(vec2 px, float g) { vec2 c = px - heart(); float r = length(c) / reach(), an = atan(c.y, c.x) * spin(), arm = cos(an * 2.0 + 4.5 * log(r + 0.12) - 4.5 * g + 6.28 * fxDice(7.0)); return (r + 0.14 * arm * smoothstep(0.0, 0.25, r) - mix(1.18, -0.12, pow(fxSat(g / SHUT), 1.15))) * reach(); }
#else
float edge(vec2 px, float g) { vec2 d = wind(), c = px - hypr_size * 0.5; float L = dot(abs(d), hypr_size) * 0.5, q = dot(c, d) / L, v = dot(c, vec2(-d.y, d.x)) / U(); return (q + 0.20 * sin(v * 3.4 + 6.28 * fxDice(8.0)) + 0.07 * sin(v * 9.0 + 3.0) - mix(1.30, -1.30, fxSat(g / SHUT))) * L; }
#endif
float whenGone(vec2 px) { float a = 0.0, b = SHUT, n = rag(px) * ROUGH * U(); for (int i = 0; i < 7; i++) { float m = (a + b) * 0.5; if (edge(px, m) + n > 0.0) b = m; else a = m; } return (a + b) * 0.5; }
// a = age 0..1, h = four chances of the piece, z = how near it is (0 middle, > 0 towards us)
vec2 path(vec2 home, vec4 h, float w, float g, float a, out float z) {
    float u = U(); z = (h.z - 0.45) * a;
#if MOVE == 0
    vec2 q = (home - ringHeart(w)) / ringSize(w); float l = length(q), an = atan(q.y, q.x) + spin() * TURN * a * (0.5 + h.x), out_ = 1.0 + LAG * a * h.y * h.y, open_ = smoothstep(SHUT - 0.10, 1.0, g);
    vec2 dir = vec2(cos(an), sin(an)); return ringHeart(g) + dir * (l * ringSize(g) * out_ + u * (0.02 + 0.11 * h.y * h.y + 0.02 * sin(a * 9.0 + h.w * 6.28)) * smoothstep(0.0, 0.3, a) + u * FREE * open_ * (0.25 + h.w));
#elif MOVE == 1
    vec2 c = home - heart(); float r0 = length(c), an = atan(c.y, c.x);
  #ifdef FLAT
    float fall = a * a * (1.6 - 0.6 * a), th = an + spin() * (0.30 * a * a + TURN * 2.4 * fall / (r0 / reach() + 0.45)); return heart() + vec2(cos(th), sin(th)) * r0 * (1.0 - 0.97 * fall);
  #else
    float e = fxEase(fxSat(a * 1.7)), th = an + spin() * TURN * (2.2 * a + 2.6 * a * a), up = a * (0.45 + 0.75 * h.x), R = u * (0.035 + 0.52 * up * up + 0.10 * up) * (0.70 + 0.6 * h.y); vec2 foot = heart() + vec2(0.07 * u * sin(up * 4.2 + 3.0 * g + 6.28 * fxDice(9.0)), u * 0.40);
  #ifdef HELIX
    th = step(0.5, fract(h.y * 7.0)) * 3.14159 + spin() * (up * HELIX + 2.6 * g) + (h.w - 0.5) * 0.55; R = u * (0.27 - 0.07 * up) * (0.92 + 0.16 * h.w); foot = heart() + vec2(0.03 * u * sin(up * 3.0 + 2.0 * g), u * 0.42);   // two strands wind round each other
  #endif
    vec3 P = vec3(cos(th), 0.22 * sin(th), sin(th)) * R; z = mix(z, P.z / u * 1.6, e); return mix(home + vec2(-sin(an), cos(an)) * spin() * r0 * 0.7 * a, foot + P.xy - vec2(0.0, up * RISE * u), e);
  #endif
#else
    vec2 d = wind(), n = vec2(-d.y, d.x); float far = a * a * (0.45 + 0.9 * h.x) + 0.08 * a; vec2 p = home + d * u * GO * far;
    p += n * u * (0.13 * sin(a * 4.6 + dot(home, n) / u * 2.6 + 6.28 * fxDice(9.0)) * a + (h.y - 0.5) * 0.26 * a) + fxFlow(p / u * 2.3 - d * hypr_elapsed * 0.5 + hypr_seed.xy * 5.0) * u * 0.15 * a; p.y += u * FALL * a * a;
  #ifdef VANISH
    vec2 end = hypr_size * 0.5 + vec2(d.x * 0.78, -0.60) * u + (h.xy - 0.5) * u * 0.10; float in_ = a * a * (1.7 - 0.7 * a); p = mix(p, end + n * u * 0.10 * sin(a * 7.0 + 6.28 * fxDice(9.0)) * (1.0 - a), in_); z -= 2.3 * in_;
  #endif
    return p;
#endif
}

#define FLATNESS 0.27
#define TILT ((fxDice(17.0) - 0.5) * 0.75)
