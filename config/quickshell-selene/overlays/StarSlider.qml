import ".."
import QtQuick

// StarSlider — the one straight slider of the shell: an engraved rail, lit up to the value, which
// is a star. `value` runs 0…1; `glide` lets the star travel when the value changes by itself.
Item {
    id: root
    property real value: 0
    property color tint: Theme.gold
    property bool glide: false
    property bool wheel: false            // scroll to nudge (off inside a scrolling page)
    property real shown: Math.max(0, Math.min(1, value))
    readonly property alias pressed: area.pressed
    signal moved(real v)
    implicitHeight: 18
    Behavior on shown { enabled: Motion.on && root.glide && !area.pressed; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
    Rectangle {
        id: rail
        anchors { left: parent.left; leftMargin: 9; right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }      // half a star of room, so it is never cut at the ends
        height: 2; radius: 1; color: Theme.tint(Theme.moonstone, 0.15)
        Rectangle { height: parent.height; radius: 1; width: rail.width * root.shown
                    gradient: Gradient { orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.tint(root.tint, 0.45) }
                        GradientStop { position: 1; color: root.tint } } }
        Rectangle { width: 22; height: 22; radius: 11; color: root.tint; opacity: area.containsMouse || area.pressed ? 0.32 : 0.18
                    x: rail.width * root.shown - width / 2; y: (parent.height - height) / 2
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } } }
        Text { textFormat: Text.PlainText; text: "✦"; color: Qt.tint(Theme.moonstone, Theme.tint(root.tint, 0.35)); font.pixelSize: 17
               x: rail.width * root.shown - width / 2; y: (parent.height - height) / 2 }
    }
    MouseArea {
        id: area
        anchors { fill: parent; topMargin: -3; bottomMargin: -3 }
        hoverEnabled: true; preventStealing: true; cursorShape: Qt.PointingHandCursor
        function at(x) { root.moved(Math.max(0, Math.min(1, (x - rail.x) / Math.max(1, rail.width)))) }
        onPressed: function(e) { at(e.x) }
        onPositionChanged: function(e) { if (pressed) at(e.x) }
        onWheel: function(e) { if (root.wheel) root.moved(Math.max(0, Math.min(1, root.value + (e.angleDelta.y > 0 ? 0.04 : -0.04)))); else e.accepted = false }
    }
}
