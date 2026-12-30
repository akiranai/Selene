import "."
import QtQuick

// EngravedTitle — a panel title set in the engraved cartouche (pointed lozenge ends, double rule)
// with a glint at each point.
Item {
    id: root
    property string text: ""
    implicitWidth: cart.width
    implicitHeight: 40
    width: implicitWidth; height: implicitHeight

    Engraved {
        id: cart
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(120, title.implicitWidth + 2 * 52); height: 40
        mode: "three"; border: 44; piece: "cartouche"
    }
    Text { textFormat: Text.PlainText
        id: title
        anchors.centerIn: cart
        anchors.verticalCenterOffset: 1
        text: root.text
        color: Ornaments.pale
        font.family: Theme.fontSerif; font.pixelSize: 20
    }
    Glint { anchors.horizontalCenter: cart.left; anchors.horizontalCenterOffset: 4; anchors.verticalCenter: cart.verticalCenter; size: 8; seed: 11 }
    Glint { anchors.horizontalCenter: cart.right; anchors.horizontalCenterOffset: -4; anchors.verticalCenter: cart.verticalCenter; size: 8; seed: 17 }
}
