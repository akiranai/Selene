import "."
import QtQuick

// Panel decor — corner accents for panels that keep their own border (Journal, Sigils, Prisme,
// OSD, BarSlider).
//   engraved (default): a star glint at each corner (twinkling, out of step) — the engraved set's
//     corner furniture without a second frame.
//   classic: the decor pack's corner filigrees (corner-filigree.png) as before; nothing when the
//     pack has none.
Item {
    id: root
    property real cornerSize: 56
    property real inset: 4
    property bool forceClassic: false
    readonly property bool engraved: Ornaments.engraved && !forceClassic
    readonly property string cornerUrl: engraved ? "" : Config.decorUrl("corner-filigree")
    readonly property int glintSize: cornerSize < 30 ? 5 : 8

    Glint { visible: root.engraved; x: root.inset - width / 2 + 1; y: root.inset - height / 2 + 1; size: root.glintSize + (root.glintSize === 8 ? 4 : 3); seed: 2 }
    Glint { visible: root.engraved; x: parent.width - root.inset - width / 2 - 1; y: root.inset - height / 2 + 1; size: root.glintSize; seed: 5 }
    Glint { visible: root.engraved; x: parent.width - root.inset - width / 2 - 1; y: parent.height - root.inset - height / 2 - 1; size: root.glintSize + (root.glintSize === 8 ? 4 : 3); seed: 8 }
    Glint { visible: root.engraved; x: root.inset - width / 2 + 1; y: parent.height - root.inset - height / 2 - 1; size: root.glintSize; seed: 12 }

    component Filigree: Image {
        width: root.cornerSize; height: root.cornerSize
        source: root.cornerUrl
        visible: root.cornerUrl !== ""
        asynchronous: true; smooth: true; mipmap: true
        sourceSize: Qt.size(width, height)
        opacity: 0.85
    }

    Filigree { anchors { top: parent.top; left: parent.left; margins: root.inset } }
    Filigree { rotation: 90;  anchors { top: parent.top; right: parent.right; margins: root.inset } }
    Filigree { rotation: 180; anchors { bottom: parent.bottom; right: parent.right; margins: root.inset } }
    Filigree { rotation: 270; anchors { bottom: parent.bottom; left: parent.left; margins: root.inset } }
}
