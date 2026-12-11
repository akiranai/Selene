#version 440
// aurora — the three-style aurora of the Nod-Krai night (SkyHours), ported from Fable's art
// direction (sky-hours-fable mockup). Pure light: output is premultiplied with alpha 0, so it
// ADDS over the sky beneath it.
//   curtains — line-built: each curtain is a hem line with vertical rays rising from it,
//              leaning outward as they rise; brighter where the hem bends steeply (the fold
//              seen edge-on); hem colour → tip colour with height, a white-hot hem line.
//   veils    — two long flat bands with a crisp lower edge and a long soft top.
//   crown    — rays from behind the moon's limb, cyan at the limb, gold at the tips, plus a
//              thin ring; light never paints over the moon's face.
// Light lives in the top of the sky (fades out above the horizon), leaves a calm hole around
// the surface's disc, and drops a faint glow on the horizon.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  res;          // item size in px (aspect)
    float t;            // aurora phase clock (seconds × speed, accumulated)
    float curtains;     // style weights × strength
    float veils;
    float crown;
    float veilY;        // veils sit lower (+) or higher (−), fraction of height
    vec4  hem;          // curtain colour at the hem
    vec4  tip;          // curtain colour at the ray tips
    vec4  veilC;        // veil colour
    vec4  crownTip;     // crown ray tips
    vec2  moon;         // moon centre, 0..1 of the item
    float moonR;        // moon radius, fraction of height
    float moonOn;       // 0 = no moon anchor (crown not drawn)
    vec2  calmC;        // calm hole centre, 0..1
    float calmR;        // disc radius, fraction of height (hole ≈ 2 radii)
    float horizon;      // horizon line, fraction of height
};

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float n1(float x) { float i = floor(x), f = x - i; float u = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), u); }

const vec3 CBASE = vec3(0.335, 0.235, 0.41);
const vec3 CW8 = vec3(1.0, 0.7, 0.5);

float hemAt(float u, float o, float sp) {
    return 0.065 * sin(u * 4.2 * sp + t * 0.11 + o) + 0.03 * sin(u * 11.3 - t * 0.17 + o * 2.0)
         + 0.06 * (n1(u * 3.0 + o + t * 0.03) - 0.5);
}

