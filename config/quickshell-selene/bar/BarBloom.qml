import "."
import ".."   // shell-root module: Motion, Painted
import QtQuick
import Quickshell

// A workspace on the bar's twig: a small bud where nothing is, a half open one where windows are, a blossom with a light in it
// where you are. It opens and closes; a blossom that closes lets a petal go.
Item {
    id: root
    property real open: 0          // 0, 0.5, 1
    property int index: 0
    width: 20; height: 24
    readonly property color bark: Qt.tint(Painted.tones[0], Qt.alpha(Qt.tint(Painted.sky[2], Qt.alpha(Painted.ink, 0.45)), 0.62))
    property real way: open
    Behavior on way { enabled: Motion.on; NumberAnimation { duration: Motion.pace(520); easing.type: root.open > root.way ? Easing.OutBack : Easing.InOutSine; easing.overshoot: 1.2 } }
    property real was: open
    onOpenChanged: { if (Motion.on && was >= 1 && open < 1) fall.restart(); was = open }
    readonly property real d: 5.5 + 15.5 * Math.max(0, way) * (way < 0.5 ? 0.62 : 0.24 + 0.76 * way)      // across: 5.5, about 10, 21
    readonly property real rise: 11 - (index % 3 - 1) * 1.3

    Rectangle { x: 9.4; y: root.rise; width: 1.3; height: 25 - root.rise; radius: 0.6; color: root.bark; rotation: (root.index % 2 ? 5 : -6); transformOrigin: Item.Bottom; antialiasing: true }
    Item {
        id: flower
        x: 10; y: root.rise; width: 0; height: 0
        rotation: (root.index * 67) % 72 + 50 * (1 - root.way)
        ShaderEffect {
            x: -root.d / 2; y: x; width: root.d; height: width
            property var source: blossomPic
            property color bark: Qt.tint(Painted.tones[1], Qt.alpha(Painted.sky[2], 0.3))
            property color mid: Qt.tint(Painted.tones[1], Qt.alpha(Painted.tones[2], 0.35 + 0.42 * root.way))
            property color light: Qt.tint(Painted.tones[1], Qt.alpha(Qt.tint(Painted.tones[2], Qt.rgba(1, 1, 1, 0.55 * Math.max(0, root.way))), 0.62 + 0.36 * Math.min(1, root.way)))
            fragmentShader: Quickshell.shellPath("shaders/lock-blossom.frag.qsb")
        }
        Image { id: blossomPic; visible: false; source: Quickshell.shellPath("assets/painted/lock-blossom.png"); smooth: true; mipmap: true }
        Repeater { model: 5
            Item { required property int index; rotation: index * 72 + 36; opacity: Math.max(0, root.way * 2 - 1)
                Rectangle { x: -0.6; y: -root.d * 0.17; width: 1.2; height: 1.2; radius: 0.6; color: Theme.gold; antialiasing: true } } }
        Rectangle { x: -width / 2; y: x; width: 1.4 + 1.2 * Math.max(0, root.way); height: width; radius: width / 2; color: Theme.gold; opacity: 0.45 + 0.55 * root.way; antialiasing: true }
    }
    // the petal that lets go
    Rectangle {
        id: petal
        property real p: 1
        visible: p < 1; width: 5.4; height: 3; radius: 1.5; antialiasing: true; color: Painted.tones[2]
        x: 8 - 9 * p + 3.5 * Math.sin(p * 7); y: root.rise + 4 + 34 * p * p; rotation: 30 + 300 * p
        opacity: Math.min(1, p * 8) * (1 - p) * 1.3
        transform: Scale { origin.y: 1.5; yScale: 0.4 + 0.6 * Math.abs(Math.cos(petal.p * 7)) }
        NumberAnimation { id: fall; target: petal; property: "p"; from: 0; to: 1; duration: Motion.pace(2100) }
    }
}
