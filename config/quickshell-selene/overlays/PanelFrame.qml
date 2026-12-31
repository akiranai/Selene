import "."
import ".."
import Quickshell
import QtQuick
import QtQuick.Window

// The frame of a window of the shell (Sheet.qml puts it round every one, and brings it in): the clock's enamel band made narrow, a moon on
// each side. Fill the host panel with this.
Item {
    id: root
    property int radius: 12
    property vector4d beads: Qt.vector4d(1, 1, 1, 1)      // moons at the top, right, bottom, left; left 2 = a full one
    property real at: 0                                   // the upper one, from the middle
    property color tone: "transparent"                    // laid over band and moons: an urgent message is rose
    readonly property bool moons: width >= 120 && height >= 90

    ShaderEffect {
        anchors { fill: parent; margins: -8 }
        fragmentShader: Quickshell.shellPath("shaders/panel-rim.frag.qsb")
        property real radius: root.radius
        property real px: 1 / Math.max(1, Screen.devicePixelRatio)
        property real open: 1
        property real marg: 8
        property size size: Qt.size(width, height)
        property vector4d beads: root.moons ? root.beads : Qt.vector4d(0, 0, 0, 0)
        property real at: root.at
        property color ink: Qt.tint(Painted.ink, root.tone)
        property color gold: Theme.gold
        property color enamel: Qt.tint(Painted.tones[1], root.tone)
        property color glass: Painted.sky[0]
    }
}
