pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io

// Sleep timer — armed from the PowerMenu's minuterie sub-mode, displayed live on
// the bar (OrbitStat arc) and on the power disc (closing countdown ring). Lives in
// a singleton so the countdown survives the menu closing and the bar can cancel it.
// A plain QML Timer (not systemd-run): cancellation is a property write, and the
// state must be held for the two live displays anyway. Caveat: the tick doesn't run
// across an EXTERNAL suspend — on resume the remaining time continues from where it
// stopped rather than jumping ahead.
QtObject {
    id: root

    // arm/cancel from keybinds and scripts: qs ipc -c selene call sleeptimer arm suspend 30
    property IpcHandler _ipc: IpcHandler {
        target: "sleeptimer"
        function arm(act: string, minutes: real): void { root.arm(act, minutes) }
        function cancel(): void { root.cancel() }
        function state(): string { return root.armed ? (root.action + " " + root.mmss()) : "idle" }
    }

    property bool   armed: false
    property string action: "suspend"        // "suspend" | "poweroff"
    property int    totalSec: 0
    property int    remaining: 0
    readonly property real frac: totalSec > 0 ? remaining / totalSec : 0

    function arm(act, minutes) { action = act; totalSec = Math.round(minutes * 60); remaining = totalSec; armed = true }
    function cancel() { armed = false; totalSec = 0; remaining = 0 }
    function mmss() { var m = Math.floor(remaining / 60), s = remaining % 60; return m + ":" + ("0" + s).slice(-2) }

    property Timer _tick: Timer {
        interval: 1000; repeat: true; running: root.armed
        onTriggered: {
            if (!root.armed) return   // a queued tick after cancel() must never fire the action
            root.remaining = root.remaining - 1
            if (root.remaining <= 0) {
                root.armed = false
                Quickshell.execDetached(["systemctl", root.action])
            }
        }
    }
}
