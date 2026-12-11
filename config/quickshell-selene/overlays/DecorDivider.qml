import "."
import QtQuick

// Decorative section divider. Give it a width; height adapts to the active style.
//   engraved (default): a fine engraved rule with fading ends and a tick track, a jewelled
//     medallion at its centre holding tonight's real moon phase.
//   classic: the decor pack's divider.png when present, else the 1px hairline, as before.
Item {
    id: root
    property bool forceClassic: false
    readonly property bool engraved: Ornaments.engraved && !forceClassic
    readonly property string url: engraved ? "" : Config.decorUrl("divider")
    property color hairline: Theme.panelBorder
    implicitHeight: engraved ? 28 : (url !== "" ? 14 : 1)

    // ── engraved ──
    Engraved {
        visible: root.engraved
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 16
        piece: "divider-rule"; mode: "three"; border: 70
    }
    Engraved {
        visible: root.engraved
        anchors.centerIn: parent
        width: 96; height: 28
        piece: "divider-medallion"
    }
    MoonMark {
        visible: root.engraved
        anchors.centerIn: parent
        size: 14
        phase: Ornaments.today
    }

    // ── classic ──
    Image {
        anchors.centerIn: parent
        width: parent.width; height: 14
        source: root.url
        visible: root.url !== ""
        asynchronous: true; smooth: true
        fillMode: Image.PreserveAspectFit
        sourceSize.height: 28   // decode near display size (2x for sharpness), not the full PNG
        opacity: 0.85
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 1
        color: root.hairline
        visible: !root.engraved && root.url === ""
    }
}
