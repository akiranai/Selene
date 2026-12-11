import "."
import QtQuick

// Engraved — one gold piece of the engraved set, tinted from Theme (Ornaments.deep/gold/hi/pale)
// by shaders/engrave-tint.frag. The baked file is a tone map, so the accent recolours it live.
//   mode "image": a single picture (2x pieces: give the DISPLAY size; the file downsamples)
//   mode "nine":  nine-patch frame, edges tiled (Round) so tick spacing never stretches;
//                 the art extends `margin` px beyond the item (bloom + rule sit on the edge)
//   mode "three": horizontal three-slice (dividers, cartouches); height = the piece's height
Item {
    id: root
    property string piece: ""
    property string mode: "image"
    property int border: 0
    property real margin: 0
    property string tile: "round"     // round: tiles rescale to fit a whole count (frames);
                                      // repeat: tiles keep their size, crisp ticks (strips)
    readonly property color tintDeep: Ornaments.deep
    readonly property color tintGold: Ornaments.gold
    readonly property color tintHi:   Ornaments.hi
    readonly property color tintPale: Ornaments.pale
    readonly property real artWidth: art.width
    readonly property string url: piece ? Ornaments.url(piece) : ""

    Item {
        id: art
        anchors.fill: parent
        anchors.margins: -root.margin
        layer.enabled: root.url !== "" && root.visible
        layer.smooth: true
        layer.effect: ShaderEffect {
            property color deep: root.tintDeep
            property color body: root.tintGold
            property color hi:   root.tintHi
            property color pale: root.tintPale
            fragmentShader: Qt.resolvedUrl("../shaders/engrave-tint.frag.qsb")
        }
        Image {
            anchors.fill: parent
            visible: root.mode === "image"
            source: visible ? root.url : ""
            smooth: true; mipmap: true; asynchronous: true
        }
        BorderImage {
            anchors.fill: parent
            visible: root.mode !== "image"
            source: visible ? root.url : ""
            smooth: true; asynchronous: true
            border.left: root.border; border.right: root.border
            border.top: root.mode === "nine" ? root.border : 0
            border.bottom: root.mode === "nine" ? root.border : 0
            horizontalTileMode: root.tile === "repeat" ? BorderImage.Repeat : BorderImage.Round
            verticalTileMode: root.mode !== "nine" ? BorderImage.Stretch
                              : (root.tile === "repeat" ? BorderImage.Repeat : BorderImage.Round)
        }
    }
}
