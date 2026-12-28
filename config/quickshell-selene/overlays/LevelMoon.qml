import "."
import ".."
import Quickshell
import QtQuick
import QtQuick.Window

// LevelMoon - a level as a small moon on its way: new at nothing, full at all of it, its light on the way behind it. Sound, microphone and
// brightness under the bar, the sound window, the battery. The way runs from left to right through the
// middle of the item, or along a circle round its middle: `bend` degrees of it, `from` where it starts (0: the top).
Item {
    id: root
    property real value: 0
    property bool dark: false                  // muted: no light, the moon waits where it was
    property color tint: Theme.cyan
    property real moon: Theme.cfs(15)          // how large
    property real bend: 0
    property real from: 0
    property bool hands: false                 // it can be moved: press or drag anywhere along the way, wheel
    property bool glide: true                  // false: it is there at once (what it shows is another thing now)
    readonly property alias pressed: area.pressed
    signal moved(real v)
    implicitHeight: moon + 6
    readonly property real r: moon / 2
    readonly property real way: bend > 0 ? Math.min(width, height) / 2 - r : width / 2 - r
    property real shown: Math.max(0, Math.min(1, value || 0))
    property real lit: dark ? 0 : 1
    // with the hand it goes at once, by itself it glides; pressed again and again, it goes on from where it is
    Behavior on shown { enabled: Motion.on && root.glide && !area.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on lit { enabled: Motion.on && root.glide; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.InOutSine } }

    Image { id: face; source: Quickshell.shellPath("assets/painted/moon-relief.png"); visible: false; smooth: true; mipmap: true }
    ShaderEffect {
        anchors.fill: parent; anchors.margins: -14
        fragmentShader: Quickshell.shellPath("shaders/level-moon.frag.qsb")
        property variant source: face
        property real v: root.shown
        property real lit: root.lit
        property real r: root.r
        property real px: 1 / Math.max(1, Screen.devicePixelRatio)
        property real way: root.way
        property real from: root.from * Math.PI / 180
        property real sweep: root.bend * Math.PI / 180
        property real warm: area.pressed ? 1 : area.containsMouse ? 0.6 : 0
        Behavior on warm { enabled: Motion.on; NumberAnimation { duration: 120 } }
        property size size: Qt.size(width, height)
        property color ink: Painted.ink
        property color enamel: Painted.tones[1]
        property color glass: Painted.sky[0]
        property color tint: root.tint
        property color high: Painted.tones[2]
        property color sea: Painted.moonSea
        property color earth: Painted.moonEarth
    }
    MouseArea {
        id: area
        enabled: root.hands
        anchors { fill: parent; topMargin: root.bend > 0 ? 0 : -4; bottomMargin: root.bend > 0 ? 0 : -4 }
        hoverEnabled: true; preventStealing: true; cursorShape: Qt.PointingHandCursor
        // on a bent way only near it: a press beside it or in the middle would jump to nothing, or to full
        containmentMask: root.bend > 0 ? near : null
        QtObject {
            id: near
            function contains(p: point): bool {
                var x = p.x - root.width / 2, y = root.height / 2 - p.y, d = Math.hypot(x, y), a = (Math.atan2(x, y) * 180 / Math.PI - root.from + 720) % 360
                return d > root.way * 0.62 && d < root.way + root.r + 6 && (a <= root.bend + 14 || a >= 346)
            }
        }
        function at(x, y) {
            if (root.bend <= 0) { root.moved(Math.max(0, Math.min(1, (x - root.r) / (2 * root.way)))); return }
            var a = (Math.atan2(x - root.width / 2, root.height / 2 - y) * 180 / Math.PI - root.from + 720) % 360
            root.moved(a <= root.bend ? a / root.bend : a > 180 + root.bend / 2 ? 0 : 1)
        }
        onPressed: function(e) { at(e.x, e.y) }
        onPositionChanged: function(e) { if (pressed) at(e.x, e.y) }
        onWheel: function(e) { root.moved(Math.max(0, Math.min(1, root.value + e.angleDelta.y / 2400))) }      // 5 % for each notch, like the keys
    }
}
