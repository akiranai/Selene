pragma Singleton
import QtQuick

// Tracks which bar slider-flyout is open (vol / mic / bright) and where its icon sits, so
// the BarFlyout surface can render the right slider under the right icon. Hover-driven with
// an 180 ms close grace so the cursor can travel from the icon to the flyout without it
// snapping shut (the bar icon and the flyout both call open()/requestClose()).
QtObject {
    id: mgr
    property string active: ""     // "" | "vol" | "mic" | "bright"
    property real   anchorX: 0      // screen-x of the icon centre
    property var    screen: null

    function open(name, x, scr) { closeTimer.stop(); anchorX = x; screen = scr; active = name }
    function cancelClose() { closeTimer.stop() }
    function requestClose() { closeTimer.restart() }
    function closeNow() { closeTimer.stop(); active = "" }

    property Timer closeTimer: Timer { interval: 180; onTriggered: mgr.active = "" }
}
