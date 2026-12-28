import "."
import QtQuick

// EngravedTitle — a panel title set in the engraved cartouche (pointed lozenge ends, double rule)
// with a glint at each point, and an optional letter-spaced subtitle beneath.
Item {
    id: root
    property string text: ""
    property string subtitle: ""
    property int titleSize: 20
    property color titleColor: Ornaments.pale
    implicitWidth: Math.max(cart.width, sub.implicitWidth)
    implicitHeight: 40 + (subtitle ? 26 : 0)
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
        color: root.titleColor
        font.family: Theme.fontSerif; font.pixelSize: root.titleSize
    }
    Glint { anchors.horizontalCenter: cart.left; anchors.horizontalCenterOffset: 4; anchors.verticalCenter: cart.verticalCenter; size: 8; seed: 11 }
    Glint { anchors.horizontalCenter: cart.right; anchors.horizontalCenterOffset: -4; anchors.verticalCenter: cart.verticalCenter; size: 8; seed: 17 }
    Text { textFormat: Text.PlainText
        id: sub
        visible: root.subtitle !== ""
        anchors.top: cart.bottom; anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.subtitle
        color: Theme.textSecondary
        font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 3.2
    }
}
