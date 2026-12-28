import "."
import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell.Hyprland
import Quickshell.Wayland._Screencopy

// Live/frozen window preview — the arcanum card's "art window". This file is
// the ONLY consumer of the private Quickshell.Wayland._Screencopy module and
// is always instantiated through a Loader: if a future Quickshell renames or
// drops the module, the Loader errors out and the cards gracefully keep the
// icon-in-crystal look instead of breaking the whole switcher.
//
// Policy: only the focused card moves (one stream); everyone else
// holds the frame captured when the host appeared. hasContent gates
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
    property bool plain: false        // only the picture, at once: whoever asks for it draws the rest (IdleCards)

    readonly property bool showing: prev.hasContent && revealed && win !== null

    // Many tiled windows can squeeze one to nothing (Hyprland then reports a size below zero), and asking
    // for a picture of it ends the whole shell with a Wayland protocol error. So: known size first, then ask.
    // 1 has a size, 0 squeezed or no window, -1 not known yet. One binding on purpose: split up, every window
    // counted as fine for a moment before its size was looked up.
    readonly property int fit: {
        if (!win) return 0
        var t = Hyprland.toplevels ? Hyprland.toplevels.values : []
        for (var i = 0; i < t.length; i++) if (t[i].wayland === win) {
            var s = t[i].lastIpcObject ? t[i].lastIpcObject.size : undefined
            return s === undefined ? -1 : s[0] >= 16 && s[1] >= 16 ? 1 : 0
        }
        return -1
    }
    onFitChanged: if (fit < 0) Hyprland.refreshToplevels()      // nobody asks for the size of a new window

    // Pictures are asked for from the event loop, never in the middle of a signal: a window that has just closed is
    // still in every list while it says so, and asking for its picture at that moment ends the whole shell.
    readonly property var want: revealed && fit === 1 ? win : null      // not before the host is there: until then the sizes may be old
    readonly property bool wantLive: sel && visible && revealed
    onWantChanged: Qt.callLater(ask)
    function ask() {
        if (!root) return                // the card may be no more
        if (prev.captureSource !== want) prev.captureSource = want      // brings its first picture by itself
    }
    // The chosen card shows what its window does now: thirty pictures a second, as films have, not one at every frame
    // of a quick screen (`live: true`). It costs less, and it matters when a program ends by itself: a request that
    // reaches Hyprland after its window has gone ends the whole shell, so the fewer the better.
    Timer { interval: 33; repeat: true; running: root.wantLive && prev.hasContent; triggeredOnStart: true; onTriggered: prev.captureFrame() }
    onWinChanged: _tries = 0

    // A recording ends for good when its window changes size at that moment: only a new source starts another one.
    // Windows that cannot be shown stop after 6 tries and keep the icon-in-crystal fallback.
    property int _tries: 0
    Timer {
        interval: 250 * (1 + root._tries); repeat: true
        running: root.revealed && root.win !== null && !prev.hasContent && root._tries < 6
        onTriggered: { root._tries++; if (root.fit < 0) Hyprland.refreshToplevels(); else { prev.captureSource = null; prev.captureSource = root.want } }
    }

    Item {
        id: masked
        anchors.fill: parent
        layer.enabled: opacity > 0 && !root.plain          // the mask stays until the picture has gone, or the dark foot below shows as a square
        layer.effect: OpacityMask { maskSource: root.cardMode ? maskImg : rectMask }
        opacity: root.plain ? 1 : root.showing ? 0.9 * root.dim : 0
        scale: root.showing || root.plain ? 1.0 : 1.06            // iris-settle on reveal
        Behavior on opacity { enabled: Motion.on && !root.plain; NumberAnimation { duration: Motion.pace(220) } }
        Behavior on scale { enabled: Motion.on && !root.plain; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }

        ScreencopyView {
            id: prev
            paintCursor: false
            // landscape window fills the hex width in the upper-middle band;
            // the crystal's points keep showing the nebula beneath
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.cardMode ? parent.height * 0.44 : parent.height * 0.5) - height / 2
            width: parent.width
            height: sourceSize.width > 0
                ? Math.min(parent.height * (root.cardMode ? 0.9 : 1.0), width * sourceSize.height / sourceSize.width)
                : parent.height * 0.6
            constraintSize: Qt.size(width, height)
            // A whole window in a small card: read straight, only four points of fifty reach the screen and every
            // letter turns to gravel. So it is halved once and then made small through ever smaller copies.
            readonly property real much: sourceSize.width / Math.max(1, width)
            layer.enabled: hasContent && much > 1.5 && !root.plain
            layer.smooth: true; layer.mipmap: true
            layer.textureSize: Qt.size(Math.ceil(sourceSize.width / 2), Math.ceil(sourceSize.height / 2))
        }
        // bottom scrim — keeps the icon badge & sigil legible over the capture
        Rectangle {
            visible: root.cardMode
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * 0.38
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Theme.tint(Theme.void_, 0.80) }
            }
        }
    }
    Image {
        id: maskImg
        visible: false
        anchors.fill: parent
        source: root.maskUrl
        sourceSize: Qt.size(237, 456); mipmap: true      // as the other masks of the cards; its own size = the file read anew at every step while a card grows
    }
    Rectangle {
        id: rectMask
        visible: false
        anchors.fill: parent
        radius: root.rectRadius
        color: "#ffffff"
    }
}
