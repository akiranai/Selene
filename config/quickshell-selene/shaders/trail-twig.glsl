// trail-twig.glsl - what the main twig and the things on it have in common (trail-twig.*, trail-bloom.*): how it bends off the way of the pointer, how thick it gets, its wood, its frost.
// age: seconds times "quick". Asks for size, shade, middle, light, deep and pale in the uniform block
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float roam(float s, float row) { float i = floor(s), f = s - i; f = f * f * (3.0 - 2.0 * f); return mix(hh(vec2(i, row)), hh(vec2(i + 1.0, row)), f) - 0.5; }
float bend(float s, float age) { return (roam(s / 31.0, 3.0) * 12.0 * size + roam(s / 12.0, 9.0) * 3.4 * min(size, 1.0)) * smoothstep(0.0, 0.5, age); }
float thick(float s, float age) { return (0.62 + 1.70 * smoothstep(0.0, 1.05, age) * (1.0 + 0.7 * roam(s / 23.0, 17.0))) * size; }
float rough(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hh(i), hh(i + vec2(1.0, 0.0)), f.x), mix(hh(i + vec2(0.0, 1.0)), hh(i + vec2(1.0, 1.0)), f.x), f.y); }
vec3 wood(float t) { return mix(mix(shade.rgb * 0.85, mix(middle.rgb, shade.rgb, 0.52), smoothstep(0.10, 0.50, t)), mix(light.rgb, middle.rgb, 0.22), smoothstep(0.46, 0.95, t)); }
vec3 ice(float t, float a) { return mix(mix(middle.rgb, pale.rgb, 0.45), mix(mix(deep.rgb, pale.rgb, 0.66), mix(pale.rgb, vec3(1.0), 0.65), clamp(t, 0.0, 1.0)), smoothstep(0.15, 0.70, a)); }      // bluish where it gets thin, or nobody would see it on white
// frost along the edge that looks up: patches that spread until they meet, and needles standing on them. x: px towards that edge, w: half the thickness, s: px along it, up: how much it looks up, much: 0..1.6
vec4 rime(float x, float w, float s, float up, float age, float much) {
    float k = size * (0.6 + 0.4 * much), come = clamp((age - 0.55 - 1.0 * rough(vec2(s * 0.045, 3.0))) / 1.15, 0.0, 1.0) * smoothstep(0.05, 0.45, up) * min(much, 1.0); if (come < 0.004) return vec4(0.0);
    float y = x - w, h = come * k * (0.15 + 1.15 * rough(vec2(s * 0.34, 11.0))), low = w * come * (0.15 + 0.85 * rough(vec2(s * 0.19, 23.0))), a = clamp(0.5 + h - y, 0.0, 1.0) * smoothstep(-low - 0.6, -low * 0.4, y) * (0.55 + 0.45 * rough(vec2(s * 0.8, y * 0.7)));
    for (int n = 0; n < 2; n++) {                           // two rows of them, or they would stand like a comb
        float f = float(n), m = s / (k * (2.3 + 1.1 * f)) + 0.4 * f, i = floor(m), r = hh(vec2(i, 5.0 + f)), tall = come * k * (0.6 + 4.2 * r * r), v = (m - i - 0.5 - 0.55 * (hh(vec2(i, 9.0 + f)) - 0.5)) * k * (2.3 + 1.1 * f) - y * 0.9 * (hh(vec2(i, 14.0 + f)) - 0.5);
        if (y > -1.0 && y < tall) a = max(a, clamp(0.72 * (1.0 - max(y, 0.0) / tall) + 0.30 - abs(v), 0.0, 1.0));
    }
    return vec4(ice(0.30 + 0.45 * rough(vec2(s * 0.5, y * 0.8)) + 0.30 * y / k, a), a * smoothstep(0.0, 0.30, come) * 0.96);
}
