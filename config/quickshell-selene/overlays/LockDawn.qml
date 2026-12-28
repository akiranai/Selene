import "."
import ".."
import Quickshell
import Quickshell.Wayland
import QtQuick

// Before the lock is seen, the night closes over a still picture of the desktop (Painted.shut()). And
// after the lock has let go: the night of the lock screen parts from the moon outwards and the real
// desktop comes through. Click-through, no keyboard, gone after about a second and a half. It protects nothing
// and is only started once the password was right (LockContent, Painted.parted()).
Variants {
    id: root
    model: Quickshell.screens
    delegate: PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        property bool shown: false
        property real p: 0
        property real swell: 0        // the moon brightens here exactly as on the lock, so either may be in front
        property bool handover: false
        visible: shown || shutting || Painted.locked
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "selene:lockdawn"
        Connections { target: Painted; function onParted() { shut.stop(); win.shutting = false; win.p = 0; win.swell = 0; win.handover = false; win.drawn = 0; win.shown = true; open.stop(); swell.restart() }
                      function onReleased() { if (win.shown) { win.handover = true; open.restart() } } }
        // ── locking ──
        property bool shutting: false
        property bool pictured: false
        property bool late: false     // a very busy machine, no picture in time: the night closes over the dark. Not sooner: until the lock is drawn, Hyprland shows the desktop without this layer
        property real left: 1         // the still picture goes just before the end: the last gap fills with the lock screen beneath
        property real veil: 1         // then the light round that gap goes; both were cut in one frame
        Connections { target: Painted
            function onFreeze() { open.stop(); shut.stop(); lift.stop(); win.shown = false; win.swell = 0; win.p = win.left = win.veil = 1; win.pictured = win.late = false; win.shutting = true }
            function onUnfreeze() { shut.stop(); if (win.shutting && win.p < 0.07) lift.restart(); else win.shutting = false }
            function onLockedChanged() { if (Painted.locked && win.shutting) { win.late = !win.pictured; shut.restart() } } }
        SequentialAnimation { id: shut
            ParallelAnimation {
                NumberAnimation { target: win; property: "p"; from: 0.77; to: 0.06; duration: 1080 }      // only the part that is seen, at an even pace
                SequentialAnimation { PauseAnimation { duration: 860 } NumberAnimation { target: win; property: "left"; to: 0; duration: 220; easing.type: Easing.InOutSine } }
            }
            PauseAnimation { duration: 40 }
            ScriptAction { script: Painted.open() }
        }
        SequentialAnimation { id: lift
            NumberAnimation { target: win; property: "veil"; to: 0; duration: 220; easing.type: Easing.OutCubic }
            ScriptAction { script: win.shutting = false }
        }
        Loader {
            anchors.fill: parent
            opacity: win.left
            active: win.shutting
            sourceComponent: ScreencopyView { id: photo
                captureSource: win.modelData; live: false; paintCursor: false
                property int drawn: 0
                Connections { target: photo.Window.window; enabled: photo.hasContent && photo.drawn < 2
                    function onFrameSwapped() { if (++photo.drawn === 2) { win.pictured = true; Painted.still(win.modelData.name) } } }
            }
        }
        Rectangle { anchors.fill: parent; color: Painted.sky[0]; visible: win.shutting && win.late; opacity: win.left }
        // two whole frames with everything in place, then this screen is covered
        property int drawn: 0
        readonly property bool whole: shown && scene.item !== null && scene.item.whole
        Connections { target: scene.Window.window; enabled: win.whole && win.drawn < 3
            function onFrameSwapped() { if (++win.drawn === 3) Painted.cover(win.modelData.name, true) } }
        NumberAnimation { id: swell; target: win; property: "swell"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }
        SequentialAnimation { id: open
            PauseAnimation { duration: 20 }
            NumberAnimation { target: win; property: "p"; from: 0; to: 1; duration: 1050; easing.type: Easing.InOutSine }
            PauseAnimation { duration: 290 }      // the last dust
            ScriptAction { script: { win.shown = false; Painted.leave(win.modelData.name, null) } }
        }
        Loader {
            id: scene
            anchors.fill: parent
            active: win.shown || win.shutting
            sourceComponent: Item {
                // its own pieces are there, and what only the lock shows (fireflies, hint, the sleeper's reflection) has faded
                readonly property bool whole: leaving.ready && win.swell > 0.97
                // unseen (but drawn, so everything is loaded) until then; without this one empty frame showed
                opacity: win.shutting ? win.veil : win.handover || whole ? 1 : 0.004
                PaintedNight { anchors.fill: parent; dawn: win.swell; open: win.p }
                LockFarewell { id: leaving; anchors.fill: parent; show: Painted.farewells[win.modelData.name] || null }
            }
        }
    }
}
