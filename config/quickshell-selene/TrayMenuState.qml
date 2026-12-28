pragma Singleton
import "."
import QtQuick

// The menu of a tray icon that is open now: an app's own menu (DBus), shown by overlays/TrayMenu.qml under the icon that was pressed.
QtObject {
    property var  handle: null     // DBusMenuHandle of the tray item
    property real anchorX: 0        // the middle of the icon on its screen
    property var  screen: null
    property bool open: false
    property real foot: 0            // its lower edge while it is open, in its layer (which begins below the bar)
    signal called()                  // by an icon, also while the menu of another one is open

    function openAt(h, x, scr) {
        if (open && h === handle && scr === screen) { close(); return }
        ModalState.leave(); FlyoutManager.closeNow(); PopoverManager.close()
        handle = h; anchorX = x; screen = scr; open = true; called()
    }
    function close() { open = false }
}
