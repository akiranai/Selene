import ".."
import "../.."
import Quickshell
import QtQuick

// a picture of your own: its path, a way to look for it, ✕; `shows` is the picture seen now
SetRow {
    id: pa
    property var ctl
    property string kind: key                      // for ctl.pickSky
    property string shows: Config.fileUrl(value)
    property string value: "" + (now || "")
    property string place: Config.t("control.none")
    signal given(string t)
    function put(t) { given(t.replace(/^~(?=\/)/, Quickshell.env("HOME"))) }
    onGiven: function(t) { if (key) give(t) }
    holds: true
    implicitHeight: line.y + line.height + (lost.visible ? lost.height + 4 : 0) + 6
    Row { id: line; y: pa.wordsEnd + 6; width: parent.width; spacing: 8
        Image { id: pic; visible: pa.shows !== "" && status !== Image.Error; width: 96; height: 34; fillMode: Image.PreserveAspectCrop; clip: true; asynchronous: true; smooth: true; sourceSize.width: 192; source: pa.shows; anchors.verticalCenter: parent.verticalCenter }
        SelButton { id: look; anchors.verticalCenter: parent.verticalCenter; label: Config.t("control.skyBrowse"); onAct: pa.ctl.pickSky(pa.kind) }
        Field { anchors.verticalCenter: parent.verticalCenter; width: Math.max(80, parent.width - (pic.visible ? pic.width + 8 : 0) - look.width - (off.visible ? off.width + 8 : 0) - 8); mono: true; path: true; value: pa.value; place: pa.place; onGiven: function(t) { pa.put(t) } }
        SelButton { id: off; visible: pa.value !== ""; anchors.verticalCenter: parent.verticalCenter; label: "✕"; tint: Theme.rose; onAct: pa.put("") }
    }
    Text { id: lost; visible: pa.value !== "" && pic.status === Image.Error; y: line.y + line.height + 4; textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: Config.t("control.noPicture"); color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
}
