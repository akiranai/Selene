pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io

// Sleep timer — armed from the PowerMenu's minuterie sub-mode, displayed live on
// the bar (a waning moon) and on the power disc (closing countdown ring). Lives in
// a singleton so the countdown survives the menu closing and the bar can cancel it.
// A plain QML Timer (not systemd-run): cancellation is a property write, and the state must be held
// for the two live displays anyway. It counts on the wall clock, and the end is kept in the session's
// runtime folder, so a restart of the shell does not lose it. An end that passed while the PC was
// asleep, or the shell away, is dropped: nobody expects the PC to turn off minutes after waking it.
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

    property double end: 0
    function arm(act, minutes) {
        action = act === "poweroff" ? "poweroff" : "suspend"; totalSec = Math.round(minutes * 60); remaining = totalSec; end = Date.now() + totalSec * 1000
        armed = true; keep.setText(JSON.stringify({ action: action, total: totalSec, end: end }))
    }
    function cancel() { armed = false; totalSec = 0; remaining = 0; end = 0; keep.setText("") }
    property FileView keep: FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-sleeptimer.json"; printErrors: false; blockLoading: true
        Component.onCompleted: {
            var k; try { k = JSON.parse(text()) } catch (e) { return }
            if (!k || !(k.end > Date.now())) return
            root.action = k.action === "poweroff" ? "poweroff" : "suspend"; root.totalSec = k.total; root.end = k.end
            root.remaining = Math.ceil((k.end - Date.now()) / 1000); root.armed = true
        }
    }
    function mmss() { var m = Math.floor(remaining / 60), s = remaining % 60; return m + ":" + ("0" + s).slice(-2) }

    property Timer _tick: Timer {
        interval: 1000; repeat: true; running: root.armed
        onTriggered: {
            if (!root.armed) return   // a queued tick after cancel() must never fire the action
            root.remaining = Math.max(0, Math.ceil((root.end - Date.now()) / 1000))
            if (root.remaining <= 0) {
                var act = root.action, late = Date.now() - root.end > 60000
                root.cancel()
                if (late) return
                Quickshell.execDetached(["systemctl", act])
            }
        }
    }
}
