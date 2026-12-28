import "."
import ".."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Safe, non-locking preview of the lock screen (LockContent) for development. Renders the exact
// visual stack in an ordinary Overlay surface — NO WlSessionLock, NO PAM — so it can never lock
// you out. Toggle with `qs ipc -c selene call lockpreview toggle`; Escape (or any password
// submit) closes it. Lets the visuals be verified/screenshotted without engaging the real lock.
PanelWindow {
    id: root
    visible: shown
    property bool shown: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:lockpreview"
    exclusiveZone: -1

    IpcHandler {
        target: "lockpreview"
        function toggle(): void { root.shown ? root.close() : root.open() }
        function open(): void { root.open() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "lockpreview" && root.shown) root.close()
        }
    }
    function open() { ModalState.requestOpen("lockpreview"); shown = true; if (faceLoader.item) faceLoader.item.focusField() }
    function close() { ModalState.released("lockpreview"); shown = false }

    // Load via URL Loader (not a bare `LockContent {}`) — Quickshell's dir-scan does not always
    // expose newly-added sibling files as type names; Loader-by-URL is reliable.
    Loader {
        id: faceLoader
        anchors.fill: parent
        active: root.shown   // a whole lock screen, animating: only exists while it is being previewed
        source: Qt.resolvedUrl("LockContent.qml")
        onLoaded: {
            item.active = Qt.binding(function() { return root.shown })
            item.status = Qt.binding(function() { return root._status })
            item.submitted.connect(function() { root._status = Config.t("lock.checking"); previewClose.restart() })
            item.unlocking = Qt.binding(function() { return root._leaving })
        }
    }
    property string _status: ""
    property bool _leaving: false
    property double _since: 0
    Timer { id: previewGone; interval: 340; onTriggered: { root._since = Date.now(); letGo.start() } }      // as LockScreen does
    Timer { id: letGo; interval: 8; repeat: true; triggeredOnStart: true; onTriggered: {
        if (!Painted.covered && Date.now() - root._since < 860) return
        stop(); root._leaving = false; root.close(); Painted.released() } }
    // in preview, "unlock" just closes after a beat (no auth)
    Timer { id: previewClose; interval: 300; onTriggered: { root._status = ""; root._leaving = true; previewGone.restart(); Sounds.play("unlock") } }

    Item {
        anchors.fill: parent
        focus: root.shown
        Keys.onPressed: function(e) { if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true } }
    }
}
