import ".."
import "../.."
import Quickshell
import QtQuick

// a picture of your own: how it looks, its path, a way to look for it, ✕
SetRow {
    id: pa
    property var ctl
    property string value: "" + (now || "")
    function put(t) { give(t.replace(/^~(?=\/)/, Quickshell.env("HOME"))) }
    holds: true
    implicitHeight: line.y + line.height + (lost.visible ? lost.height + 4 : 0) + 6
    Row { id: line; y: pa.wordsEnd + 6; width: parent.width; spacing: 8
        Image { id: pic; visible: pa.value !== "" && status !== Image.Error; width: 96; height: 34; fillMode: Image.PreserveAspectCrop; clip: true; asynchronous: true; smooth: true; sourceSize.width: 192; source: Config.fileUrl(pa.value); anchors.verticalCenter: parent.verticalCenter }
        SelButton { id: look; anchors.verticalCenter: parent.verticalCenter; label: Config.t("control.skyBrowse"); onAct: pa.ctl.pickPicture(pa.key) }
        Field { anchors.verticalCenter: parent.verticalCenter; width: Math.max(80, parent.width - (pic.visible ? pic.width + 8 : 0) - look.width - (off.visible ? off.width + 8 : 0) - 8); mono: true; path: true; value: pa.value; place: Config.t("control.none"); onGiven: function(t) { pa.put(t) } }
        SelButton { id: off; visible: pa.value !== ""; anchors.verticalCenter: parent.verticalCenter; label: "✕"; tint: Theme.rose; onAct: pa.put("") }
    }
    Text { id: lost; visible: pa.value !== "" && pic.status === Image.Error; y: line.y + line.height + 4; textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: Config.t("control.noPicture"); color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
}
