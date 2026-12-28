import "."
import ".."
import QtQuick
import Quickshell
import Quickshell.Wayland

// While an area is filmed: its four corners, in the colour of the light in the bar. Four tiny windows just outside of it, so that they
// are not in the film, and nothing lies over the screen.
Variants {
    model: CaptureState.filmed ? [0, 1, 2, 3] : []
    PanelWindow {
        id: win
        required property int modelData
        readonly property bool right: modelData % 2 === 1
        readonly property bool low: modelData > 1
        readonly property var f: CaptureState.filmed || { screen: "", x: 0, y: 0, w: 0, h: 0 }
        Component.onCompleted: { var n = f.screen; screen = Quickshell.screens.find(function(s) { return s.name === n }) || Quickshell.screens[0] }
        color: "transparent"
        anchors { top: true; left: true }
        margins { left: Math.round(right ? f.x + f.w - 11 : f.x - 7); top: Math.round(low ? f.y + f.h - 11 : f.y - 7) }
        implicitWidth: 18; implicitHeight: 18
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "selene:capture-marks"
        mask: Region {}
        component Line: Rectangle { color: Theme.rose; border.width: 0 }
        Rectangle { x: 0; y: win.low ? 13 : 0; width: 18; height: 5; color: Theme.tint(Theme.void_, 0.45) }
        Rectangle { x: win.right ? 13 : 0; y: 0; width: 5; height: 18; color: Theme.tint(Theme.void_, 0.45) }
        Line { x: 1; y: win.low ? 14 : 1; width: 16; height: 3 }
        Line { x: win.right ? 14 : 1; y: 1; width: 3; height: 16 }
    }
}
