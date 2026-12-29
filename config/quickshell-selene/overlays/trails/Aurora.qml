import Quickshell
import QtQuick
import "../.."

// Northern light: a curtain that rises from the way of the pointer, sways, and goes out in pieces; a few stars stand in it
Item {
    id: root
    property var way
    property real life: 2.9
    readonly property bool busy: way.pts.length > 1 || stars.busy
    Connections { target: root.way || null; function onWent(x0, y0, x1, y1, dt) { stars.along(x0, y0 - 18, x1, y1 - 18, root.way.time, dt, root.way.speed) } }
    function step(dt) { curtain.lay(); stars.step(way.time) }
    PathArt { id: curtain; anchors.fill: parent; way: root.way; property real unit: 0.8
        vertexShader: Quickshell.shellPath("shaders/trail-aurora.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-aurora.frag.qsb") }
    Puffs { id: stars; anchors.fill: parent; each: 2; gap: 26; life: 2.2; fall: -9; spread: 40; size: 0.9 }
}
