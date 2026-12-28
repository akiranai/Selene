import "."
import ".."
import QtQuick
import Quickshell

// The blossoms on a piece of the notification journal's branch, all in one drawing: where they sit is written in note-blossoms.js, and
// shaders/note-bloom.vert opens each one a little after the light that draws the branch has gone by.
ShaderEffect {
    id: root
    property var flowers: []                 // [x, y, size, view, direction, when]
    property real kind: 0                    // 0 the bough, 1 the stem, 2 a side twig, 3 a single one
    property int again: 1                    // how often the list of them repeats (the stem)
    readonly property int cells: Math.max(1, flowers.length * again * (dust > 0 ? 2 : 1))
    property real cols: 4 * cells
    property real count: flowers.length
    property real long_: 0
    property real scroll: 0
    property real more: 0
    property real time: 0
    property real clock: 1000
    property real grow: 1
    property real path: 1
    property real start: 0
    property real open: 1
    property real dust: 0
    property size res: Qt.size(width, height)
    mesh: GridMesh { resolution: Qt.size(root.cols, 1) }
    vertexShader: Quickshell.shellPath("shaders/note-bloom.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/note-bloom.frag.qsb")
    property var bloom: pic
    Image { id: pic; visible: false; source: Quickshell.shellPath("assets/painted/dial-blossom.png"); smooth: true; mipmap: true }
    function part(k) {
        var m = []
        for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) { var f = flowers[4 * k + c]; m.push(!f ? 0 : r === 0 ? f[0] : r === 1 ? f[1] : r === 2 ? f[5] * 32 + f[2] : f[3] * 1000 + f[4] + 360) }
        return Qt.matrix4x4(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12], m[13], m[14], m[15])
    }
    property matrix4x4 b0: part(0)
    property matrix4x4 b1: part(1)
    property matrix4x4 b2: part(2)
    property matrix4x4 b3: part(3)
    property matrix4x4 b4: part(4)
    property matrix4x4 b5: part(5)
    property matrix4x4 b6: part(6)
    property matrix4x4 b7: part(7)
    property matrix4x4 b8: part(8)
    property matrix4x4 b9: part(9)
    property matrix4x4 b10: part(10)
    property matrix4x4 b11: part(11)
    property matrix4x4 b12: part(12)
    property matrix4x4 b13: part(13)
    property matrix4x4 b14: part(14)
    property matrix4x4 b15: part(15)
    property matrix4x4 b16: part(16)
    property color mid: Painted.tones[1]
    property color light: Painted.tones[2]
    property color glass: Painted.sky[0]
    property color haze: Painted.sky[2]
    property color gold: Theme.gold
    property color ink: Painted.ink
}
