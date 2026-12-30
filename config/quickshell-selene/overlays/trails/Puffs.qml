import "."
import Quickshell
import QtQuick

// Star dust: puffs laid along the way of the pointer, evenly however fast it goes; the grains themselves are worked out by the shader (trail-dust.vert)
ShaderEffect {
    id: root
    property real each: 10                  // grains of one puff
    property real life: 1.8
    property real fall: 14
    property real spread: 26
    property real size: 1
    property real ground: 0.92
    property real down: 0
    property real gap: 11                   // px between two puffs, at least
    property real time: 0
    readonly property real cols: 4 * 48 * each
    mesh: GridMesh { resolution: Qt.size(root.cols, 1) }
    vertexShader: Quickshell.shellPath("shaders/trail-dust.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-dust.frag.qsb")
    property matrix4x4 a0
    property matrix4x4 a1
    property matrix4x4 a2
    property matrix4x4 a3
    property matrix4x4 a4
    property matrix4x4 a5
    property matrix4x4 a6
    property matrix4x4 a7
    property matrix4x4 a8
    property matrix4x4 a9
    property matrix4x4 a10
    property matrix4x4 a11
    property var ink: Tint.trail
    property color shade: ink.shade
    property color middle: ink.middle
    property color light: ink.light
    property color low: ink.low
    property color high: ink.high
    property color warm: ink.warm
    property color gold: ink.gold
    property var list: []                   // newest first
    property real walked: 0
    property real lastBorn: -9
    readonly property bool busy: list.length > 0
    visible: busy
    property bool fresh: false
    function drop(x, y, t, alone) { list.unshift([x, y, t, (0.01 + Math.random()) * (alone ? -1 : 1)]); if (list.length > 48) list.length = 48; lastBorn = t; fresh = true }
    // a piece of the way: the more puffs there are, the further apart new ones lie, so that none has to go before its time
    function along(x0, y0, x1, y1, t, dt, speed) {
        var d = Math.hypot(x1 - x0, y1 - y0), g = Math.max(gap, speed * life / 46 * Math.pow(Math.min(1, list.length / 46), 1.5)); if (t - lastBorn > 0.25) walked = g
        while (walked + d >= g && d > 0) { var f = (g - walked) / d; x0 += (x1 - x0) * f; y0 += (y1 - y0) * f; dt *= 1 - f; d *= 1 - f; walked = 0; drop(x0, y0, t - dt, t - lastBorn > 0.25) }
        walked += d
    }
    function four(k) { var m = []; for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) { var p = list[4 * k + c]; m.push(p ? p[r] : 0) } return Qt.matrix4x4(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12], m[13], m[14], m[15]) }
    function step(t) {
        time = t; var n = list.length; while (n && t - list[n - 1][2] > life) n--; if (n !== list.length) { list.length = n; fresh = true }
        if (fresh) { for (var k = 0; k < 12; k++) root["a" + k] = four(k); fresh = false; listChanged() }
    }
}
