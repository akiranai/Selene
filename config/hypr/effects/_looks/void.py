# void: read by ../gen-effects.py
SMOKE='''
vec3 violet(float k, float n) { return mix(mix(uAstral * 0.50, uAstral * 1.32 + uMid * 0.18, k), uMagenta * 1.15, smoothstep(0.50, 0.80, n) * 0.45); }
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { w.rgb = mix(w.rgb, w.rgb * 0.62 + uAstral * 0.40 * w.a, near * 0.85); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) {
    float u = U(), x = d / u, end = (1.0 - smoothstep(SHUT, 1.0, g)) * HOLD; vec2 mid = MID, c = (px - mid) / u, r = fxRot(-spin() * (t * 1.1 + 0.8 * g)) * c; float an = atan(c.y, c.x);
    vec2 fold = vec2(fxFbm(r * 2.6 + 3.1 + t * 0.5), fxFbm(r * 2.6 + 8.3 - t * 0.4)) - 0.5; float n1 = fxFbm(r * 3.2 + fold * 1.9 + hypr_seed.xy * 5.0), n2 = fxFbm(r * 7.5 + fold * 2.6 - t * 0.7), width = 0.055 + 0.105 * smoothstep(0.0, 0.35, g);
    float env = exp(-pow(x / (x > 0.0 ? width * 1.25 : width * 0.55), 2.0)), dens = smoothstep(0.30, 0.74, n1 * 0.72 + n2 * 0.38), smoke = fxSat(env * (0.16 + 1.25 * dens)) * on * end;
    vec4 o = vec4(violet(dens, n2), 1.0) * smoke * 0.95;
    float bend = x + 0.022 + 0.10 * (n1 - 0.5) + 0.05 * (n2 - 0.5), arc = smoothstep(0.44, 0.66, fxFbm(vec2(cos(an), sin(an)) * 1.5 + vec2(t * 1.6, 9.0) + hypr_seed.zw * 9.0)); // bright arcs run along the inside
    o += fxLight(mix(uCyan, uLight, 0.75) * (exp(-abs(bend) * 105.0) * 1.05 + exp(-abs(bend) * 24.0) * 0.34) * arc * on * end + mix(uMagenta, uLight, 0.35) * exp(-abs(x) * 13.0) * 0.13 * on * end);
    float last = smoothstep(SHUT - 0.13, SHUT, g) * (1.0 - smoothstep(SHUT + 0.02, 1.0, g)); return o + fxLight(mix(uLight, vec3(1.0), 0.5) * (fxStar(px - mid, u * (0.03 + 0.06 * last)) + 0.5 * exp(-length(c) * 16.0)) * last);
}
'''
STAR='''void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }
    float s = fxStar(vAt * 1.5, 0.62) * smoothstep(1.0, 0.7, length(vAt)), blink = 0.55 + 0.45 * sin(hypr_elapsed * (9.0 + 14.0 * vH.y) + vH.x * 60.0);
    color = fxLight(mix(uLight, vH.w < 0.4 ? uCyan : uMagenta + 0.25, 0.45 * vH.z) * s * blink * vOwn.a * 1.15);
}'''

# Portal: violet smoke closes round the window from all sides, light runs along its inner edge, the last bit goes out as a star.
look('void',[.20,.26,.20,.26],[('window',window(SMOKE,PULL='0.16',MID='ringHeart(g)',HOLD='1.0')),pieces(STAR,700,TILE='38.0',LIFE='0.40',BIG='1.9',GROW='0.30',KEEP='0.5')],move=0,define=dict(LAG='0.35',TURN='1.6',ROUGH='0.17'))
