import "."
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
        source: Qt.resolvedUrl("LockContent.qml")
        onLoaded: {
            item.active = Qt.binding(function() { return root.shown })
            item.status = Qt.binding(function() { return root._status })
            item.submitted.connect(function() { root._status = Config.t("lock.checking"); previewClose.restart() })
        }
    }
    property string _status: ""
    // in preview, "unlock" just closes after a beat (no auth)
    Timer { id: previewClose; interval: 500; onTriggered: { root._status = ""; root.close() } }

    Item {
        anchors.fill: parent
        focus: root.shown
        Keys.onPressed: function(e) { if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true } }
    }
}
