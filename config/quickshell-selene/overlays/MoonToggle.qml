import ".."
import QtQuick

// MoonToggle — the one switch of the shell: off is a thin pale crescent, on is the full moon
// (the shadow disc slides off its face). `tint` is the light it takes when full.
Item {
    id: root
    property bool value: false
    property bool live: true
    property color tint: Theme.gold
    property real lit: value ? 1 : 0
    signal toggled(bool v)
    width: 24; height: 24
    Behavior on lit { enabled: Motion.on; NumberAnimation { duration: Theme.durMed; easing.type: Easing.InOutCubic } }
    Rectangle { anchors.centerIn: parent; width: parent.width + 10; height: width; radius: width / 2; color: root.tint; opacity: 0.16 * root.lit }
    Rectangle {
        anchors.fill: parent; radius: width / 2; z: 1; color: "transparent"
        border.color: root.lit > 0.5 || area.containsMouse ? root.tint : Theme.tint(root.tint, 0.45); border.width: 1
    }
    // the face, with the shadow disc cut out of it (a clip would cut along a square)
    Canvas {
        id: face
        anchors.fill: parent; antialiasing: true
        readonly property color ink: Qt.tint(Theme.tint(Theme.moonstone, 0.55), Theme.tint(root.tint, root.lit))
        readonly property real slide: 4 + root.lit * (width + 2)
        onInkChanged: requestPaint()
        onSlideChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"), r = width / 2; c.reset()
            c.beginPath(); c.arc(r, r, r - 0.5, 0, 2 * Math.PI); c.fillStyle = Theme.ink; c.fill()
            c.beginPath(); c.arc(r, r, r - 0.5, 0, 2 * Math.PI); c.clip()
            c.beginPath(); c.rect(0, 0, width, height); c.arc(r + slide, r, r, 0, 2 * Math.PI, true); c.fillRule = Qt.OddEvenFill; c.fillStyle = ink; c.fill()
        }
    }
    MouseArea { id: area; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; enabled: root.live
                cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.value) }
}
