import ".."
import "../.."
import QtQuick

// keycap chain for the Raccourcis chapter
Rectangle {
    property string text: ""; property int kind: 0
    height: 18; radius: 4; width: Math.max(20, kc.implicitWidth + 12)
    color: kind===0 ? Theme.void_ : kind===2 ? Theme.tint(Theme.indigo, 0.6) : Theme.indigo
    border.width: 1
    border.color: kind===0 ? Theme.tint(Theme.gold, 0.78) : kind===2 ? Theme.tint(Theme.cyan, 0.51) : Theme.crystal
    Text { textFormat: Text.PlainText; id: kc; anchors.centerIn: parent; text: parent.text; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Bold
           color: parent.kind===0 ? Theme.gold : parent.kind===2 ? Theme.tint(Theme.cyan, 0.78) : Theme.starlight }
}
