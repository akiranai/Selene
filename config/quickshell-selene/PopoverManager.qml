pragma Singleton
import QtQuick

// Tracks which single status popover is open (wifi / bt / audio) and where its
// originating bar pip sits, so only one is ever open and the anchor tail points
// at the right pip. The bar calls toggle(); the StatusPopover surface binds to this.
QtObject {
    property string active: ""        // "" | "wifi" | "bt" | "audio"
    property real   anchorX: 0         // screen-x of the pip centre (for the tail)
    property var    screen: null       // the monitor whose bar pip was clicked

    function open(name, x, scr) { anchorX = x; screen = scr; active = name }
    function close() { active = "" }
    function toggle(name, x, scr) {
        if (active === name) close()
        else open(name, x, scr)
    }
}
