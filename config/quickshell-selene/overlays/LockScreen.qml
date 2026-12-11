import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pam
import QtQuick

// Selene lock screen — "Direction E · Dock + Chibi" design. A real
// ext-session-lock surface (WlSessionLock) that secures the session, rendering the shared
// LockContent visuals (nebula + stars + chibi + clock + weather + login).
//
// SECURITY (fixes the two flaws that retired the previous WlSessionLock per phase-2-audit):
//   • Root is a Scope so the `lock` IpcHandler registers even while unlocked (an IpcHandler
//     nested in a not-yet-locked WlSessionLock never instantiates).
//   • There is NO unlock IPC. The session releases ONLY on PamResult.Success. Engaging the
//     lock (`qs ipc -c selene call lock lock`) is harmless; nothing dismisses it but PAM.
//   • QS 0.3.0: WlSessionLock.unlock() throws at runtime — release via `locked = false`.
//
// Triggered by `loginctl lock-session` → hypridle `lock_cmd = qs ipc -c selene call lock lock`
// (SUPER+L, the idle timeout, and before-sleep all route through there).
Scope {
    id: root

    property string status: ""
    property bool   failed: false
    property bool   unlocking: false
    property string _pw: ""
    signal cleared()        // surfaces wipe their field + shake on a rejected attempt

    function authenticate(pw) {
        if (pam.active || pw === "") return
        root._pw = pw
        root.failed = false
        root.status = Config.t("lock.checking")
        pam.start()
    }

    // `engaged` drives a Loader that builds a FRESH WlSessionLock each cycle. Re-locking a spent
    // WlSessionLock (after a prior unlock) renders black/dead in QS 0.3.0, so we destroy the old
    // object after every unlock and create a new one on the next engage.
    property bool engaged: false

    // Crash-recovery sentinel: a flag file written when the compositor confirms the lock is engaged
    // and removed when it confirms unlocked, so it tracks the REAL lock state. If qs crashes while
    // locked, the compositor keeps the session locked (ext-session-lock) but `engaged` resets to
    // false on the auto-restart — without this we'd never rebuild the password surface (TTY escape).
    // Lives in $XDG_RUNTIME_DIR (tmpfs): survives a qs crash within the session, gone on fresh login
    // (so a normal boot is never spuriously locked).
    readonly property string lockFlag: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-locked"
    property FileView lockFlagFile: FileView {
        path: root.lockFlag
        onLoaded:     root.engaged = true   // flag present at startup → a crash left us mid-lock → re-lock
        onLoadFailed: {}                     // no flag → start unlocked (normal boot / clean restart)
    }

    IpcHandler {
        target: "lock"
        // Engage the lock. Resets transient auth state first — otherwise `unlocking` left true by
        // the previous unlock would fade the new surface's content to invisible (blank lock).
        // Idempotent: if already engaged, this is a no-op (the Loader is up).
        // NO hide/unhide — dismissal is PAM-only by design.
        function lock(): void {
            root.unlocking = false; root.status = ""; root.failed = false; root._pw = ""
            root.engaged = true
        }
        function state(): string { return (lockLoader.item && lockLoader.item.locked) ? "locked" : "unlocked" }
    }

    // Pre-warm the chibi PNG frames at startup (and whenever the chibi changes), so the GIF
    // shows instantly when the lock engages. The extraction script is idempotent (re-runs are
    // cheap), and LockContent runs it again on show — finding the frames already current.
    Process {
        id: chibiWarm
        command: ["bash", Quickshell.shellPath("scripts/lock-chibi-frames.sh"), Config.lockChibi]
    }
    Component.onCompleted: if (Config.lockChibi !== "") chibiWarm.running = true
    Connections {
        target: Config
        function onLockChibiChanged() { if (Config.lockChibi !== "") chibiWarm.running = true }
    }

    PamContext {
        id: pam
        config: "login"
        user: Quickshell.env("USER")

        onResponseRequiredChanged: if (responseRequired) respond(root._pw)
        onCompleted: function(result) {
            root._pw = ""
            if (result === PamResult.Success) {
                root.status = ""
                root.unlocking = true
                ModalState.dawn++          // the bar replays its staggered awakening
                releaseTimer.start()
            } else {
                root.status = (result === PamResult.MaxTries) ? Config.t("lock.maxtries") : Config.t("lock.wrong")
                root.failed = true
                root.cleared()
            }
        }
        onError: function(message) {
            root._pw = ""
            root.status = Config.t("lock.autherr")
            root.failed = true
            root.cleared()
        }
    }
    // Release sequence after a correct password: fade (unlocking), drop locked=false for a clean
    // unlock, then — once the compositor confirms unlocked — destroy the lock object so the next
    // engage builds a fresh one. We NEVER destroy while still locked (that would strand the lock).
    Timer { id: releaseTimer; interval: 340; onTriggered: { if (lockLoader.item) lockLoader.item.locked = false; teardownFallback.restart() } }
    Timer { id: teardown;     interval: 80;  onTriggered: root.engaged = false }
    // Fallback: if the compositor never confirms unlocked (onLockStateChanged → teardown never fires),
    // force the spent lock object down so the NEXT lock builds a fresh one (a reused spent WlSessionLock
    // renders black). Safe to destroy here: it only ever starts AFTER releaseTimer requested locked=false,
    // so it can never strand a still-locked surface. Redundant no-op when the normal teardown ran.
    Timer { id: teardownFallback; interval: 1200; onTriggered: root.engaged = false }

    Loader {
        id: lockLoader
        active: root.engaged
        sourceComponent: lockComponent
    }

    Component {
        id: lockComponent

        WlSessionLock {
            id: sessionLock
            locked: true                       // engage immediately when the Loader builds this

            onLockStateChanged: {
                console.log("[Selene lock] locked =", locked, "secure =", secure)
                if (locked) {
                    Quickshell.execDetached(["touch", root.lockFlag])   // mark locked for crash-recovery
                    root.status = ""; root.failed = false; root.unlocking = false; WeatherData.fetch()
                } else {
                    Quickshell.execDetached(["rm", "-f", root.lockFlag])  // unlocked → clear the sentinel
                    teardown.start()           // confirmed unlocked → safe to destroy this object
                }
            }

            surface: Component {
                WlSessionLockSurface {
                    id: surf
                    color: Theme.void_

                    // Load the visuals via a URL Loader, NOT a bare `LockContent {}`. Inside a
                    // WlSessionLock.surface Component, file-level type names (import "." siblings,
                    // and even qmldir module types) do not resolve — only Loader-by-URL is reliable.
                    Loader {
                        id: faceLoader
                        anchors.fill: parent
                        source: Qt.resolvedUrl("LockContent.qml")
                        onLoaded: {
                            item.active    = Qt.binding(function() { return sessionLock.locked })
                            item.unlocking = Qt.binding(function() { return root.unlocking })
                            item.status    = Qt.binding(function() { return root.status })
                            item.failed    = Qt.binding(function() { return root.failed })
                            item.submitted.connect(function() { root.authenticate(item.password) })
                            item.focusField()
                        }
                    }
                    Connections {
                        target: root
                        function onCleared() {
                            if (faceLoader.item) { faceLoader.item.clearField(); faceLoader.item.doShake() }
                        }
                    }
                }
            }
        }
    }
}
