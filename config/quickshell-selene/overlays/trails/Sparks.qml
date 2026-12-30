import "."
import Quickshell
import QtQuick
import "pack.js" as Pack

// Points of light, let go in throws (drop): star dust that a click sends up, or fireflies that come off the shaken pointer. How they go is worked out by the shader (shaders/click-spark)
ShaderEffect {
    id: root
    property real each: 26                  // points of one throw
    property real up: 205                   // px a second they are thrown with, at most
    property real late: 0.24                // seconds: they do not all leave at once
    property real glow: 0                   // 0 star dust, 1 fireflies
    property var ink: Tint.trail
    property var list: []                   // newest first: x, y, when, seed (and 1: only half as many), the way it was going (2), half its thickness, seconds
    readonly property int most: 48
    readonly property bool busy: list.length > 0
    property real time: 0
    readonly property real cols: 4 * most * each
    visible: busy; cullMode: ShaderEffect.NoCulling
    mesh: GridMesh { resolution: Qt.size(root.cols, 1) }
    vertexShader: Quickshell.shellPath("shaders/click-spark.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/click-spark.frag.qsb")
    property matrix4x4 a0; property matrix4x4 a1; property matrix4x4 a2; property matrix4x4 a3; property matrix4x4 a4; property matrix4x4 a5; property matrix4x4 a6; property matrix4x4 a7; property matrix4x4 a8; property matrix4x4 a9; property matrix4x4 a10; property matrix4x4 a11
    property matrix4x4 b0; property matrix4x4 b1; property matrix4x4 b2; property matrix4x4 b3; property matrix4x4 b4; property matrix4x4 b5; property matrix4x4 b6; property matrix4x4 b7; property matrix4x4 b8; property matrix4x4 b9; property matrix4x4 b10; property matrix4x4 b11
    property color middle: ink.middle; property color light: ink.light; property color low: ink.low; property color high: ink.high
    // a firefly is pale in the middle, golden about it, and now and then a little green (as in Fireflies.qml)
    property color warm: Tint.own ? Tint.mix(ink.low, "#ffffff", 0.45) : ink.warm; property color gold: glow < 0.5 ? ink.gold : Tint.own ? ink.low : Qt.rgba(warm.r, warm.g * 0.80, warm.b * 0.46, 1); property color other: Tint.own ? ink.high : Tint.fly
    function drop(t, x, y, vx, vy, half, seconds, few) { if (list.length >= most) return; list.unshift([x, y, t, (few ? 1 : 0) + 0.01 + 0.98 * Math.random(), vx, vy, half, seconds]); lay() }
    function lay() { Pack.lay(root, "a", list, 0, 12); Pack.lay(root, "b", list, 4, 12); listChanged() }
    function step(t) { time = t; var n = list.length; while (n && t - list[n - 1][2] > list[n - 1][7] + late) n--; if (n !== list.length) { list.length = n; lay() } }
}
