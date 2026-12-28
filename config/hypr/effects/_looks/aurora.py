# aurora: read by ../gen-effects.py
RAYS='''
vec3 polar(float k) { return mix(mix(uGlowLow, uAurora, 0.45) * 1.25, mix(uGlowHigh, uMagenta, 0.35) * 1.15, fxSat(k)); }
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, polar(fxNoise(from / U() * 4.0)) * w.a, smoothstep(0.30, 1.0, near) * 0.70); return w; }
'''
CROWN=RAYS+'''
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), x = d / u, end = 1.0 - smoothstep(SHUT + 0.02, 1.0, g); vec2 c = (px - ringHeart(g)) / u, e = c / max(length(c), 1e-3), q = fxRot(spin() * (t * 0.45 + x * 0.35)) * e;
    float fold = fxSat((fxFbm(q * 1.5 + hypr_seed.xy * 9.0 + t * 0.35) - 0.25) * 1.9), ray = 0.75 * pow(fxNoise(q * 12.0 + fold * 3.0 + 7.0), 1.7) + 0.45 * fxNoise(q * 41.0 + fold * 6.0 + t * 0.7), tall = (0.05 + 0.50 * fold * (0.25 + 1.0 * ray)) * smoothstep(0.02, 0.30, g), up = x / tall;
    float curtain = smoothstep(-0.012, 0.02, x) * exp(-max(up, 0.0) * 1.9) * (0.10 + 1.15 * ray) * (0.35 + 0.75 * fold), hem = exp(-abs(x - 0.004 - 0.02 * (fold - 0.5)) * 120.0) * (0.15 + 1.0 * ray) * (0.25 + 0.8 * fold), in_ = exp(-pow(min(x, 0.0) / 0.05, 2.0)) * step(x, 0.0);
    vec3 k = polar(up * 0.85 + 0.35 * (fold - 0.5) - 0.05); vec4 o = vec4(k * 0.55, 1.0) * curtain * 0.30 + fxLight(k * (curtain * 0.72 + in_ * 0.16) + mix(uAurora, uLight, 0.45) * hem * 0.60);
    return o * on * end + fxLight(mix(uAurora, uLight, 0.6) * exp(-length(c) * 17.0) * smoothstep(SHUT - 0.15, SHUT, g) * end * 0.7);
}
'''
SPARK='''void main() { if (hypr_blur_mask) { color = vec4(0.0); return; }
    color = fxLight(mix(vH.y < 0.6 ? mix(uGlowLow, uAurora, 0.5) * 1.2 : uGlowHigh * 1.4, uLight, 0.55) * fxStar(vAt * 1.5, 0.60) * smoothstep(1.0, 0.7, length(vAt)) * (0.5 + 0.5 * sin(hypr_elapsed * (9.0 + 12.0 * vH.y) + vH.x * 60.0)) * vOwn.a); }'''

# Crown: rays of northern light stand round the window like a crown.
look('aurora-crown',[.26,.40,.26,.40],[('window',window(CROWN,PULL='0.10',SOFT='0.008')),pieces(SPARK,700,TILE='38.0',LIFE='0.42',BIG='1.6',GROW='0.24',KEEP='0.6')],move=0,define=dict(LAG='0.6',TURN='0.9',ROUGH='0.09',SHUT='0.80'))
SWEEP=RAYS+'''
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), end = 1.0 - smoothstep(0.80, 1.0, g); vec4 o = vec4(0.0); vec2 w = wind(); float vis = smoothstep(0.0, 0.10, g) * end;
    for (int i = 0; i < 5; i++) {                                                                  // five folds, one behind the other, each a little later
        float n = float(i), lag = n * 0.075 + 0.012, gi = g - lag; if (gi <= 0.0) continue; float x = px.x / u, sway = 0.085 * sin(x * (4.2 + n) + t * (2.6 - 0.3 * n) + n * 2.1 + 6.28 * fxDice(n + 20.0)) + 0.035 * sin(x * 11.0 - t * 3.2 + n);
        float k = fxSat(gi / 0.62), front = mix(1.22, -0.30, k), base = (hypr_size.y / u) * (front + 0.0) + sway + (w.x * (px.x / hypr_size.x - 0.5)) * 0.55, y = base - px.y / u;     // the hem climbs, slanted by the wind
        float ray = fxNoise(vec2(x * 24.0 + sway * 40.0 + n * 9.0, t * 1.4 + n)) * 0.55 + fxNoise(vec2(x * 70.0 + sway * 90.0, t * 2.0)) * 0.45, tall = (0.16 + 0.42 * fxFbm(vec2(x * 1.7 + n * 5.0, t * 0.5))) * (0.65 + 0.7 * ray), up = y / tall;
        float body = smoothstep(-0.004, 0.012, y) * exp(-max(up, 0.0) * 2.2) * (0.25 + 1.15 * ray), hem = exp(-abs(y - 0.006) * 95.0) * (0.45 + 0.8 * ray), side_ = smoothstep(-0.16, 0.05, px.x / hypr_size.x) * smoothstep(1.16, 0.95, px.x / hypr_size.x), fade = (1.0 - 0.14 * n) * side_ * smoothstep(0.0, 0.10, gi) * (1.0 - smoothstep(0.55, 0.80, gi));
        o += fxLight((polar(up * 0.8 + 0.12 * n - 0.1) * body * 0.80 + mix(uAurora, uLight, 0.6) * hem * 0.60) * fade);
    }
    return o * vis;
}
'''

# Wave: a curtain of light goes over the window like a wave.
look('aurora-wave',[.16,.46,.16,.16],[('window',window(SWEEP,PULL='0.050',SOFT='0.060').replace('d = edge(px, g) + rag(px) * ROUGH * u * on','d = -((mix(1.22, -0.30, fxSat((g - 0.012) / 0.62)) + wind().x * (px.x / hypr_size.x - 0.5) * 0.55 * u / hypr_size.y) * hypr_size.y - px.y + (0.085 * sin(px.x / u * 4.2 + t * 2.6 + 6.28 * fxDice(20.0)) + 0.035 * sin(px.x / u * 11.0 - t * 3.2)) * u)')),pieces(SPARK,500,TILE='44.0',LIFE='0.40',BIG='1.6',GROW='0.22',KEEP='0.6')],move=2,define=dict(ROUGH='0.10',SHUT='0.70',GO='0.4',FALL='-0.30'))
