import Quickshell
import QtQuick
import "../.."
import "pack.js" as Pack

// A twig grows after the pointer: side twigs come out of it, blossoms open, then it falls to dust and lets its petals go
Item {
    id: root
    property var way
    property real life: 3.4
    property var knots: []                  // newest first: x, y, when, how far along, which way (2), seed, side, 1 while its place on the line still moves
    readonly property bool busy: way.pts.length > 1 || knots.length > 0
    property real walked: 0
    property real next: 0.6
    property int side: 1
    Connections { target: root.way || null; function onWent(x0, y0, x1, y1, dt) {
        var w = root.way, d = Math.hypot(x1 - x0, y1 - y0), n = root.knots.length, far = root.next * Math.max(31, w.speed * (root.life + 2.2) / 56 * Math.pow(n / 46, 1.2)); root.walked += d; if (root.walked < far || n > 47) return
        var f = 1 - Math.min(1, (root.walked - far) / Math.max(d, 0.001)); root.walked = 0; root.next = 1 + 0.75 * Math.random(); if (Math.random() < 0.82) root.side = -root.side
        root.knots.unshift([x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, w.time, w.far - d * (1 - f), (x1 - x0) / d, (y1 - y0) / d, 0.01 + 0.98 * Math.random(), root.side, 1]); root.lay()
    } }
    function lay() { Pack.lay(shoots, "a", knots, 0, 12); Pack.lay(shoots, "b", knots, 4, 12); Pack.lay(blooms, "a", knots, 0, 12); Pack.lay(blooms, "b", knots, 4, 12); knotsChanged() }
    // a side twig stands on the line that is drawn, not where the pointer was: the two lie a few px apart in a fast curve
    function settle() { var some = false; for (var i = 0; i < knots.length && i < 12; i++) { var k = knots[i], p = k[8] ? Pack.on(way.pts, k[3]) : null; if (!p) continue; k[0] = p.x; k[1] = p.y; k[4] = p.dx; k[5] = p.dy; if (!p.moves) k[8] = 0; some = true } if (some) lay() }
    function step(dt) { stem.lay(); settle(); shoots.time = blooms.time = way.time; var n = knots.length; while (n && way.time - knots[n - 1][2] > life + 2.2) n--; if (n !== knots.length) { knots.length = n; lay() } }
    component Grown: ShaderEffect { anchors.fill: parent; visible: root.knots.length > 0; cullMode: ShaderEffect.NoCulling; mesh: GridMesh { resolution: Qt.size(cols, 1) }
        vertexShader: Quickshell.shellPath("shaders/trail-bloom.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-bloom.frag.qsb")
        property var bloom: blossom; property real cols; property real part; property real time: 0; property real life: root.life
        property matrix4x4 a0; property matrix4x4 a1; property matrix4x4 a2; property matrix4x4 a3; property matrix4x4 a4; property matrix4x4 a5; property matrix4x4 a6; property matrix4x4 a7; property matrix4x4 a8; property matrix4x4 a9; property matrix4x4 a10; property matrix4x4 a11
        property matrix4x4 b0; property matrix4x4 b1; property matrix4x4 b2; property matrix4x4 b3; property matrix4x4 b4; property matrix4x4 b5; property matrix4x4 b6; property matrix4x4 b7; property matrix4x4 b8; property matrix4x4 b9; property matrix4x4 b10; property matrix4x4 b11
        property color shade: Painted.tones[0]; property color middle: Painted.tones[1]; property color light: Painted.tones[2]; property color low: Painted.sky[3]; property color high: Painted.sky[4]; property color warm: Painted.warm }
    Image { id: blossom; visible: false; source: Quickshell.shellPath("assets/painted/dial-blossom.png"); smooth: true; mipmap: true }
    Grown { id: shoots; part: 0; cols: 4 * 7 * 48 }
    PathArt { id: stem; anchors.fill: parent; way: root.way; fine: 1008; property real life: root.life
        vertexShader: Quickshell.shellPath("shaders/trail-twig.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-twig.frag.qsb") }
    Grown { id: blooms; part: 1; cols: 4 * 9 * 48 }
}
