#version 440
// lock-grow.vert — bends the straight strip of the painted twig along its way: round the wreath, then off to the left.
// It grows for real: short, thin and curled up like a young fern at first; longer, thicker and straighter with `grown`.
// The same way is in LockLogin.qml (`wood`), where the blossoms sit. Bake with lock-wood.frag (same uniforms).
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;
layout(location = 1) out float moon;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float grown;
    float sway;
    float shade;
    vec2  middle;      // of the portrait, in the item
    vec4  weave;       // twigs of the wreath: where it starts, direction (0 = the long twig, 2 = a side shoot), phase, thickness
    vec4  bark;
    vec4  mid;
    vec4  light;
};
const float RING = 48.5, S0 = 58.0, ARC = 117.66, ALL = 409.66;
float way(float s) {                                                 // how strongly the finished twig turns at s
    if (s < ARC) return 1.0 / RING;
    float f = (s - ARC) / 292.0;
    return 1.0 / RING * (1.0 - smoothstep(0.0, 0.05, f)) - 0.0011 * smoothstep(0.05, 0.35, f) * (1.0 - smoothstep(0.55, 0.98, f));
}
// one twig of the wreath: round the portrait, now over, now under the others; its young end stands off
vec2 round_(float u, float g) {
    if (abs(weave.y) > 1.5) {                                            // a side shoot: leaves the wreath and bends away from it
        float b = weave.x + sign(weave.y) * u * (0.04 + 0.44 * g);
        return (RING + 2.0 + (23.0 + 7.0 * sin(weave.z)) * g * u * (0.45 + 0.55 * u) + 2.0 * sin(u * 7.0 + weave.z) * u) * vec2(cos(b), sin(b)) + vec2(0.0, sway * 0.35 * u * u);
    }
    float loose = 1.0 - g, a = weave.x + weave.y * u * (0.10 + 5.2 * g);
    float r = RING + 3.9 * sin(a * (2.0 + mod(weave.z, 1.5)) + weave.z) + 9.0 * loose * loose + (3.0 + 13.0 * loose) * smoothstep(0.62, 1.0, u);
    return r * vec2(cos(a), sin(a));
}
void main() {
    // young wood is the tip of the painted twig; the older, thicker part follows as it grows
    float part = abs(weave.y) > 1.5 ? 0.25 : 0.30 + 0.70 * clamp(grown, 0.0, 1.0);
    qt_TexCoord0 = vec2(1.0 - (1.0 - qt_MultiTexCoord0.x) * part, qt_MultiTexCoord0.y); moon = 1.0;
    if (abs(weave.y) > 0.5) {
        float w = clamp(grown, 0.0, 1.0), x = qt_MultiTexCoord0.x;
        vec2 q = round_(x, w), dir = normalize(round_(x + 0.004, w) - round_(x - 0.004, w)), m = vec2(-dir.y, dir.x) * sign(weave.y);
        float th = weave.w * mix(0.45 + 0.55 * w, smoothstep(-0.2, 1.0, w), 0.5 * x) * smoothstep(-0.02, 0.10, x) * smoothstep(0.0, 0.30, w);
        q += m * (0.5 - qt_MultiTexCoord0.y) * 44.0 * th + vec2(0.5, 1.4) * shade;
        moon = 0.80 + 0.42 * clamp(-(q.x * 0.6 + q.y) / 60.0, -1.0, 1.0);      // it shines from the upper left
        gl_Position = qt_Matrix * vec4(middle + q, 0.0, 1.0);
        return;
    }
    float g = clamp(grown, 0.0, 1.0), len = (ALL - S0) * (0.04 + 0.96 * g), s = qt_MultiTexCoord0.x * len;
    float a0 = radians(-50.0) + S0 / RING, d = a0 + radians(90.0), curl = 8.0 * pow(1.0 - g, 0.9) * (1.0 - 0.25 * g);
    vec2 p = RING * vec2(cos(a0), sin(a0));
    float ds = s / 72.0;
    for (int i = 0; i < 72; i++) {
        float at = (float(i) + 0.5) * ds, u = at / len;
        d += way(S0 + at) * ds * 0.5 + curl * smoothstep(0.30, 1.0, u) * 1.43 * ds / len * 0.5;
        p += vec2(cos(d), sin(d)) * ds;
        d += way(S0 + at) * ds * 0.5 + curl * smoothstep(0.30, 1.0, u) * 1.43 * ds / len * 0.5;
    }
    float t = max(0.0, S0 + s - ARC) / 292.0;
    p.y += sway * t * t;
    // thin first; the young end stays thin the longest, so side shoots come out last
    float thick = mix(0.30 + 0.70 * g, smoothstep(0.35, 1.0, g), 0.55 * qt_MultiTexCoord0.x) * smoothstep(-0.01, 0.06, qt_MultiTexCoord0.x);
    vec2 n = vec2(-sin(d), cos(d));
    p += n * (0.5 - qt_MultiTexCoord0.y) * 44.0 * thick;
    p += vec2(0.8, 2.6) * shade;
    gl_Position = qt_Matrix * vec4(middle + p, 0.0, 1.0);
}
