import ".."
import QtQuick
import QtQuick.Effects

// A soft dark breath behind words that stand on the scene itself, where the northern light may shine: put it inside the Text (it
// draws behind it). For a block of lines: in the first of them, with `block` the item that holds them all. For words on the
// clockwork: WordPlate.
RectangularShadow {
    property color ground: Painted.sky[0]
    property real strength: 0.62
    property Item block: null
    // as wide as the words themselves, where a text is wider than what it says
    width: block ? block.width : !parent ? 0 : parent.paintedWidth !== undefined ? Math.min(parent.width, parent.paintedWidth) : parent.width
    height: block ? block.height : parent ? parent.height : 0
    z: -1; visible: width > 16
    anchors.centerIn: block ? undefined : parent
    x: block && parent ? -parent.x : 0; y: block && parent ? -parent.y : 0
    radius: Math.min(height / 2, 24) + spread; spread: 5; blur: 30
    color: Qt.rgba(ground.r, ground.g, ground.b, strength)
}
