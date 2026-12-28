import ".."
import "../.."
import QtQuick

// rows that stay folded away until they are wanted
Column {
    id: fold
    property string label: ""
    property string hint: ""
    property bool open: false
    default property alias rows: body.data
    width: parent ? parent.width : 360
    Rectangle {
        property bool stop: true
        property bool marked: false
        readonly property string label: fold.label        // the search comes here
        function press() { fold.open = !fold.open }
        width: parent.width; height: said.height + 16; radius: Theme.radiusSm
        color: fold.open || touch.containsMouse ? Theme.tint(Theme.gold, 0.08) : Theme.tint(Theme.indigo, 0.5); border.width: 1; border.color: fold.open || touch.containsMouse ? Theme.tint(Theme.gold, 0.55) : Theme.panelBorder
        Text { id: arrow; x: 12; y: 8; text: "›"; rotation: fold.open ? 90 : 0; color: Theme.gold; font.pixelSize: Theme.cfs(14); Behavior on rotation { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } } }
        Column { id: said; x: 30; y: 8; width: parent.width - 42
            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: fold.label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
            Text { textFormat: Text.PlainText; width: parent.width; wrapMode: Text.WordWrap; visible: text !== ""; text: fold.hint; color: Theme.tint(Theme.mist, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) } }
        MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.press() }
    }
    Item {
        width: parent.width; height: fold.open ? body.height + 12 : 0; visible: height > 0; clip: height < body.height + 12
        Behavior on height { enabled: Motion.on; NumberAnimation { duration: Theme.durMed; easing.type: Easing.InOutCubic } }
        Column { id: body; y: 10; width: parent.width; spacing: 8 }
    }
}
