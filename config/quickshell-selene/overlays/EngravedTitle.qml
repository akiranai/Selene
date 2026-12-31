import "."
import QtQuick

// EngravedTitle — a panel title set in the engraved cartouche (pointed lozenge ends, double rule) with a glint at each point.
// The picture is a tone map; shaders/engrave-tint.frag gives it the gold of the palette, so the accent recolours it live.
Item {
    id: root
    property string text: ""
    implicitWidth: cart.width
    implicitHeight: 40
    width: implicitWidth; height: implicitHeight

    Item {
        id: cart
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(120, title.implicitWidth + 2 * 52); height: 40
        layer.enabled: root.visible
        layer.smooth: true
        layer.effect: ShaderEffect {
            property color deep: Ornaments.deep
            property color body: Ornaments.gold
            property color hi:   Ornaments.hi
            property color pale: Ornaments.pale
            fragmentShader: Qt.resolvedUrl("../shaders/engrave-tint.frag.qsb")
        }
        BorderImage {
            anchors.fill: parent
            source: Ornaments.url("cartouche")
            smooth: true; asynchronous: true
            border.left: 44; border.right: 44
            horizontalTileMode: BorderImage.Round      // the rule between the ends is repeated, never stretched
        }
    }
    Text { textFormat: Text.PlainText
        id: title
        anchors.centerIn: cart
        anchors.verticalCenterOffset: 1
        text: root.text
        color: Ornaments.pale
        font.family: Theme.fontSerif; font.pixelSize: 20
    }
    Glint { anchors.horizontalCenter: cart.left; anchors.horizontalCenterOffset: 4; anchors.verticalCenter: cart.verticalCenter; seed: 11 }
    Glint { anchors.horizontalCenter: cart.right; anchors.horizontalCenterOffset: -4; anchors.verticalCenter: cart.verticalCenter; seed: 17 }
}
