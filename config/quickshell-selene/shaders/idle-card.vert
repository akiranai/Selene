#version 440
// idle-card.vert - one card of the screensaver "Orbit" (overlays/IdleCards.qml): a flat card somewhere in space, leaning and turned, seen
// through a lens in front of its own middle. Bake both: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -O -o X.qsb X
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float high;       // height of the screen in pixels
    vec4  spot;       // middle of the card and its width (heights), distance of the lens (card widths)
    vec4  turn;       // turned about the upright axis, leaning back, leaning sideways; how far away 0 near .. 1 far
    vec2  org; vec2 span;      // the card's middle on this picture, and how large the picture is (card widths)
    float hh;         // half its height
    float go;         // 0 a window .. 1 a card
    float seed; float time; float px;      // px: one pixel in card widths
    float power;      // how bright it burns just now, over the ordinary
    vec4  box;        // the window: half its size, how far its middle is from the card's, its round corners
    vec4  deep; vec4 glow; vec4 hot; vec4 glass; vec4 haze;
};
void main() {
    vec2 p = qt_MultiTexCoord0 * span - org; float c = cos(turn.z), s = sin(turn.z); p = vec2(p.x * c - p.y * s, p.x * s + p.y * c);
    vec3 q = vec3(p.x * cos(turn.x), p.y, p.x * sin(turn.x)); q = vec3(q.x, q.y * cos(turn.y) - q.z * sin(turn.y), q.y * sin(turn.y) + q.z * cos(turn.y));
    float w = max(1.0 + q.z / spot.w, 0.05); vec2 o = spot.xy + q.xy * spot.z / w;
    uv = qt_MultiTexCoord0; gl_Position = qt_Matrix * vec4(o * high * w, 0.0, w);
}
