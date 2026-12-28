import ".."
import "../.."
import QtQuick

// a small picture of a wallpaper (still or live), with a caption if there is one; ✕ on hover
Rectangle {
    id: wt
    property string path: ""; property string caption: ""; property bool sel: false
    property var known: []         // the live wallpapers there are: [{ id, title, preview }]
    property bool keepable: false  // has a ✕
    property bool stop: true
    property bool marked: false
    signal act(); signal drop()
    function press() { act() }
    function erase() { if (keepable && path) drop() }
    readonly property var weItem: WallpaperState.live(path) ? known.find(function(w) { return w.id === wt.path.slice(3) }) : null
    width: 104; height: caption ? 76 : 60; radius: 8; color: Theme.indigo; border.width: sel ? 2 : 1; border.color: sel ? Theme.accent : wtH.hovered ? Theme.tint(Theme.gold, 0.6) : Theme.panelBorder
    Image { x: 2; y: 2; width: parent.width - 4; height: 56; fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; sourceSize.width: 208
            source: WallpaperState.painted(wt.path) ? WallpaperState.preview(wt.path) : wt.weItem ? (wt.weItem.preview ? "file://" + wt.weItem.preview : "") : wt.path && !WallpaperState.live(wt.path) ? "file://" + wt.path : "" }
    Text { visible: !wt.path; text: "+"; anchors.horizontalCenter: parent.horizontalCenter; y: 18; color: Theme.textSecondary; font.pixelSize: Theme.cfs(18) }
    Text { textFormat: Text.PlainText; anchors { bottom: parent.bottom; bottomMargin: 2; horizontalCenter: parent.horizontalCenter } width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: wt.caption; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
    HoverHandler { id: wtH }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wt.act() }
    Rectangle { visible: wt.keepable && wt.path !== "" && (wtH.hovered || wt.marked); width: 18; height: 18; radius: 9; color: Theme.tint(Theme.void_, 0.85); anchors { right: parent.right; top: parent.top; margins: 4 }
                Text { anchors.centerIn: parent; text: "✕"; color: Theme.moonstone; font.pixelSize: Theme.textXS }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wt.drop() } }
}
