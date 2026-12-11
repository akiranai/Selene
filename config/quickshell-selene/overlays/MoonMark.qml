import "."
import QtQuick

// MoonMark — a moon-phase mark from the engraved set (phase 0 new … 4 full … 7 waning crescent),
// optionally seated in an engraved well ring. Used for workspaces, toggles and dividers.
Item {
    id: root
    property int phase: 0
    property bool well: false
    property real size: 22
    readonly property string pieceUrl: Ornaments.url("moon-" + Math.max(0, Math.min(7, phase)))
    width: size; height: size

    Image {
        anchors.centerIn: parent
        width: root.size * (root.well ? 0.86 : 1.0); height: width
        source: root.pieceUrl
        smooth: true; mipmap: true; asynchronous: true
    }
    Engraved {
        anchors.centerIn: parent
        width: root.size * 1.36; height: width     // well-30's rim sits at its own edge
        visible: root.well
        piece: "well-30"
    }
}
