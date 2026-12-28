#version 440
// note-time.frag - the time a notification still stays (overlays/NoteCard.qml): light on the fine gold line round its seat. What is over goes dark
// from the top on, clockwise, a small bright point goes ahead like the hand of a clock. rest = 1: the whole ring.
// Bake: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o note-time.frag.qsb note-time.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float side;       // the item, in pixels
    float px;         // one screen pixel
    float ring;       // radius of the line
    float rest;       // 1 .. 0
    float glow;       // 0 .. 1 strength of the light
    vec4  ink;
    vec4  light;
};
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * side; float d = abs(length(p) - ring), gone = 1.0 - clamp(rest, 0.0, 1.0);
    float a = atan(p.x, -p.y) / 6.2831853; a -= floor(a);
    float on = clamp(0.5 + min(a - gone, 1.0 - a + step(0.9999, rest)) * 6.2831853 * ring / px, 0.0, 1.0); if (rest > 0.9999) on = 1.0;
    float line = clamp(0.5 + (0.7 - d) / px, 0.0, 1.0) * on * (0.55 + 0.45 * glow), halo = exp(-d / 2.6) * 0.34 * on * glow;
    vec2 h = ring * vec2(sin(gone * 6.2831853), -cos(gone * 6.2831853)); float s = length(p - h), head = smoothstep(0.0, 0.004, gone) * smoothstep(0.0, 0.01, rest);
    float spark = min(1.0, exp(-s * s / 2.4) + 0.42 * exp(-s / 3.2)) * head;
    vec4 o = vec4(light.rgb, 1.0) * halo; o = mix(o, vec4(mix(light.rgb, ink.rgb, 0.55), 1.0), line); o = mix(o, vec4(ink.rgb, 1.0), spark);
    fragColor = o * qt_Opacity;
}
