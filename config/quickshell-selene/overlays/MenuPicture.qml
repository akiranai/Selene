import "."
import ".."
import Quickshell
import QtQuick

// Behind every menu, when Settings say so: a picture of one's own in the place of the lake (shaders/menu-picture.frag). It comes from the
// clock and goes back into it as the water does, never brighter than the words on it can bear, and darker still under the clock.
Item {
    id: pic
    property var hour: null                  // SkyHours: the light on its edge while it comes
    property real leanX: 0
    property real leanY: 0
    property point disc: Qt.point(0.5, 0.5)
    property real discRadius: 0.30           // in heights
    property real flood: 1                   // 0 nothing .. 1 it is everywhere
    readonly property bool lost: src.status === Image.Error
    function again() { src.source = ""; src.source = Qt.binding(function() { return Painted.menuPicture }) }

    Image { id: src; visible: false; mipmap: true; asynchronous: true; sourceSize.width: 3840; source: Painted.menuPicture }
    Image { id: noiseSrc; visible: false; asynchronous: true; source: Quickshell.shellPath("assets/painted/noise.png") }
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Quickshell.shellPath("shaders/menu-picture.frag.qsb")
        property var source: src
        property var greys: noiseSrc
        property real there: src.status === Image.Ready ? 1 : 0
        Behavior on there { enabled: Motion.on; NumberAnimation { duration: 420; easing.type: Easing.InOutSine } }
        property real flood: pic.flood
        property real gain: Math.max(0.4, Math.min(1.6, Config.menuPictureBright))
        property size res: Qt.size(width, height)
        property point lean: Qt.point(pic.leanX, pic.leanY)
        readonly property real asp: width / Math.max(1, height)
        readonly property real shape: src.implicitWidth / Math.max(1, src.implicitHeight)
        property size crop: Qt.size(Math.min(1, asp / shape), Math.min(1, shape / asp))      // fill the screen, keep the proportions
        readonly property int level: Math.max(0, Math.round(Math.log2(Math.max(1, src.implicitWidth) / 7)))
        property vector4d coarse: Qt.vector4d(Math.max(1, Math.floor(src.implicitWidth / (1 << level))), Math.max(1, Math.floor(src.implicitHeight / (1 << level))), level, 0)
        property vector4d calm: Qt.vector4d(pic.disc.x, pic.disc.y, pic.discRadius, 1)
        property color skyTop: Painted.sky[0]
        property color skyLow: Painted.sky[1]
        property color light: Painted.tones[2]
        property color auroraLow: pic.hour ? pic.hour.hem : Painted.sky[3]
    }
}
