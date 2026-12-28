import ".."
import QtQuick

// A quiet dark ground behind words that lie on the clockwork: put it inside the Text (it draws behind it), lake only.
Rectangle {
    property color ground: Painted.sky[0]
    z: -1; visible: Config.menuScene !== "nebula" && parent && parent.width > 0
    anchors.centerIn: parent
    width: parent ? parent.width + 16 : 0; height: parent ? parent.height + 4 : 0
    radius: height / 2; antialiasing: true
    color: Qt.rgba(ground.r, ground.g, ground.b, 0.74)
    border.width: 1; border.color: Theme.tint(Theme.gold, 0.20)
}
