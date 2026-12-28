#version 440
// wallpaper-change.frag - three ways for a new wallpaper to come in over the old one (Moonrise.qml):
// kind 0 aurora: a curtain of light falls and leaves the new picture; 1 stardust: it gathers in grains,
// each with a spark; 2 comet: a comet crosses and draws it behind its head. Not yet covered = transparent.
// Bake: see docs/MODULES/shaders.md
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float p;            // 0..1
    float aspect;       // width / height
    float px;           // one pixel, in heights
    float kind;
    vec4  glow;
    vec4  glow2;
};
float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
float hash(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
float noise(vec2 v) {
    vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void main() {
    vec2 uv = qt_TexCoord0, q = vec2(uv.x * aspect, uv.y);
    vec3 pic = texture(source, uv).rgb;
    float inside = 0.0, shine = 0.0; vec3 tint = glow.rgb;
    float calm = 1.0 - ease((p - 0.86) / 0.14), wake = ease(p / 0.08);
    if (kind < 0.5) {
        float hem = mix(-0.22, 1.30, ease(p)) + 0.10 * (noise(vec2(q.x * 1.7, p * 2.2)) - 0.5) + 0.05 * (noise(vec2(q.x * 5.0 + 7.0, p * 3.0)) - 0.5);
        float d = hem - uv.y;                                   // above the hem: positive
        inside = smoothstep(0.0, 0.07, d);
        float folds = 0.35 + 0.65 * noise(vec2(q.x * 26.0 + 3.0 * noise(vec2(q.x * 3.0, p * 4.0)), p * 2.0));
        shine = (d > 0.0 ? exp(-d / 0.17) : exp(d / 0.012)) * folds;
        tint = mix(glow2.rgb, glow.rgb, clamp(d / 0.30, 0.0, 1.0));
    } else if (kind < 1.5) {
        // round grains, each growing from its own centre over its neighbours until they close
        const float fine = 78.0;
        vec2 cell = q * fine, home = floor(cell); float soft = fine * px * 1.5;
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
            vec2 id = home + vec2(x, y), at = id + 0.5 + 0.9 * (vec2(hash(id + 3.1), hash(id + 8.7)) - 0.5);
            float r = length(cell - at);
            float t = p * 1.42 - 0.80 * noise(at / fine * 2.2 + 4.0) - 0.36 * hash(id) - 0.02;
            float wide = min(t * 5.5, 1.45);
            inside = max(inside, 1.0 - smoothstep(wide - soft - 0.05, wide + soft, r));
            float lit = smoothstep(-0.06, 0.02, t) * (1.0 - smoothstep(0.02, 0.28, t)) * step(0.55, hash(id + 1.7));
            shine += (exp(-r * r * 70.0) * 1.5 + exp(-r * r * 10.0) * 0.30) * lit;
        }
        tint = mix(glow.rgb, glow2.rgb, noise(q * 9.0));
    } else {
        vec2 dir = normalize(vec2(1.0, 0.42)), nor = vec2(-dir.y, dir.x);
        float len = dot(vec2(aspect, 1.0), dir), along = dot(q, dir), across = dot(q - vec2(aspect, 1.0) * 0.5, nor);
        float head = mix(-0.25, len + 1.15, ease(p * 0.92 + 0.04 * p));
        float d = head - along - 1.9 * across * across;         // the wake opens like a bow wave
        inside = smoothstep(0.0, 0.05, d);
        float core = exp(-(pow(head - along, 2.0) + across * across) / 0.0016);
        float tail = d > 0.0 ? exp(-d / 0.30) * exp(-across * across / (0.004 + 0.05 * d)) : 0.0;
        float edge = exp(-abs(d) / 0.010) * 0.55;
        shine = core * 1.6 + tail * 0.8 + edge;
        tint = mix(glow2.rgb, vec3(1.0), clamp(core, 0.0, 1.0) * 0.8);
    }
    inside = max(inside * wake, ease((p - 0.94) / 0.06));       // whatever is left arrives at the end
    shine *= calm * wake;
    vec3 rgb = pic * inside + tint * shine * 0.85;
    float a = clamp(inside + shine * 0.85 * (1.0 - inside), 0.0, 1.0);
    fragColor = vec4(min(rgb, vec3(a)), a) * qt_Opacity;
}
