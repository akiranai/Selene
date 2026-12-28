import "."
import ".."
import Quickshell
import QtQuick

// Behind every menu: the lake of the lock screen seen from above (shaders/menu-lake.frag). The night sky lies in the water:
// aurora in the colours of the menu's hour, stars, slow clouds, tonight's moon; petals, some of which wake as butterflies (MoonWings.qml); blossom branches over the edges.
Item {
    id: lake
    property bool running: true
    property var hour: null                  // SkyHours record: its aurora colours
    property real leanX: 0
    property real leanY: 0
    property point disc: Qt.point(0.5, 0.5)
    property real discRadius: 0.30           // in heights
    property real flood: 1                   // 0 dry .. 1 the lake is everywhere
    property real quiet: 1                   // how dark the water is under the disc
    property real time: 0
    NumberAnimation on time { id: clock; from: 0; to: 36000; duration: 36000000; running: false }
    function _go() { if (running && Motion.on) { var t = Painted.lakeTime(); clock.stop(); clock.from = t; clock.to = t + 36000; clock.start() } else { clock.stop(); if (time === 0) time = Painted.lakeTime() } }
    onRunningChanged: _go()
    Component.onCompleted: _go()

    // a ring from where something was chosen (ModalState.touched, in 0..1 of the screen)
    property vector4d ring: Qt.vector4d(0, 0, ringP, 1)
    property real ringP: 0
    NumberAnimation { id: ringAnim; target: lake; property: "ringP"; from: 0; to: 1; duration: 3600; easing.type: Easing.OutSine }
    function touch(x, y, strength) { ring = Qt.binding(function() { return Qt.vector4d(x * width / Math.max(1, height), y, ringP, strength) }); if (Motion.on) ringAnim.restart() }

    component Piece: Image { visible: false; mipmap: true }
    Piece { id: aSrc; source: Quickshell.shellPath("assets/painted/menu-branch-a.png") }
    Piece { id: bSrc; source: Quickshell.shellPath("assets/painted/menu-branch-b.png") }
    Piece { id: moonSrc; source: Quickshell.shellPath("assets/painted/lake-moon.png") }
    Image { id: noiseSrc; visible: false; source: Quickshell.shellPath("assets/painted/noise.png") }
    // the hour's aurora, leaning to the palette: green light over a red lake would fight with it
    function leaning(c, own) { own = Qt.color("" + own); if (!c) return own; c = Qt.color("" + c); return Qt.rgba(c.r * 0.45 + own.r * 0.55, c.g * 0.45 + own.g * 0.55, c.b * 0.45 + own.b * 0.55, 1) }
    Lighter {
        anchors.fill: parent
        ShaderEffect {
            anchors.fill: parent
            fragmentShader: Quickshell.shellPath("shaders/menu-lake.frag.qsb")
            property var branchA: aSrc
            property var branchB: bSrc
            property var moonTex: moonSrc
            property var greys: noiseSrc
            property real time: Motion.sceneTime(lake.time)
            property real phase: Painted.moon
            property real aurora: 1
            property real flood: lake.flood
            property real gain: 1
            property size res: Qt.size(width, height)
            property point lean: Qt.point(lake.leanX, lake.leanY)
            property vector4d calm: Qt.vector4d(lake.disc.x, lake.disc.y, lake.discRadius, lake.quiet)
            property vector4d touch: lake.ring
            property color skyTop: Painted.sky[0]
            property color skyLow: Painted.sky[1]
            property color haze: Painted.sky[2]
            property color shade: Painted.tones[0]
            property color mid: Painted.tones[1]
            property color light: Painted.tones[2]
            property color warm: Painted.warm
            property color auroraLow: lake.leaning(lake.hour ? lake.hour.hem : null, Painted.sky[3])
            property color auroraHigh: lake.leaning(lake.hour ? lake.hour.tip : null, Painted.sky[4])
        }
    }
    // nobody hangs still in the air: with the lake at rest (a game is running, no animations) they are gone
    property real alive: running && Motion.on ? 1 : 0
    Behavior on alive { enabled: Motion.on; NumberAnimation { duration: 500; easing.type: Easing.InOutSine } }
    MoonWings {
        anchors.fill: parent; time: lake.time; show: lake.alive * Math.max(0, Math.min(1, (lake.flood - 0.72) / 0.28)); lean: Qt.point(lake.leanX, lake.leanY)
        branchA: aSrc; branchB: bSrc; greys: noiseSrc
    }
}
