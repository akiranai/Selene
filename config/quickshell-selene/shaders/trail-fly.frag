#version 440
// trail-fly.frag - the light of a firefly: a small white heart, gold about it. See trail-fly.vert
layout(location = 0) in vec4 q;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float time;
    float cols;        // columns of the mesh
    float part;        // 0 the light they draw, 1 themselves
    float along;       // 0..1: how far on until the next point of the line is kept
    mat4 h0; mat4 h1; mat4 h2; mat4 h3; mat4 h4; mat4 h5; mat4 h6; mat4 h7; mat4 h8; mat4 h9; mat4 h10; mat4 h11; mat4 h12; mat4 h13; mat4 h14; mat4 h15;
    mat4  w0; mat4 w1;      // eight: x, y, how bright, how much of the other colour
    vec4  shade; vec4 middle; vec4 light; vec4 low; vec4 high; vec4 warm; vec4 gold; vec4 other;
    float unit;        // its size
    float own;         // 1: in two colours of one's own
};
void main() {
    if (q.z < 0.003) { fragColor = vec4(0.0); return; } vec3 glow = mix(gold.rgb, other.rgb, q.w), pale = mix(mix(warm.rgb, glow, own), vec3(1.0), 0.55 - 0.20 * own);
    if (part < 0.5) { float d = abs(q.x), k = exp(-d * d * 5.0) * smoothstep(1.0, 0.7, d) * pow(1.0 - q.y, 1.7) * q.z * 0.62; fragColor = vec4(mix(glow, pale, 0.35 * (1.0 - q.y)) * k, k * 0.85) * qt_Opacity; return; }
    float r = length(q.xy) * 34.0; if (r > 34.0) { fragColor = vec4(0.0); return; } float end = smoothstep(34.0, 20.0, r), heart = exp(-r * r * 0.20), near = exp(-r * r * 0.028), far = exp(-r * 0.115) * end;
    float a = clamp(heart + near * 0.62, 0.0, 1.0) * q.z + far * 0.24 * q.z; vec3 c = mix(glow, pale, clamp(near * 0.6, 0.0, 1.0)); c = mix(c, vec3(1.0), heart * 0.9); fragColor = vec4(c * a * 1.08, min(a, 1.0) * 0.86) * qt_Opacity;
}
