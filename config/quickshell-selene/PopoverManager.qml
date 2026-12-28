pragma Singleton
import "."
import QtQuick

// Which small window below the bar is open (overlays/StatusPopovers.qml) and over which icon it stands. Only one thing hangs from
// the bar at a time: such a window, the menu of a tray icon (TrayMenuState), or a slider (FlyoutManager).
QtObject {
    readonly property var kinds: ["wifi", "bt", "audio", "battery", "keyboard", "devices", "hidden", "drive", "claude"]
    property string active: ""
    property real   anchorX: 0         // the middle of the icon on its screen; -1: no icon, the window stands in the middle
    property var    bars: []           // the bar windows: a click on another icon belongs to the open window too
    property var    screen: null       // the monitor whose icon was pressed
    property real   foot: 0            // the lower edge of the open window in its layer (which begins below the bar): notifications make room for it

    function open(name, x, scr) {
        if (kinds.indexOf(name) < 0) return
        ModalState.leave(); FlyoutManager.closeNow(); TrayMenuState.close()
        anchorX = x; screen = scr; active = name
    }
    function close() { active = "" }
    function toggle(name, x, scr) { if (active === name) close(); else open(name, x, scr) }
}
