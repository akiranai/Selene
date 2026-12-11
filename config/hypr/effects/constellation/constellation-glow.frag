// Constellation — the stars the shards gather into, joined by faint lines. Premultiplied.
// SPDX-License-Identifier: GPL-3.0-or-later
layout(location = 0) out vec4 color;

float segDist(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void main() {
    if (hypr_blur_mask) { color = vec4(0.0); return; }   // light, not glass
    vec2 px = hypr_window_uv() * hypr_size;
    float g = fxGone();
    float shine = smoothstep(0.25, 0.7, g);
    float lines = smoothstep(0.45, 0.8, g);
    vec2 k0 = floor(px / starGrid());
    float star = 0.0, line = 0.0;
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            vec2 k = k0 + vec2(float(i), float(j));
            float live = starLive(k);
            if (live < 0.5) continue;
            vec2 s = starAt(k);
            float tw = 0.75 + 0.25 * sin(hypr_elapsed * 6.0 + fxH2(k) * 30.0);
            float r = length(px - s);
            star += (exp(-r * r / 6.0) * 1.6 + exp(-r / 14.0) * 0.35) * tw
                  + exp(-abs(px.x - s.x) * 0.9) * exp(-abs(px.y - s.y) / 10.0) * 0.25 * tw
                  + exp(-abs(px.y - s.y) * 0.9) * exp(-abs(px.x - s.x) / 10.0) * 0.25 * tw;
            if (fxH2(k + 0.3) < 0.55 && starLive(k + vec2(1.0, 0.0)) > 0.5)
                line += exp(-pow(segDist(px, s, starAt(k + vec2(1.0, 0.0))), 2.0) / 1.2);
            if (fxH2(k + 0.7) < 0.55 && starLive(k + vec2(0.0, 1.0)) > 0.5)
                line += exp(-pow(segDist(px, s, starAt(k + vec2(0.0, 1.0))), 2.0) / 1.2);
        }
    star *= shine; line = min(line, 1.0) * lines * 0.35;
    vec3 col = uStarlight * star + mix(uCyan, uAstral, 0.3) * line;
    float a = clamp(star * 0.7 + line * 0.6, 0.0, 1.0);
    color = vec4(col, a) * fxEnds() * fxInTarget(px);
}
