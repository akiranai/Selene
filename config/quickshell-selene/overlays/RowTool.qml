import ".."
import QtQuick

// RowTool — a small round button at the end of a row (code, pin, change, delete): a drawn sign that is there while the row is marked.
Item {
    id: tool
    property string sign
    property color tint: Theme.gold
    property bool full: false              // the sign is filled
    property bool on: true                 // to be seen
    property bool lit: false               // the keys are on it
    signal act()
    width: Theme.cfs(23); height: width
    enabled: on; opacity: on ? 1 : 0
    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
    Rectangle { anchors.fill: parent; radius: width / 2; color: tool.tint
        opacity: over.pressed ? 0.34 : over.containsMouse || tool.lit ? 0.22 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 110 } } }
    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: tool.sign; color: tool.tint; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(16); font.variableAxes: ({ "FILL": tool.full ? 1 : 0 }); renderType: Text.CurveRendering }
    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tool.act() }
}
