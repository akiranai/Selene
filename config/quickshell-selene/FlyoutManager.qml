pragma Singleton
import "."
import QtQuick

// Which slider hangs below the bar (vol, mic, bright: overlays/BarFlyout.qml) and under which icon. It follows the pointer: a hand that
// only passes over the icons opens nothing, and there is time to go from the icon down to the slider.
QtObject {
    id: mgr
    property string active: ""     // "" | "vol" | "mic" | "bright"
    property real   anchorX: 0      // the middle of the icon on its screen
    property var    screen: null
    property real   foot: 0         // the lower edge of the open slider in its layer (which begins below the bar)
    property var    asked: null     // { name, x, scr }: the icon the pointer rests on

    function open(name, x, scr) {
        closeTimer.stop()
        if (PopoverManager.active !== "" || TrayMenuState.open) return
        asked = { name: name, x: x, scr: scr }
        if (active !== "") take(); else dwell.restart()
    }
    function take() { if (!asked) return; anchorX = asked.x; screen = asked.scr; active = asked.name }
    function cancelClose() { closeTimer.stop() }
    function requestClose(name) {      // an icon the pointer left may not close the next one's
        if (!name || asked && asked.name === name) dwell.stop()
        if (!name || name === active) closeTimer.restart()
    }
    function closeNow() { closeTimer.stop(); dwell.stop(); active = "" }

    // how far the wheel was turned over something, in whole steps (a notch is 120): the small steps of a fine wheel or a touchpad add up
    property real turned: 0
    property string turning: ""
    function steps(what, wheel, size) {
        if (turning !== what) { turning = what; turned = 0 }
        turned += wheel.angleDelta.y; var n = Math.trunc(turned / size); turned -= n * size; return n
    }
    // over an icon or its slider: 5 % for each notch, like the keys
    function nudge(name, wheel) {
        var n = steps(name, wheel, 24), S = LunarConsoleState; if (n === 0) return
        if (name === "vol") S.setVolume(S.volume + n / 100); else if (name === "mic") S.setMic(S.micLevel + n / 100); else S.setBrightness(S.brightness + n)
    }

    property Timer dwell: Timer { interval: 120; onTriggered: mgr.take() }
    property Timer closeTimer: Timer { interval: 180; onTriggered: mgr.active = "" }
}
