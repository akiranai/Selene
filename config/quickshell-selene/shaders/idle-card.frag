#version 440
// idle-card.frag - a window turns into a card of Super+Tab on its way. Blue fire runs round it and burns its sides away until it fits the glass; at the
// same time the crystal grows out of its upper and lower edge up to the points. `card` is the finished card, drawn by the parts of Super+Tab.
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D card;
layout(binding = 2) uniform sampler2D win;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix; float qt_Opacity; float high; vec4 spot; vec4 turn; vec2 org; vec2 span;
    float hh; float go; float seed; float time; float px; float power; vec4 box;
    vec4  deep; vec4 glow; vec4 hot; vec4 glass; vec4 haze;
};
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 17.0; a *= 0.5; } return v / 0.94; }
float hexa(vec2 p) { p = abs(p); vec2 n = normalize(vec2(hh * 0.32, 0.5)); return max(p.x - 0.5, dot(p - vec2(0.0, hh), n)); }      // as card-fire.frag
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void main() {
    vec2 p = uv * span - org; float d = hexa(p); vec4 c = texture(card, uv), o = c;
    if (go < 1.0) {
        vec2 q = p - vec2(0.0, box.z); float dw = rbox(q, box.xy, box.w), in_ = smoothstep(px, -px, dw), inHex = smoothstep(0.008, -0.008, d);
        vec4 pic = texture(win, clamp(q / (2.0 * box.xy) + 0.5, 0.001, 0.999)); pic = vec4(pic.rgb + (1.0 - pic.a) * glass.rgb, 1.0);
        float n = fbm(p * 2.6 + seed * 7.0 + vec2(0.0, time * 0.25)) - 0.5, f = vn(p * 21.0 + seed * 3.0 + vec2(0.0, time * 1.6)) - 0.5;
        // the fire closes in from outside
        float C = smoothstep(0.10, 0.70, go), most = hexa(vec2(box.x, abs(box.z) + box.y)) + 0.10, line = mix(max(most, 0.45), 0.0, C), wild = smoothstep(0.0, 0.22, line);
        float cut = d - line + (n * 0.42 + f * 0.05) * wild, keep = smoothstep(px * 1.5, -px * 1.5, cut);
        // the crystal grows from the window's edge outwards
        float G = smoothstep(0.22, 0.84, go), out_ = max(dw, 0.0), far = hh + abs(box.z) - box.y + 0.12, grow = out_ - G * max(far, 0.3) + (n * 0.34 + f * 0.05) * (1.0 - G) - 0.02 * step(0.001, G);
        float grown = smoothstep(px * 1.5, -px * 1.5, grow) * smoothstep(0.20, 0.28, go), open_ = smoothstep(0.66, 1.0, go);
        vec4 cr = c * mix(open_, grown, inHex);
        float own = smoothstep(0.62, 0.92, go), k = in_ * keep * (1.0 - own); o = pic * k + cr * (1.0 - k);
        // light where it burns: round the window at first, along the line that closes in, along the crystal's edge
        float lit = smoothstep(0.0, 0.10, go), rim = exp(-abs(dw) * 34.0) * lit * smoothstep(0.42, 0.20, go), halo = exp(-max(dw, 0.0) * 9.0) * step(0.0, dw) * lit * smoothstep(0.62, 0.30, go) * (0.5 + 0.8 * vn(p * 7.0 + vec2(0.0, time * 2.4)));
        float burn = in_ * smoothstep(0.98, 0.80, C) * lit, b1 = exp(-abs(cut) * 30.0) * burn, heat = exp(-max(-cut, 0.0) * 7.0) * step(cut, 0.0) * burn * 0.55, ash = exp(-max(cut, 0.0) * 11.0) * step(0.0, cut) * burn * step(0.52, h1(floor(p * 58.0 + vec2(0.0, time * 2.0)) + seed)) * 0.8;
        float b2 = exp(-abs(grow) * 26.0) * inHex * (1.0 - in_ * (1.0 - own)) * smoothstep(0.24, 0.32, go) * smoothstep(0.99, 0.84, G);
        float s = clamp(rim * 0.9 + b1 + b2, 0.0, 1.0), soft = clamp(halo * 0.42 + heat + ash * 0.7, 0.0, 1.0);
        vec3 l = glow.rgb * soft + mix(glow.rgb, hot.rgb, 0.78) * s; o.rgb = o.rgb * (1.0 - 0.55 * s) + l; o.a = max(o.a, clamp(s + soft * 0.75, 0.0, 1.0));
    }
    o.rgb += glow.rgb * o.a * power * 0.30;
    o.rgb = mix(o.rgb, haze.rgb * o.a * 0.42, turn.w * 0.50);      // far away: the night lies between
    fragColor = o * qt_Opacity;
}
