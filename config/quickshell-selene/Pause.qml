import QtQuick

// A timer that other things are bound to: `on` from begin() until it has rung, also when it is begun again meanwhile.
// A Timer's own `running` says "no" for a moment at every restart(), and once more just before its signal: whatever is
// bound to that blinks, and one such blink ended the whole shell (a live picture of a window that was just closing).
Timer {
    property bool on: false
    function begin() { on = true; restart() }
    function end() { on = false; stop() }
    onTriggered: on = false
}
