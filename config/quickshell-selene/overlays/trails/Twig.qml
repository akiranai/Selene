import "."
import Quickshell
import QtQuick
import "../.."
import "pack.js" as Pack

// A twig grows after the pointer: side twigs come out of it, blossoms open, then it falls to dust and lets its petals go.
// It can follow the year (Config.trailTwigYear): green leaves, red ones, bare wood with frost
Item {
    id: root
    property var way
    property real size: Config.cursorTrailSize
    property real life: 3.4 * Config.cursorTrailStay
    Behavior on size { enabled: Motion.on; NumberAnimation { duration: 300 } }
    Behavior on life { enabled: Motion.on; NumberAnimation { duration: 300 } }
    onLifeChanged: if (way) way.life = life
    readonly property real quick: Math.pow(Math.min(1, life / 3.4), -0.7)      // with a short time to stand it also grows faster
    readonly property int season: Config.trailTwigYear ? Effects.fxSeason : 0
    property int sort: 3                    // whose red leaves: 3 cherry, 4 maple, 5 ginkgo. One twig has only one sort
    property real frost: season === 3 ? Config.trailTwigFlowers : 0
    Behavior on frost { enabled: Motion.on; NumberAnimation { duration: 900 } }
    property var knots: []                  // newest first: x, y, when, how far along, which way (2, as long as the last figure), seed and before the point its kind, side times 1 + how many side twigs,
                                            // 1 while its place on the line still moves, 1 + how much grows there. What is there keeps its figures when a setting changes
    property bool leafy: false
    property bool icy: false
    property bool busy: false               // asked in step(): the points of the way change without a signal, a binding would never see its end
    property real now: 0
    property real walked: 0
    property real next: 0.6
    property int side: 1
    Connections { target: root.way || null; function onWent(x0, y0, x1, y1, dt) {
        var w = root.way, d = Math.hypot(x1 - x0, y1 - y0), n = root.knots.length, far = root.next * Math.max(31 * root.size, w.speed * (root.life + 2.2) / 56 * Math.pow(n / 46, 1.2)); root.walked += d; if (root.walked < far || n > 63) return
        var f = 1 - Math.min(1, (root.walked - far) / Math.max(d, 0.001)), much = 1 + Config.trailTwigFlowers; root.walked = d * (1 - f); root.next = 1 + 0.75 * Math.random(); if (Math.random() < 0.82) root.side = -root.side
        if (root.season === 2 && !n) root.sort = 3 + Math.floor(3 * Math.random())
        root.knots.unshift([x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, w.time, w.far - d * (1 - f), (x1 - x0) / d * much, (y1 - y0) / d * much, 0.01 + 0.98 * Math.random() + [0, 2, root.sort, 1][root.season], root.side * (1 + Config.trailTwigSide), 1, much]); root.laid(n + 1)
    } }
    function laid(n) { leafy = knots.some(function(k) { return k[6] >= 2 }); icy = knots.some(function(k) { return Math.floor(k[6]) === 1 }); lay(n); knotsChanged() }
    readonly property var parts: [shoots, blooms, behind, front, rime]
    function lay(n) { for (var m = 0; 4 * m < n; m++) { var a = Pack.four(knots, m, 0), b = Pack.four(knots, m, 4); for (var i = 0; i < 5; i++) { parts[i]["a" + m] = a; parts[i]["b" + m] = b } } }
    // a side twig stands on the line that is drawn, not where the pointer was: the two lie a few px apart in a fast curve. After a second it stays there: the line forgets its end, leaves still fall from it
    function settle() { var some = 0; for (var i = 0; i < knots.length && i < 12; i++) { var k = knots[i], p = k[8] && now - k[2] < 1.2 ? Pack.on(way.pts, k[3]) : null; if (!p) continue; k[0] = p.x; k[1] = p.y; k[4] = p.dx * k[9]; k[5] = p.dy * k[9]; if (!p.moves) k[8] = 0; some = i + 1 } lay(some) }
    function step(dt) { now = way.time; stem.lay(); settle(); var n = knots.length, m = n; while (n && now - knots[n - 1][2] > life + 2.2) n--; if (n < m) { knots.length = n; laid(m) } busy = n > 0 || way.pts.length > 1 }
    readonly property var ink: Tint.trail
    readonly property color gold: Tint.own ? ink.gold : Qt.rgba(ink.warm.r, ink.warm.g * 0.86, ink.warm.b * 0.60, 1)
    readonly property color deep: Tint.mix(Tint.mix(ink.middle, Tint.own ? ink.low : ink.high, 0.30), "#000000", 0.14)      // the darkest of a blossom
    readonly property bool red: Effects.fxSeason === 2
    component Grown: ShaderEffect { anchors.fill: parent; visible: root.knots.length > 0; cullMode: ShaderEffect.NoCulling; mesh: GridMesh { resolution: Qt.size(cols, rows) }
        vertexShader: Quickshell.shellPath("shaders/trail-bloom.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-bloom.frag.qsb")
        property var bloom: blossom; property var leaf: leaves; property real cols; property int rows: 1; property real part; property real time: root.now; property real life: root.life; property real size: root.size; property real quick: root.quick
        property matrix4x4 a0; property matrix4x4 a1; property matrix4x4 a2; property matrix4x4 a3; property matrix4x4 a4; property matrix4x4 a5; property matrix4x4 a6; property matrix4x4 a7; property matrix4x4 a8; property matrix4x4 a9; property matrix4x4 a10; property matrix4x4 a11; property matrix4x4 a12; property matrix4x4 a13; property matrix4x4 a14; property matrix4x4 a15
        property matrix4x4 b0; property matrix4x4 b1; property matrix4x4 b2; property matrix4x4 b3; property matrix4x4 b4; property matrix4x4 b5; property matrix4x4 b6; property matrix4x4 b7; property matrix4x4 b8; property matrix4x4 b9; property matrix4x4 b10; property matrix4x4 b11; property matrix4x4 b12; property matrix4x4 b13; property matrix4x4 b14; property matrix4x4 b15
        property color shade: Tint.palette.shade; property color middle: Tint.palette.middle; property color light: Tint.palette.light      // the wood stays wood
        property color deep: root.deep; property color pale: root.ink.light; property color warm: root.ink.warm; property color gold: root.gold
        readonly property var tones: root.red ? Tint.red : Tint.green
        property color leaf0: Tint.own ? root.ink.shade : tones[0]; property color leaf1: Tint.own ? root.ink.middle : tones[1]
        property color leaf2: Tint.own ? root.ink.low : tones[2]; property color leaf3: Tint.own ? (root.red ? root.ink.high : Tint.mix(root.ink.low, "#ffffff", 0.35)) : tones[3] }
    component Leaves: Grown { cols: 5 * 7 * 64; rows: 4; visible: root.leafy }
    Component.onCompleted: lay(64)          // a new matrix is not empty
    Image { id: blossom; visible: false; source: Quickshell.shellPath("assets/painted/dial-blossom.png"); smooth: true; mipmap: true }
    Image { id: leaves; visible: false; source: Quickshell.shellPath("assets/painted/trail-leaves.png"); smooth: true; mipmap: true }
    Grown { id: shoots; part: 0; cols: 4 * 14 * 64 }
    Leaves { id: behind; part: 2 }
    PathArt { id: stem; anchors.fill: parent; way: root.way; fine: 1008; ink: Tint.palette; gold: root.gold; property color deep: root.deep; property color pale: root.ink.light; property real life: root.life; property real size: root.size; property real quick: root.quick; property real frost: root.frost
        vertexShader: Quickshell.shellPath("shaders/trail-twig.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-twig.frag.qsb") }
    Grown { id: blooms; part: 1; cols: 4 * 11 * 64 }
    Leaves { id: front; part: 3 }
    Grown { id: rime; part: 4; cols: 4 * 24 * 64; visible: root.icy }
}
