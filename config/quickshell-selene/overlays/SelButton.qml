import ".."
import QtQuick

// SelButton — the one button of the shell: an engraved tab with a hairline frame; `on` strikes it
// in the tint. Every panel uses it (AlmanacPanels, CaptureCard, Prisme, Vision, Welcome, Settings).
//   on      the chosen one of a group, or the main action      quiet  no fill until hovered
//   tint    the metal: gold, or rose for "delete" and "stop"   size   height before the text scale
Rectangle {
    id: root
    property string label: ""
    property bool on: false
    property bool quiet: false
    property bool live: true              // false: greyed out, clicks ignored
    property color tint: Theme.gold
    property int size: 24
    property int pad: 11                  // on each side of the words
    readonly property alias hovered: area.containsMouse
    signal act()
    width: text.implicitWidth + 2 * pad; height: Theme.cfs(size)
    radius: Theme.radiusTab
    opacity: live ? 1 : 0.4
    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
    // two numbers glide, not the colours: an animated colour stands still for as long as a palette changes
    property real struck: on ? 1 : 0
    property real near: hovered ? 1 : 0
    Behavior on struck { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
    Behavior on near { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t) }
    color: mix(mix(Theme.tint(Theme.ink, quiet ? 0 : 0.6), Theme.tint(tint, area.pressed ? 0.30 : 0.18), near), tint, struck)
    border.color: Theme.tint(tint, 0.4 + 0.6 * Math.max(struck, near)); border.width: 1
    Text { textFormat: Text.PlainText
        id: text
        anchors.centerIn: parent
        text: root.label
        color: root.struck > 0.4 ? Theme.ink : Theme.moonstone
        font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Math.round(root.size / 2)); font.weight: root.on ? Font.Bold : Font.Normal
    }
    MouseArea { id: area; anchors.fill: parent; enabled: root.live; hoverEnabled: true; cursorShape: root.live ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: root.act() }
}
