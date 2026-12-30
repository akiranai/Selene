import "."
import Quickshell
import QtQuick
import "../.."
import "pack.js" as Pack

// What falls: petals, whole blossoms, leaves, snow. Each piece is let go once (drop); how it swings, turns and goes is worked out by the shader (shaders/trail-petal)
ShaderEffect {
    id: root
    readonly property var kinds: ({ petal: 0, flower: 1, green: 2, red: 3, snow: 4, dry: 5 })
    property var ink: Tint.trail
    property real wind: 8                   // px a second, to the right
    property bool gusts: false              // it swells and dies away, for all of them at the same moment
    property var list: []                   // newest first: x, y, when, seed and before the point its kind, the way it went (2), half its length, seconds
    readonly property int most: 64
    readonly property bool busy: list.length > 0
    property real time: 0
    property real unit: Config.cursorTrailSize
    readonly property real cols: 9 * most
    visible: busy; cullMode: ShaderEffect.NoCulling
    mesh: GridMesh { resolution: Qt.size(root.cols, 4) }
    vertexShader: Quickshell.shellPath("shaders/trail-petal.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-petal.frag.qsb")
    property matrix4x4 a0; property matrix4x4 a1; property matrix4x4 a2; property matrix4x4 a3; property matrix4x4 a4; property matrix4x4 a5; property matrix4x4 a6; property matrix4x4 a7; property matrix4x4 a8; property matrix4x4 a9; property matrix4x4 a10; property matrix4x4 a11; property matrix4x4 a12; property matrix4x4 a13; property matrix4x4 a14; property matrix4x4 a15
    property matrix4x4 b0; property matrix4x4 b1; property matrix4x4 b2; property matrix4x4 b3; property matrix4x4 b4; property matrix4x4 b5; property matrix4x4 b6; property matrix4x4 b7; property matrix4x4 b8; property matrix4x4 b9; property matrix4x4 b10; property matrix4x4 b11; property matrix4x4 b12; property matrix4x4 b13; property matrix4x4 b14; property matrix4x4 b15
    property color shade: ink.shade; property color middle: ink.middle; property color light: ink.light; property color low: ink.low; property color high: ink.high; property color warm: ink.warm; property color gold: ink.gold
    readonly property real own: ink === Tint.mine ? 1 : 0
    // the painted leaves are read when the first of them is to fall, or before (leafy: true), and none falls until they are there; then they stay, some may still be in the air
    property bool leafy: false
    property bool needed: false
    property var leaves: Image { visible: false; source: root.leafy || root.needed ? Quickshell.shellPath("assets/painted/trail-leaves.png") : ""; asynchronous: true; smooth: true; mipmap: true }
    function drop(t, x, y, vx, vy, half, seconds, kind) {
        var k = kinds[kind] || 0; if (k > 1 && k !== 4) { needed = true; if (leaves.status !== Image.Ready) return }
        if (list.length >= most) return; if (!busy) blow(t); carry(); list.unshift([x, y, t, k + 0.01 + 0.98 * Math.random(), vx, vy, half, seconds]); lay()
    }
    function lay() { Pack.lay(root, "a", list, 0, 16); Pack.lay(root, "b", list, 4, 16); listChanged() }
    function step(t) { blow(t); time = t; var n = list.length; while (n && t - list[n - 1][2] > list[n - 1][7]) n--; if (n !== list.length) { list.length = n; lay() } }

    // The air: how far it has gone since the last piece was let go, how fast it goes now (px a second). It never changes at once, and what is in it is only carried on from where it is.
    // Only step moves it on: a piece may be let go for a moment that is still to come
    property point blown
    property point breath
    property real stir: 0                   // 0 an even wind that takes all of them alike, 1 a real one
    property real force: 0
    property real blew: 0                   // when it was last looked at
    function blow(t) {
        var dt = Math.max(0, Math.min(t - blew, 0.1)), f = busy ? 1 - Math.exp(-dt / 0.8) : 1; blew = t; force += (wind - force) * f; stir += ((gusts ? 1 : 0) - stir) * f; if (!busy) blown = Qt.point(0, 0)
        var s = 0.5 + 0.5 * Math.sin(1.05 * t + 1.7 * Math.sin(0.31 * t)), v = force * (1 + stir * (1.55 * s * s - 0.60)); breath = Qt.point(v, -0.10 * stir * Math.abs(v)); blown = Qt.point(blown.x + breath.x * dt, blown.y + breath.y * dt)
    }
    function carry() { for (var i = 0; i < list.length; i++) { var p = list[i], m = 1 + stir * (0.44 * Math.max(0, Math.min(1, (p[6] / unit - 5) / 6)) - 0.22); p[0] += m * blown.x; p[1] += m * blown.y } blown = Qt.point(0, 0) }      // the same share of it as in the shader
}
