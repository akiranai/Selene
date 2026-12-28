import "."
import QtQuick
import QtQuick.Window

// Disc decor — file-based ornaments for the 520px disc family, loaded from the
// active decor pack (Config.decorPack → Config.decorUrl). Each slot is optional:
// a missing PNG simply renders nothing and the host keeps its procedural drawing.
//   rune-ring.png  — slow-rotating ring under the disc centre
//   disc-frame.png — full-disc frame; when present the host should hide its
//                    procedural gold rim (visible: decor.frameUrl === "")
Item {
    id: root
    property real discSize: 516
    property bool showRing: true    // a host with its own ring art (the launcher dial) turns these off
    property bool showFrame: true
    // an item stays `visible` inside a closed panel's window, so ask the window itself:
    // seven closed discs were spinning their rings all day
    readonly property bool onScreen: visible && (root.Window.window ? root.Window.window.visible : false)
    readonly property string ringUrl:  showRing ? Config.decorUrl("rune-ring") : ""
    readonly property string frameUrl: showFrame ? Config.decorUrl("disc-frame") : ""

    anchors.centerIn: parent
    width: discSize; height: discSize
    z: -1

    Image {
        anchors.centerIn: parent
        width: root.discSize * 0.85; height: width
        source: root.ringUrl
        visible: root.ringUrl !== ""
        asynchronous: true; smooth: true; mipmap: true
        sourceSize: Qt.size(width, height)
        opacity: 0.9
        RotationAnimation on rotation {
            running: Motion.on && root.onScreen && root.ringUrl !== ""
            loops: Animation.Infinite; from: 0; to: 360; duration: 180000
        }
    }
    Image {
        // 12% larger than the disc: the frame art bakes its rim AT the family
        // radius (258) and uses the margin for outward glow, knobs and finial
        anchors.centerIn: parent
        width: root.discSize * 1.12; height: width
        source: root.frameUrl
        visible: root.frameUrl !== ""
        asynchronous: true; smooth: true
        sourceSize: Qt.size(width, height)
    }
}
