pragma Singleton
import QtQuick

// Holds the currently-open system-tray context menu (the SNI DBus menu an app provides —
// Ouvrir / Fermer / Quitter …). The bar sets it on right-click; the TrayMenu surface renders
// it via a QsMenuOpener, Selene-themed.
QtObject {
    property var  handle: null     // DBusMenuHandle of the tray item
    property real anchorX: 0        // screen-x of the clicked tray icon
    property var  screen: null
    property bool open: false

    function openAt(h, x, scr) { handle = h; anchorX = x; screen = scr; open = true }
    function close() { open = false }
}