void main() {
    float u = qt_TexCoord0.x, v = qt_TexCoord0.y;
    vec3 col = vec3(0.0);
    float H = res.y, asp = res.x / res.y;

    // rays lean outward as they rise
    float uf = clamp(u + (v - 0.95) * 0.34 * (u - 0.5), 0.0, 0.999);

    if (curtains > 0.01) {
        for (int l = 0; l < 3; l++) {
            float fl = float(l), o = fl * 37.3, sp = 1.0 + fl * 0.35;
            float he = CBASE[l] + hemAt(uf, o, sp);
            float a = he - v;                                   // height above the hem
            if (a <= -0.014) continue;
            float ray = pow(n1(uf * 150.0 + o + t * 0.40), 1.6) * (0.25 + 1.5 * pow(n1(uf * 37.0 - t * 0.16 + o * 2.0), 2.0))
                      * (0.4 + 0.9 * n1(uf * 11.0 + t * 0.07 + o)) + 0.10;
            float env = smoothstep(0.36, 0.64, n1(uf * 2.1 + o + t * 0.02 + 5.0));
            if (l == 0) env = max(env, 0.22);
            float am = ray * env * CW8[l];
            // a curtain seen edge-on (steep hem) is brighter: that is what makes folds look folded
            float du = 1.0 / 448.0;
            float slope = abs(hemAt(uf + du, o, sp) - hemAt(uf - du, o, sp)) * 448.0 * 0.22;
            am *= 1.0 + 1.6 * min(1.0, slope);
            float len = 0.05 + 0.20 * pow(n1(uf * 9.0 + o * 3.0 + t * 0.05), 1.5);
            float I = am * smoothstep(-0.012, 0.004, a) * (0.55 * exp(-a / len) + 0.9 * exp(-a / (len * 0.16))) * curtains;
            float m = clamp(a / (len * 2.1), 0.0, 1.0), w = exp(-a * 70.0) * 0.22;
            col += I * (mix(hem.rgb, tip.rgb, m) + w);
        }
    }

    if (veils > 0.01) {
        for (int b = 0; b < 2; b++) {
            float fb = float(b);
            float cy = (b == 1 ? 0.33 : 0.19) + veilY + 0.04 * sin(u * 2.1 + t * 0.07 + fb * 2.0) + 0.04 * (n1(u * 2.5 + fb * 9.0 - t * 0.02) - 0.5);
            float th = 0.035 + 0.035 * n1(u * 3.0 + fb * 4.0 + t * 0.01);
            float va = (0.5 + 0.5 * n1(u * 52.0 + fb * 7.0 + t * 0.22)) * (0.25 + 0.75 * smoothstep(0.25, 0.6, n1(u * 1.3 + fb * 5.5 - t * 0.03 + 2.0))) * (b == 1 ? 0.75 : 1.0);
            float dv = (v - cy) / th;
            dv = dv > 0.0 ? dv * 2.4 : dv * 0.55;               // crisp lower edge, long soft top
            if (dv > -3.2 && dv < 2.6) col += exp(-dv * dv) * va * veils * 0.85 * veilC.rgb;
        }
    }

    // the crown's size is capped: around a giant picture moon it stays a close fringe on the
    // limb (distances past the limb in units of rc ≤ 0.16 H, ray spacing kept per arc length)
    vec2 mv = vec2((u - moon.x) * asp, v - moon.y);
    float R = max(moonR, 1e-3), rc = min(R, 0.16);
    float mr = (length(mv) - R) / rc + 1.0;
    vec2 md = mv / R;
    float af = R / rc;                                          // angular frequencies per arc length
    if (crown > 0.01 && moonOn > 0.5 && mr > 1.0 && mr < 3.2) {
        float ang = atan(md.x + md.y, md.y - md.x) * af;       // seam points off-screen, up and right
        float rayA = (0.35 + 0.65 * n1(ang * 60.0 + 100.0 + t * 0.07)) * (0.12 + 1.5 * pow(n1(ang * 9.0 + 40.0 - t * 0.04), 2.4)) + 0.05;
        float lenA = 0.16 + 0.55 * pow(n1(ang * 9.0 + 40.0 - t * 0.04), 2.0);
        float Ik = rayA * exp(-(mr - 1.0) / lenA) * smoothstep(1.0, 1.12, mr);
        float da = (mr - 1.22 - 0.02 * sin(ang * 3.0 / af + t * 0.2)) / 0.014;
        Ik += 0.32 * exp(-da * da) * (0.5 + 0.5 * n1(ang * 2.2 + t * 0.05 + 3.0));
        Ik *= crown * 0.8;
        float gm = smoothstep(1.04, 1.36, mr);                   // cyan at the limb, gold at the tips
        col += Ik * mix(vec3(0.50, 0.84, 1.0), crownTip.rgb, gm);
    }

    float k = 1.0 - smoothstep(horizon - 0.09, horizon, v);
    if (moonOn > 0.5 && mr < 1.0) k *= 0.3;                     // light does not paint over the moon
    vec2 e = vec2((u - calmC.x) * asp, v - calmC.y);
    float cr = calmR * 1.95;
    if (cr > 1e-3) k *= 1.0 - 0.86 * exp(-dot(e, e) / (cr * cr) * 1.25);

    // keep the hue; only the hottest cores go white
    float mx = max(col.r, max(col.g, col.b)) * k;
    vec3 outc = vec3(0.0);
    if (mx > 0.002) {
        float ex = (1.0 - exp(-mx * 1.25)) / mx * k;
        outc = col * ex + smoothstep(1.3, 3.2, mx) * 0.43;
    }
    // faint glow on the horizon: the aurora's light lying on the sea
    float hg = exp(-abs(v - horizon) / 0.025) * 0.06;
    outc += hg * (hem.rgb * curtains * (0.5 + 0.5 * n1(u * 6.0 + t * 0.05)) + veilC.rgb * veils * 0.5 + crownTip.rgb * crown * 0.2);
    fragColor = vec4(outc * qt_Opacity, 0.0);
}
