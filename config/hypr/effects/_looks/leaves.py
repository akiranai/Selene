# leaves: read by ../gen-effects.py
AUT='''
vec3 autumn(float k) { vec3 deep = uWarm * vec3(0.56, 0.15, 0.15), amber = uWarm * vec3(0.98, 0.47, 0.19), gd = uWarm * vec3(1.0, 0.86, 0.52); return k < 0.5 ? mix(deep, amber, k * 2.0) : mix(amber, gd, k * 2.0 - 1.0); }
'''
MAT=MIST+AUT+'''
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { float n = fxNoise(from / U() * 7.0) * 0.6 + fxNoise(from / U() * 24.0) * 0.4, lum = dot(w.rgb, vec3(0.3, 0.55, 0.15)); w.rgb = mix(w.rgb, autumn(n) * (0.35 + 0.9 * lum) * w.a, smoothstep(0.15, 0.9, near) * 0.85); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) { return mist(px, from, d, g, t, on, autumn(0.42) * 0.8, mix(uWarm, autumn(0.85), 0.5), GLOW, 0.07); }
'''
LEAF='uniform sampler2D leafTex;\n'+AUT+'''vec4 view(vec2 u, float n) { return texture(leafTex, vec2((n + clamp(u.x, 0.012, 0.988)) * 0.25, clamp(u.y, 0.012, 0.988))); }
void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float n = floor(vH.x * 3.999), far = 0.07 * smoothstep(0.35, 1.0, vHow.y); vec2 u = vAt * 0.5 + 0.5; vec4 h = view(u, n); if (far > 0.0) { h = h * 0.3; for (int i = 0; i < 6; i++) h += view(u + fxRot(float(i) * 1.047) * vec2(far, 0.0), n) * 0.117; } if (h.a < 0.01) discard;
    float t = h.r / h.a, red = h.g / h.a, vein = h.b / h.a, day = 0.42 + 0.34 * vH.w + 0.80 * vHow.w; vec3 c = autumn(fxSat(1.02 - 0.55 * red - 0.62 * vH.y + 0.30 * t)) * (0.44 + 0.74 * t) + uWarm * vein * 0.30; c *= (0.62 + 0.52 * vHow.z) * mix(0.60, 1.10, fxSat(day));
    color = min(vec4(mix(vOwn.rgb * (0.70 + 0.45 * t), c, smoothstep(0.02, 0.24, vHow.x)), 1.0), vec4(1.0)) * h.a * vOwn.a * (1.0 - 5.0 * far);
}'''
PT={'leafTex':'leaves.png'}

# Ring of leaves: maple, ginkgo and beech leaves circle round the window.
look('leaves-ring',[.24,.32,.24,.32],[('window',window(MAT,PULL='0.10',GLOW='0.70')),pieces(LEAF,2200,TILE='27.0',LIFE='0.48',BIG='2.4',GROW='0.78',KEEP='0.55',ROLL='7.0',FLIP='0.85',WAVE='11.0')],move=0,define=dict(LAG='0.60',TURN='2.4',ROUGH='0.11',FREE='0.6',SHUT='0.80'),pictures=PT)

# Gust: one long gust takes the window away leaf by leaf.
look('leaves-gust',[.38,.34,.38,.44],[('window',window(MAT,PULL='0.052',SOFT='0.004',GLOW='0.45')),pieces(LEAF,2200,TILE='27.0',LIFE='0.54',BIG='3.4',GROW='0.80',KEEP='0.50',ROLL='8.0',FLIP='0.90',WAVE='12.0')],move=2,define=dict(ROUGH='0.22',SHUT='0.66',GO='1.25',FALL='0.34'),pictures=PT)
