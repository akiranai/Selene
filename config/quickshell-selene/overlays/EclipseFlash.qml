import "."
import ".."
import QtQuick

// Eclipse close flash — a gold ring that rides the collapsing disc rim,
// flaring as it meets the centre moon. Centre it on the disc and drive
// `glow` (0→1→0 during the close animation) and `discP` (the disc's live
// collapse progress 0..1, scaling the rim diameter). Alive only while
// glow > 0, so it costs nothing outside the close.
Item {
    id: root
    property real glow: 0
    property real discP: 0
    property real rim: 516       // full rim diameter
    property real minD: 86       // where the ring stops (the moon)
    visible: glow > 0.01 && Config.menuScene === "nebula"     // on the lake the water closes it

    Rectangle {
        anchors.centerIn: parent
        property real d: Math.max(root.minD, root.rim * root.discP)
        width: d; height: d; radius: d / 2
        color: "transparent"
        border.width: 1 + 7 * root.glow
        border.color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.8 * root.glow)
    }
    Rectangle {
        anchors.centerIn: parent
        property real d: root.minD * 0.62 + root.minD * 0.38 * root.glow
        width: d; height: d; radius: d / 2
        color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.3 * root.glow)
    }
}
