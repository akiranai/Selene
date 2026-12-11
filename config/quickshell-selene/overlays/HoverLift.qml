import "."
import ".."   // shell-root module — resolves Motion/Theme from any subdir
import QtQuick

// Standard row/cell hover treatment — soft accent fill + hairline rim (the
// TrayMenu idiom) plus an animated `lift` scale the host binds to. Fill the
// interactive item with it; it stays behind the content.
//
//   HoverLift { id: lifter; tint: Theme.crystal }
//   scale: lifter.lift
//
// Rows want the rounded-rect glow, not HoverHalo's circle (that's for pips).
Item {
    id: root
    property color tint: Theme.gold
    property real  liftTo: 1.04
    property real  fillAlpha: 0.10
    property real  rimAlpha: 0.32
    property real  radius: 8
    property bool  pressed: false
    readonly property bool hovered: hh.hovered

    property real lift: hh.hovered ? (pressed ? liftTo * 0.985 : liftTo) : 1.0
    Behavior on lift { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    anchors.fill: parent
    z: -1
    HoverHandler { id: hh }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, hh.hovered ? root.fillAlpha : 0)
        border.width: 1
        border.color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, hh.hovered ? root.rimAlpha : 0)
        Behavior on color        { enabled: Motion.on; ColorAnimation { duration: 140 } }
        Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 140 } }
    }
}
