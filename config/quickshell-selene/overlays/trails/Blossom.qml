import Quickshell
import QtQuick
import "../.."
import "pack.js" as Pack

// Petals: the pointer shakes them loose, each falls in its own way (shaders/trail-petal), with a little gold dust between them
Item {
    id: root
    property var way
    property real life: 1.0
    property var list: []                   // newest first: x, y, when, seed, the way it went (2), half its length, seconds
    readonly property bool busy: list.length > 0 || gold.busy
    property real walked: 0
    property real next: 30
    property real last: -9
    Connections { target: root.way || null; function onWent(x0, y0, x1, y1, dt) {
        var w = root.way; gold.along(x0, y0, x1, y1, w.time, dt, w.speed); root.walked += Math.hypot(x1 - x0, y1 - y0); var n = root.list.length; if (root.walked < root.next || n > 31 || w.time - root.last < 0.045 + 0.10 * n * n / 1024) return
        var a = 6.283 * Math.random(); root.walked = 0; root.next = 20 + 46 * Math.random(); root.last = w.time
        root.list.unshift([x1 + 5 * Math.cos(a), y1 + 5 * Math.sin(a), w.time, 0.01 + 0.98 * Math.random(), w.vx + 45 * Math.cos(a), w.vy + 45 * Math.sin(a), 5.0 + 5.4 * Math.pow(Math.random(), 1.3), 2.7 + 1.7 * Math.random()]); root.lay()
    } }
    function lay() { Pack.lay(petals, "a", list, 0, 8); Pack.lay(petals, "b", list, 4, 8); listChanged() }
    function step(dt) { petals.time = way.time; gold.step(way.time); var n = list.length; while (n && way.time - list[n - 1][2] > list[n - 1][7]) n--; if (n !== list.length) { list.length = n; lay() } }
    Puffs { id: gold; anchors.fill: parent; each: 2; gap: 24; life: 1.7; fall: 20; spread: 30; size: 0.75 }
    ShaderEffect {
        id: petals
        anchors.fill: parent; visible: root.list.length > 0; cullMode: ShaderEffect.NoCulling
        mesh: GridMesh { resolution: Qt.size(288, 4) }
        vertexShader: Quickshell.shellPath("shaders/trail-petal.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-petal.frag.qsb")
        property real time: 0
        property real cols: 288
        property matrix4x4 a0
        property matrix4x4 a1
        property matrix4x4 a2
        property matrix4x4 a3
        property matrix4x4 a4
        property matrix4x4 a5
        property matrix4x4 a6
        property matrix4x4 a7
        property matrix4x4 b0
        property matrix4x4 b1
        property matrix4x4 b2
        property matrix4x4 b3
        property matrix4x4 b4
        property matrix4x4 b5
        property matrix4x4 b6
        property matrix4x4 b7
        property color shade: Painted.tones[0]
        property color middle: Painted.tones[1]
        property color light: Painted.tones[2]
        property color low: Painted.sky[3]
        property color high: Painted.sky[4]
        property color warm: Painted.warm
    }
}
