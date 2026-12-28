import ".."
import QtQuick

// PageTurn — one page gives way to the next: the old one leaves in 90 ms, swap() puts the new one in its place, and that comes in 180 ms
// with a small way from the side one went to: go(1, 0) next, go(-1, 0) back, go(0, 1) down. While the old one is still leaving, another go()
// changes nothing: swap() then takes the newest. dip() is for typing: the page changes at once and its light only sinks a little, so that
// it can be read from letter to letter. The page has `opacity: turn.light` and stands turn.dx, turn.dy beside its place.
SequentialAnimation {
    id: turn
    property real light: 1
    property real dx: 0
    property real dy: 0
    property int side: 0
    property int deep: 0
    property bool leaving: false
    signal swap()
    function go(h, v) { side = h; deep = v; if (!Motion.on) { leaving = true; now() } else if (!leaving) { leaving = true; restart() } }
    function now() { if (leaving) { leaving = false; swap() } stop(); light = 1; dx = 0; dy = 0 }          // at once: a key wants to work with the new page
    function dip() { if (leaving) return; stop(); swap(); dx = 0; dy = 0; if (Motion.on) { light = Math.min(light, 0.4); rise.restart() } else light = 1 }
    property Animation rise: NumberAnimation { target: turn; property: "light"; to: 1; duration: 180; easing.type: Easing.OutCubic }
    onStarted: rise.stop()
    NumberAnimation { target: turn; property: "light"; to: 0; duration: 90; easing.type: Easing.InOutSine }
    ScriptAction { script: { turn.leaving = false; turn.swap(); turn.dx = 14 * turn.side; turn.dy = 14 * turn.deep } }
    ParallelAnimation {
        NumberAnimation { target: turn; property: "light"; to: 1; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: turn; property: "dx"; to: 0; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: turn; property: "dy"; to: 0; duration: 180; easing.type: Easing.OutCubic }
    }
}
