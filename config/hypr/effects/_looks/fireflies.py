# fireflies: read by ../gen-effects.py
LAMP='''
vec3 lamp(vec4 h) { return mix(uWarm, mix(uWarm, uGlowLow, 0.50), step(0.78, h.x)) * mix(vec3(1.0, 0.70, 0.32), vec3(1.0, 0.92, 0.66), 0.2 + 0.7 * h.y); }
'''
MAT=MIST+LAMP+'''
vec4 lit(vec4 w, vec2 px, vec2 from, float d, float near, float g, float t) { float lum = dot(w.rgb, vec3(0.3, 0.55, 0.15)), n = fxNoise(from / U() * 9.0 + t * 0.3); vec3 dusk = mix(uSky, uLow, 0.6 * lum) * w.a * 0.8 + w.rgb * 0.28; w.rgb = mix(w.rgb, dusk, 0.80 * smoothstep(0.0, 0.30, g)); w.rgb += lamp(vec4(0.0, n, 0.0, 0.0)) * w.a * (0.62 * pow(near, 2.4) * (0.45 + 0.8 * n) + 0.16 * near) * (0.35 + lum); return w; }
vec4 air(vec2 px, vec2 from, float d, float g, float t, float on) { return mist(px, from, d, g, t, on, uWarm * vec3(0.55, 0.36, 0.20), uWarm * vec3(1.0, 0.80, 0.46), GLOW, 0.075); }
'''
FLY=LAMP+'''void main() { if (hypr_blur_mask) { color = vec4(0.0); return; } float r = length(vAt), end_ = 1.0 - smoothstep(0.72, 1.0, r), blink = 0.40 + 0.60 * pow(0.5 + 0.5 * sin(hypr_elapsed * (4.0 + 5.0 * vH.w) + vH.x * 60.0), 1.5); vec3 k = lamp(vH);
    vec3 c = k * (0.95 * exp(-r * r * 110.0) + 0.42 * exp(-r * r * 20.0) + 0.17 * exp(-r * 4.0)) + mix(k, vec3(1.0), 0.75) * exp(-r * r * 700.0) * 1.4; color = fxLight(min(c * vOwn.a * end_ * blink * SHINE, vec3(1.0))); }'''
WIRE=LAMP+'''void main() { if (hypr_blur_mask) { color = vec4(0.0); return; } float y = abs(vAt.y), a = pow(1.0 - vAt.x, 1.5); color = fxLight(lamp(vH) * (exp(-y * y * 30.0) * 0.95 + exp(-y * 3.4) * 0.22 * smoothstep(1.0, 0.7, y)) * a * vOwn.a * (0.55 + 0.6 * vH.z)); }'''
fly=lambda n,shine='1.0',**k:pieces('#define SHINE '+shine+'\n'+FLY,n,**k)

# Circle of light: fireflies draw circles of light, as if somebody wrote with a lamp.
look('fireflies-circle',[.24,.34,.24,.34],[('window',window(MAT,PULL='0.08',GLOW='0.55')),trails(WIRE,230,18,TTILE='68.0',TLIFE='0.62',TLEN='0.62',TWIDE='0.0085'),fly(330,'1.0',TILE='56.0',LIFE='0.62',BIG='1.6',GROW='0.95',KEEP='0.8')],move=0,define=dict(LAG='0.62',TURN='3.6',ROUGH='0.10',FREE='0.9',SHUT='0.76'))

# Two strands: their lights rise in two strands that wind round each other.
look('fireflies-strands',[.22,.50,.22,.22],[('window',window(MAT,PULL='0.07',SOFT='0.010',GLOW='0.45')),trails(WIRE,300,18,TTILE='60.0',TLIFE='0.70',TLEN='0.42',TWIDE='0.0080'),fly(420,'1.0',TILE='50.0',LIFE='0.70',BIG='1.2',GROW='0.86',KEEP='0.85')],move=1,define=dict(TURN='1.9',ROUGH='0.15',SHUT='0.52',RISE='1.25',HELIX='6.4'))
