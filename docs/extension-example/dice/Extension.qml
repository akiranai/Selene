import QtQuick

// Dice — a small extension showing all three places: a chip in the bar, results in the launcher
// ("d20", "2d6"), and a disc. Copy the folder to ~/.config/selene/extensions/ and turn it on in
// Settings, Orbit. `selene` is given by Selene: colours, fonts, exec, notify, openDisc, closeDisc.
QtObject {
    id: ext
    required property var selene
    property string title: "Dice"
    property int last: 0

    function roll(n, sides) { var t = 0; for (var i = 0; i < n; i++) t += 1 + Math.floor(Math.random() * sides); last = t; return t }

    // launcher: called at each key; return [{title, subtitle, icon}] quickly
    function search(q) {
        var m = /^(\d?)d(\d{1,3})$/i.exec(q); if (!m || +m[2] < 2) return []
        return [{ title: "Roll " + (m[1] || 1) + "d" + m[2], subtitle: "Dice", icon: "⚄", n: +(m[1] || 1), sides: +m[2] }]
    }
    function run(item) { selene.notify("Dice", item.title + ": " + roll(item.n, item.sides)) }

    property Component chip: Text {
        text: "⚄ " + (ext.last || "–"); color: ext.selene.gold; font.family: ext.selene.font; font.pixelSize: 12
        TapHandler { onTapped: ext.selene.openDisc("dice") }
    }
    property Component disc: Item {
        focus: true
        Keys.onSpacePressed: ext.roll(1, 20)
        Column {
            anchors.centerIn: parent; spacing: 24
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ext.last || "–"; color: ext.selene.gold; font.family: ext.selene.serif; font.pixelSize: 96 }
            Row { spacing: 10
                Repeater { model: [4, 6, 8, 12, 20]
                    Rectangle { required property int modelData; width: 56; height: 34; radius: 17; color: ext.selene.panel; border.color: ext.selene.gold
                        Text { anchors.centerIn: parent; text: "d" + parent.modelData; color: ext.selene.text; font.family: ext.selene.font; font.pixelSize: 13 }
                        TapHandler { onTapped: ext.roll(1, parent.modelData) } } } }
        }
    }
}
