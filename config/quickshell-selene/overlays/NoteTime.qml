import ".."
import Quickshell
import QtQuick
import QtQuick.Window

// The light round the seat of a card (NoteCard, CaptureCard): the time it still stays, 1 .. 0. Put it into the seat.
ShaderEffect {
    property real radius: 18                 // of the glass
    property real rest: 1
    property real glow: 1                    // strength of the light
    property color ink: Theme.moonstone
    property color light: Theme.gold
    readonly property real side: width
    readonly property real px: 1 / Math.max(1, Screen.devicePixelRatio)
    readonly property real ring: radius * 29.2 / 26
    anchors.fill: parent
    fragmentShader: Quickshell.shellPath("shaders/note-time.frag.qsb")
}
