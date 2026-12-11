#version 440
// bar-sheen.frag — the bar as a strip of tonight's sky: short aurora curtains rising from the
// bar's lower edge (hem colour at the edge → tip colour as they rise), drifting slowly, gathered
// in wandering patches so the strip never reads as a uniform band. Colours come from the wall
// clock's night hour (SkyHours.clockHour), the same palette as the discs. Low alpha so bar text
// stays crisp. Phase clock advanced in QML (frozen when motion is off / behind games).
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O bar-sheen.frag -o bar-sheen.frag.qsb

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float iTime;          // phase seconds (advanced at speed by the QML clock)
    vec2  iResolution;    // strip size in px
    vec4  colA;           // hem (the hour's curtain colour at the edge)
    vec4  colB;           // tip (the hour's ray tips)
    vec4  colC;           // veil (the hour's frost veils — the patches' soft wash)
    float intensity;      // 0..1 overall strength
    float speed;          // 0..2 drift-speed multiplier (1 = default)
};

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float n1(float x) { float i = floor(x), f = x - i; float u = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), u); }

void main() {
    vec2 uv = qt_TexCoord0;
    float t = iTime * speed;
    float a = 1.0 - uv.y;                                    // height above the lower edge, 0..1
    float px = uv.x * iResolution.x + a * 9.0 * sin(uv.x * 7.0 + t * 0.05);   // rays lean a little
    // rays: fine columns, bunched into folds, gathered in slow wandering patches
    float ray = pow(n1(px / 5.0 + t * 0.35), 1.6) * (0.3 + 1.4 * pow(n1(px / 48.0 - t * 0.12), 2.0)) + 0.06;
    float env = smoothstep(0.30, 0.72, n1(px / 420.0 + t * 0.018));
    float len = 0.45 + 0.6 * n1(px / 70.0 + t * 0.04);
    float I = ray * env * (0.6 * exp(-a / len) + 0.7 * exp(-a / (len * 0.18)));
    vec3 col = mix(colA.rgb, colB.rgb, clamp(a / len, 0.0, 1.0)) * I;
    // the patches' soft veil wash, faint, so the frost between rays is tinted too
    col += colC.rgb * env * 0.12 * (1.0 - a * 0.5);
    col = min(col, vec3(1.0));
    float k = clamp(intensity, 0.0, 1.0);
    float al = clamp(max(col.r, max(col.g, col.b)), 0.0, 1.0) * k;
    fragColor = vec4(col * k, al) * qt_Opacity;
}
