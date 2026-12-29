// trail-twig.glsl - how the twig bends off the way of the pointer, and how thick it gets (trail-twig.vert, trail-bloom.vert)
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float roam(float s, float row) { float i = floor(s), f = s - i; f = f * f * (3.0 - 2.0 * f); return mix(hh(vec2(i, row)), hh(vec2(i + 1.0, row)), f) - 0.5; }
float bend(float s, float age) { return (roam(s / 31.0, 3.0) * 12.0 + roam(s / 12.0, 9.0) * 3.4) * smoothstep(0.0, 0.5, age); }
float thick(float s, float age) { return 0.62 + 1.70 * smoothstep(0.0, 1.05, age) * (1.0 + 0.7 * roam(s / 23.0, 17.0)); }
