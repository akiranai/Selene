import "."
import ".."
import Quickshell
import QtQuick

// The seat of one app in a painted disc: a small moon of dark glass, lit by its own icon (shaders/house-moon.frag).
Item {
    id: seat
    property alias source: pic.source
    readonly property bool ready: glyph !== "" || pic.status === Image.Ready
    readonly property bool none: glyph === "" && (pic.status === Image.Null || pic.status === Image.Error)      // no picture, and none on its way
    property string glyph: ""                // or a symbol of the icon font instead of a picture
    readonly property color defaultInk: Painted.ink
    property color ink: defaultInk
    property color accent: "transparent"     // colours the rim
    property real radius: 26                 // of the glass, in the disc's pixels
    property real glyphFill: 0
    property bool chosen: false
    property real unit: 1
    property real outward: 0                 // degrees from the top, clockwise
    property real silver: 0                  // 0 own colours .. 1 silver until chosen
    property real sel: chosen ? 1 : 0
    Behavior on sel { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
    width: 84 * radius / 26; height: width
    Image { id: pic; width: 128; height: 128; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectFit; visible: false; asynchronous: true; retainWhileLoading: true; mipmap: true; layer.enabled: true; layer.mipmap: true; layer.smooth: true }
    Text { id: sym; visible: false; width: 128; height: 128; text: seat.glyph; color: seat.ink; textFormat: Text.PlainText; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        font.family: "Material Symbols Outlined"; font.pixelSize: 108; font.variableAxes: ({ "FILL": seat.glyphFill, "wght": 400, "GRAD": 0, "opsz": 40 }); renderType: Text.CurveRendering; layer.enabled: seat.glyph !== ""; layer.mipmap: true; layer.smooth: true }
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Quickshell.shellPath("shaders/house-moon.frag.qsb")
        property var icon: seat.glyph !== "" ? sym : pic
        property real side: 84
        property real px: 26 / seat.radius / Math.max(0.2, seat.unit)
        property real sel: seat.sel
        property real has: seat.ready ? 1 : 0
        property real moonlit: seat.silver
        property real outA: seat.outward * Math.PI / 180
        property real symbol: seat.glyph !== "" ? 1 : 0
        property real accentOn: seat.accent.a
        property color accent: Qt.rgba(seat.accent.r, seat.accent.g, seat.accent.b, 1)
        property color ink: Painted.ink
        property color gold: Theme.gold
        property color enamel: Painted.tones[1]
        property color glass: Painted.sky[0]
        property color glow: Painted.sky[3]
    }
}
