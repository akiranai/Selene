import ".."
import "../.."
import QtQuick

// from … to …: two times of the day, `keys` their names in selene.json
SetRow {
    id: tm
    holds: true
    side: times.width + 14
    implicitHeight: Math.max(44, wordsEnd + 12)
    words.y: (height - wordsEnd) / 2
    Row { id: times; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
        Repeater { model: tm.keys
            Row { id: one; required property string modelData; required property int index; spacing: 8
                Text { visible: one.index > 0; text: "–"; anchors.verticalCenter: parent.verticalCenter; color: Theme.textSecondary; font.pixelSize: Theme.cfs(13) }
                Field { id: at; width: Theme.cfs(Config.barClock24 ? 62 : 88); mono: true; live: tm.live; opacity: 1
                        value: Config.hm(Config[one.modelData]); clean: at.time; onGiven: function(t) { if (t !== Config[one.modelData]) Config.put(one.modelData, t) } } } } }
}
