# butterflies: read by ../gen-effects.py
MAT=MIST+'''
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, mix(uGlowLow, uGlowHigh, fxNoise(from / U() * 6.0)) * 1.1 * w.a, smoothstep(0.35, 1.0, near) * 0.70); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) { float h = fxNoise(px / U() * 2.4 + t * 0.4); return mist(px, from, d, g, t, on, mix(uGlowHigh * 0.8, uGlowLow * 0.9, h), mix(uCyan, mix(uLight, uMagenta, 0.3), h), GLOW, 0.09); }
'''
COL='''vec3 wing(vec4 h, float hue, float face) { float tone = h.r / h.a, k = h.g / h.a, line = h.b / h.a; vec3 c = mix(uGlowLow * 1.25, mix(uGlowHigh * 1.25, vec3(1.0, 0.72, 0.95), 0.30), fxSat(k * 1.1 - 0.05 + hue)) * (0.45 + 0.85 * tone) * face; return c + mix(uCyan, uLight, 0.65) * line * 0.85; }
'''
FLY='uniform sampler2D wingTex;\n'+COL+'''void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float beat = 0.5 + 0.5 * sin(hypr_elapsed * (26.0 + 16.0 * vH.w) + vH.x * 40.0), open_ = mix(0.14, 1.0, beat), glow = exp(-length(vAt) * 3.0); vec2 q = vec2(abs(vAt.x) / open_, vAt.y) * 1.25; vec4 c = vec4(0.0);
    if (q.x < 1.0 && abs(q.y) < 1.0) { vec4 h = texture(wingTex, vec2((step(0.5, vH.y) + clamp(q.x, 0.01, 0.99)) * 0.5, q.y * 0.5 + 0.5)); if (h.a > 0.01) { vec3 k = mix(vOwn.rgb, wing(h, 0.7 * (vH.z - 0.4), 0.70 + 0.45 * beat), smoothstep(0.0, 0.16, vHow.x)); c = vec4(k * (0.72 + 0.5 * vHow.w), 1.0) * h.a; } }
    color = min(c * 0.96 + fxLight(mix(uGlowLow, uGlowHigh, vH.z) * glow * 0.26 * (1.0 - c.a)), vec4(1.0)) * vOwn.a;
}'''
LINE='''void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    float soft = pow(1.0 - abs(vAt.y), 2.0) * pow(1.0 - vAt.x, 1.4); color = fxLight(mix(mix(uGlowLow, uGlowHigh, vH.z), uLight, 0.45 * (1.0 - vAt.x)) * soft * vOwn.a * 0.85); }'''
DUST='''void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    color = fxLight(mix(vH.y < 0.5 ? uGlowLow * 1.2 : uGlowHigh * 1.4, uLight, 0.55) * fxStar(vAt * 1.5, 0.60) * smoothstep(1.0, 0.7, length(vAt)) * (0.5 + 0.5 * sin(hypr_elapsed * (9.0 + 12.0 * vH.y) + vH.x * 60.0)) * vOwn.a); }'''
PT={'wingTex':'wings.png'}

# Round dance: they circle round the window as it closes.
look('butterflies-dance',[.26,.36,.26,.36],[('window',window(MAT,PULL='0.10',GLOW='0.70')),trails(LINE,300,12,TTILE='58.0',TLIFE='0.55',TLEN='0.34',TWIDE='0.0062'),pieces(DUST,1300,TILE='30.0',LIFE='0.34',BIG='1.4',GROW='0.30',KEEP='0.6'),pieces(FLY,330,TILE='56.0',LIFE='0.60',BIG='1.5',GROW='0.62',HEAD='1')],move=0,define=dict(LAG='0.45',TURN='2.6',ROUGH='0.11',FREE='1.1',SHUT='0.74'),pictures=PT)

# Spiral: they wind up in a spiral and carry the window with them.
look('butterflies-spiral',[.22,.48,.22,.22],[('window',window(MAT,PULL='0.07',SOFT='0.008',GLOW='0.55')),trails(LINE,300,12,TTILE='58.0',TLIFE='0.62',TLEN='0.30',TWIDE='0.0060'),pieces(DUST,1300,TILE='30.0',LIFE='0.40',BIG='1.4',GROW='0.28',KEEP='0.6'),pieces(FLY,330,TILE='56.0',LIFE='0.66',BIG='1.2',GROW='0.56',HEAD='1')],move=1,define=dict(TURN='1.7',ROUGH='0.15',SHUT='0.56',RISE='1.35',HELIX='5.2'),pictures=PT)

# Migration: the wind takes them, one great swarm.
look('butterflies-flight',[.34,.52,.34,.22],[('window',window(MAT,PULL='0.040',SOFT='0.008',GLOW='0.60')),trails(LINE,300,12,TTILE='58.0',TLIFE='0.62',TLEN='0.26',TWIDE='0.0065'),pieces(DUST,1300,TILE='30.0',LIFE='0.40',BIG='1.4',GROW='0.30',KEEP='0.6'),pieces(FLY,420,TILE='50.0',LIFE='0.68',BIG='2.2',GROW='0.70',HEAD='1')],move=2,define=dict(ROUGH='0.20',SHUT='0.60',GO='0.8',VANISH='1'),pictures=PT)
