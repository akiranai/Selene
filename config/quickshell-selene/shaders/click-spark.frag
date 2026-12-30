#version 440
// click-spark.frag - a grain of star dust: mostly pale blue, now and then gold, deeper at its rim, so that it is seen on white too, and four rays while a star glints; or a firefly. See click-spark.vert
layout(location = 0) in vec4 q;
layout(location = 1) in vec4 how;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float each;        // points of one throw
    float up;          // px a second they are thrown with, at most
    float late;        // seconds: they do not all leave at once
    float glow;        // 0 star dust, 1 fireflies
    mat4 a0; mat4 a1; mat4 a2; mat4 a3; mat4 a4; mat4 a5; mat4 a6; mat4 a7; mat4 a8; mat4 a9; mat4 a10; mat4 a11;
    mat4 b0; mat4 b1; mat4 b2; mat4 b3; mat4 b4; mat4 b5; mat4 b6; mat4 b7; mat4 b8; mat4 b9; mat4 b10; mat4 b11;
    vec4  middle; vec4 light; vec4 low; vec4 high; vec4 warm; vec4 gold; vec4 other;
};
void main() {
    if (how.x < 0.004) { fragColor = vec4(0.0); return; } float l = dot(q.zw, q.zw), d = length(q.xy - q.zw * (l > 0.0001 ? clamp(dot(q.xy, q.zw) / l, -0.5, 0.5) : 0.0)) / how.y;
    if (glow > 0.5) {       // white only while it is bright: it goes out in its own colour
        float hot = smoothstep(0.25, 0.85, how.x), heart = exp(-d * d * 0.8), near = exp(-d * d * 0.075), far = exp(-d * 0.21) * smoothstep(20.0, 10.0, d); vec3 own = mix(gold.rgb, other.rgb, how.w * 0.55);
        float a = min(clamp(heart * mix(0.5, 1.0, hot) + near * 0.5, 0.0, 1.0) + far * 0.22, 1.0) * how.x; fragColor = vec4(mix(mix(own, warm.rgb, near * 0.55 * hot), vec3(1.0), heart * mix(0.12, 0.95, hot)) * a, a * 0.72) * qt_Opacity; return;
    }
    vec2 e = abs(q.xy) / how.y; float end = smoothstep(9.0, 5.0, max(e.x, e.y) - 0.5 * sqrt(l) / how.y) * how.x, ray = how.z * (exp(-e.x * 2.1 - e.y * 0.42) + exp(-e.y * 2.1 - e.x * 0.42)), golden = step(0.80, how.w);
    vec3 deep = mix(how.w < 0.70 ? mix(middle.rgb, high.rgb, 0.45) : low.rgb, mix(gold.rgb, warm.rgb, 0.25), golden), clear = mix(deep / max(max(deep.r, deep.g), max(deep.b, 0.01)), light.rgb, 0.35 * (1.0 - golden));
    float heart = min(exp(-d * d * 2.2) + 0.8 * ray, 1.0) * end, rim = 0.95 * exp(-d * d * 0.75) * end, halo = 0.12 * exp(-d * 0.5) * end, a = heart + rim * (1.0 - heart);      // a white heart alone would be a hole on white
    vec3 c = mix(clear, vec3(1.0), 0.22 + 0.6 * how.z) * heart + mix(deep * 0.86, clear, 0.65) * rim * (1.0 - heart) + clear * halo * (1.0 - a); a += halo * (1.0 - a); fragColor = vec4(c, a) * qt_Opacity;
}
