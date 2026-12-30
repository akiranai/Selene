import "."
import ".."
import Quickshell
import Quickshell.Wayland
import QtQuick

// ExtensionDisc: the round plate an extension's `disc` is served on: frame, title, Esc to close.
PanelWindow {
    id: root
    visible: plate.there
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:extension"
    property bool shown: false                 // set after requestOpen: the lake must be there first, or it lies on top
    property bool gave: false                  // it made room for another window
    property string name: ""                   // stays while the plate goes
    onVisibleChanged: if (!visible) name = ""
    Connections { target: OrbitState; function onOpenNameChanged() {
        if (OrbitState.openName) { root.gave = false; root.name = OrbitState.openName; ModalState.requestOpen("extension"); root.shown = true; keys.forceActiveFocus() }
        else { ModalState.released("extension"); root.shown = false } } }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "extension" && root.shown) { root.gave = true; OrbitState.openName = "" } } }
    FocusScope {
        id: keys; anchors.fill: parent; enabled: root.shown
        Keys.onEscapePressed: OrbitState.openName = ""
        MouseArea { anchors.fill: parent; onClicked: OrbitState.openName = "" }
        Sheet {
            id: plate
            shown: root.shown; atOnce: root.gave
            readonly property real fit: Math.min(1, root.height / 640)
            x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2); width: 552; height: 552; radius: 276; scale: fit; frameOpacity: painted ? 0.9 : 0       // the earlier frames have corners
            EngravedTitle { anchors.horizontalCenter: parent.horizontalCenter; y: 56; text: { var x = OrbitState.loaded.find(function(l) { return l.name === root.name }); return x && x.item.title ? "" + x.item.title : root.name } }
            Item { anchors.centerIn: parent; anchors.verticalCenterOffset: 20; width: 380; height: 340; clip: true
                   Loader { anchors.fill: parent; focus: true; active: root.name !== ""; sourceComponent: root.name ? OrbitState.piece(root.name, "disc") : null } }
        }
    }
}
