import "."
import ".."
import QtQuick
import Quickshell

// A single blossom: a bud (0), or open with a golden light in it (1). It opens and closes; one that closes lets a petal go.
// In the notification journal: open for what is not read yet, and for the chosen filter.
Item {
    id: root
    property real open: 0
    property real size: 20                   // across, when it is open
    property int turn: 0                     // so that no two look alike
    property real show: 1                    // 0..1 while the journal comes
    property bool falls: true
    property real time: 0
    width: 0; height: 0
    property real way: open
    Behavior on way { enabled: Motion.on; NumberAnimation { duration: Motion.pace(900); easing.type: Easing.InOutSine } }
    property real was: open
    onOpenChanged: { if (falls && Motion.on && was >= 1 && open < 1 && visible) fall.restart(); was = open }
    readonly property real now: way * Math.max(0, Math.min(1, show * 1.6 - 0.6))      // first it is there, then it opens
    // its light
    ShaderEffect { x: -width / 2; y: x; width: root.size * 2.0; height: width; opacity: 0.85 * root.now; visible: opacity > 0.01; fragmentShader: Quickshell.shellPath("shaders/note-light.frag.qsb"); property color light: Theme.gold }
    NoteBlooms {
        x: -width / 2; y: x; width: root.size * 1.2; height: width; visible: root.show > 0
        kind: 3; flowers: [[0, 0, root.size * 1.06, root.turn % 2, root.turn * 5 - 180, 0]]; open: 0.14 + 0.86 * root.now; clock: Math.min(1, root.show * 2.2); time: root.time
    }
    Rectangle { x: -width / 2; y: x; width: root.size * 0.11; height: width; radius: width / 2; color: Theme.gold; opacity: 0.75 * (1 - root.now) * Math.min(1, root.show * 2); visible: opacity > 0.01; antialiasing: true }      // a bud has a spark in it
    Rectangle {
        id: petal
        property real p: 1
        visible: p < 1; width: 5.4; height: 3; radius: 1.5; antialiasing: true; color: Painted.tones[2]
        x: -2 - 9 * p + 3.5 * Math.sin(p * 7); y: 4 + 40 * p * p; rotation: 30 + 300 * p
        opacity: Math.min(1, p * 8) * (1 - p) * 1.3
        transform: Scale { origin.y: 1.5; yScale: 0.4 + 0.6 * Math.abs(Math.cos(petal.p * 7)) }
        NumberAnimation { id: fall; target: petal; property: "p"; from: 0; to: 1; duration: Motion.pace(2600) }
    }
}
