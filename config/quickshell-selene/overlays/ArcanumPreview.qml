import "."
import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell.Wayland._Screencopy

// Live/frozen window preview — the arcanum card's "art window". This file is
// the ONLY consumer of the private Quickshell.Wayland._Screencopy module and
// is always instantiated through a Loader: if a future Quickshell renames or
// drops the module, the Loader errors out and the cards gracefully keep the
// icon-in-crystal look instead of breaking the whole switcher.
//
// Policy: `live` only on the focused card (one live stream); everyone else
// holds the frame captured when the host appeared (snap()). hasContent gates
// everything — occluded/XWayland toplevels that won't export simply never
// reveal the preview.
Item {
    id: root
    property var win: null            // Wayland Toplevel (capture source)
    property bool sel: false          // focused card → live stream
    property bool revealed: false     // host raises this once the card settled
    property real dim: 1.0            // depth recession multiplier
    property url maskUrl              // hex alpha mask matching the card art...
    property real rectRadius: 0       // ...or, when maskUrl is empty, a plain
                                      // rounded-rect thumbnail (overview rows,
                                      // screensaver cards)
    readonly property bool cardMode: maskUrl != ""

    readonly property bool showing: prev.hasContent && revealed && win !== null

    function snap() { if (win) prev.captureFrame() }
    Component.onCompleted: snap()
    onWinChanged: { _tries = 0; snap() }  // win arrives via Binding after load
    onRevealedChanged: if (revealed) snap()

    // the compositor's screencopy context can lag behind the first snap() —
    // "Cannot capture frame, as no recording context is ready". Retry briefly
    // until a frame lands; unexportable toplevels stop after 6 tries and keep
    // the icon-in-crystal fallback.
    property int _tries: 0
    Timer {
        interval: 400; repeat: true
        running: root.revealed && root.win !== null && !prev.hasContent && root._tries < 6
        onTriggered: { root._tries++; root.snap() }
    }

    Item {
        id: masked
        anchors.fill: parent
        layer.enabled: root.showing
        layer.effect: OpacityMask { maskSource: root.cardMode ? maskImg : rectMask }
        opacity: root.showing ? 0.9 * root.dim : 0
        scale: root.showing ? 1.0 : 1.06            // iris-settle on reveal
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        ScreencopyView {
            id: prev
            captureSource: root.win
            live: root.sel && root.visible && root.revealed
            paintCursor: false
            // landscape window fills the hex width in the upper-middle band;
            // the crystal's points keep showing the nebula beneath
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.cardMode ? parent.height * 0.44 : parent.height * 0.5) - height / 2
            width: parent.width
            height: sourceSize.width > 0
                ? Math.min(parent.height * (root.cardMode ? 0.9 : 1.0), width * sourceSize.height / sourceSize.width)
                : parent.height * 0.6
            constraintSize: Qt.size(width, height)   // compositor-side downscale
        }
        // bottom scrim — keeps the icon badge & sigil legible over the capture
        Rectangle {
            visible: root.cardMode
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * 0.38
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0.024, 0.031, 0.094, 0.80) }
            }
        }
    }
    Image {
        id: maskImg
        visible: false
        anchors.fill: parent
        source: root.maskUrl
        sourceSize: Qt.size(width, height)
    }
    Rectangle {
        id: rectMask
        visible: false
        anchors.fill: parent
        radius: root.rectRadius
        color: "#ffffff"
    }
}
