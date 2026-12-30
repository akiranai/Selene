import "."
import ".."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Hyprland
import QtQuick

// Selene lock screen — "Direction E · Dock + Chibi" design. A real
// ext-session-lock surface (WlSessionLock) that secures the session, rendering the shared
// LockContent visuals (nebula + stars + chibi + clock + weather + login).
//
// SECURITY (fixes the two flaws that retired the previous WlSessionLock per phase-2-audit):
//   • Root is a Scope so the `lock` IpcHandler registers even while unlocked (an IpcHandler
//     nested in a not-yet-locked WlSessionLock never instantiates).
//   • There is NO unlock IPC. The session releases ONLY on PamResult.Success (the password, or
//     an enrolled finger through FingerUnlock when lockFingerprint is on). Engaging the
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
        if (patience.running || pw === "") return false
        pam.abort()              // only one that hangs can still be there
        root._pw = pw
        root.failed = false
        root.status = Config.t("lock.checking")
        pam.wait = ""
        if (!pam.start() && root._pw !== "") root._refuse(Config.t("lock.autherr"))      // no PAM file, no such user: Quickshell only writes it in its log
        return pam.active
    }
    function _refuse(words) {
        root._pw = ""
        root.status = words
        root.failed = true
        root.cleared()
        Sounds.play("wrong")
    }
    // A slow check is never cut off (a finger module in the same stack may wait 30 s for its finger). But after this time a new try takes the
    // place of one that hangs, else nobody could get in any more.
    Timer { id: patience; interval: 40000; running: pam.active }

    // `engaged` drives a Loader that builds a FRESH WlSessionLock each cycle. Re-locking a spent
    // WlSessionLock (after a prior unlock) renders black/dead in QS 0.3.0, so we destroy the old
    // object after every unlock and create a new one on the next engage.
    property bool engaged: false
    // Quickshell loads everything anew when a file of the shell changes (an update, git). That loses the lock, and the screen stays shut with
    // nothing to type into: so not while it is locked.
    onEngagedChanged: Quickshell.watchFiles = !engaged

    // Crash-recovery sentinel: a flag file written when the compositor confirms the lock is engaged
    // and removed when it confirms unlocked, so it tracks the REAL lock state. If qs crashes while
    // locked, the compositor keeps the session locked (ext-session-lock) but `engaged` resets to
    // false on the auto-restart — without this we'd never rebuild the password surface (TTY escape).
    // Lives in $XDG_RUNTIME_DIR (tmpfs): survives a qs crash within the session, gone on fresh login
    // (so a normal boot is never spuriously locked).
    readonly property string lockFlag: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-locked"
    property FileView lockFlagFile: FileView {
        path: root.lockFlag; printErrors: false      // mostly it is not there
        onLoaded:     { anyway.start(); covering.running = true }   // flag present at startup → a crash left us mid-lock → re-lock
        onLoadFailed: {}                     // no flag → start unlocked (normal boot / clean restart)
    }
    // Asked for at once, this lock would show the windows until it is drawn (lock-cover.sh). So first the cover, a hundredth of a second, then the
    // lock, and without the cover if that takes too long. When it is on, the cover goes.
    readonly property string cover: Quickshell.shellPath("scripts/lock-cover.sh")
    Process { id: covering; command: ["bash", root.cover, "on"]; onExited: if (anyway.running) { anyway.stop(); root.engaged = true } }
    Timer { id: anyway; interval: 400; onTriggered: { root.engaged = true; covering.running = false } }

    // Which keyboard layout is on, when there is more than one: in the wrong one the right password is refused, and nothing would say why.
    // Super+Alt+Space goes to the next one here too (keyboard-layout.sh). Japanese is none of them, it lies over the first layout, and here it is
    // switched off: it would compose the password and show it in its suggestions (lock.sh does the same, but not all that locks goes through there).
    property string layout: ""
    Process {
        id: layoutRead
        command: ["sh", "-c", '{ fcitx5-remote --check && timeout 1 fcitx5-remote -c; } >/dev/null 2>&1; exec bash "$HOME/.config/hypr/scripts/keyboard-layout.sh" --sign']
        stdout: StdioCollector { onStreamFinished: root.layout = text.trim() }
    }
    Timer { id: layoutSoon; interval: 60; running: root.engaged; onTriggered: if (layoutRead.running) restart(); else layoutRead.running = true }
    Connections { target: Hyprland; enabled: root.engaged; function onRawEvent(event) { if (event.name === "activelayout") layoutSoon.restart() } }
    // the switcher's own note, as in the bar: Hyprland says nothing about the first change after its list of layouts was another one
    FileView { path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-keyboard"; watchChanges: true; printErrors: false
               onFileChanged: { reload(); if (root.engaged) layoutSoon.restart() } }

    IpcHandler {
        target: "lock"
        // Engage the lock. Resets transient auth state first — otherwise `unlocking` left true by
        // the previous unlock would fade the new surface's content to invisible (blank lock).
        // Idempotent: if already engaged, this is a no-op (the Loader is up).
        // NO hide/unhide — dismissal is PAM-only by design.
        function lock(): void {
            if (root.unlocking) { root.relock = true; return }   // mid-release: lock again once it is down
            if (root.engaged) { if (root.held) { stale.again = true; stale.running = true } return }      // on already, or only believed to be
            root.unlocking = false; root.status = ""; root.failed = false; root._pw = ""
            if (letIn.running) return
            if (!Painted.gentle) { root._engage(); return }
            if (IdleState.whole) { Painted.same = true; root._engage(); return }      // the screensaver shows this very night at the same clock: the lock takes its place
            Painted.shut(); root._since = Date.now(); letIn.start()
        }
        // at once, without the closing night: before the machine sleeps (hypridle.conf)
        function now(): void {
            if (root.unlocking) { root.relock = true; return }
            Painted.same = false
            root._engage()
            Painted.open()
        }
        // hyprlock stood in and has ended: if the compositor says the screen is open, this lock is over too, else its state would stay behind
        // (files not watched, finger reader taken, the next start locks the open desktop). It opens nothing.
        function over(): void { if (root.held) stale.running = true }
        function state(): string { return (lockLoader.item && lockLoader.item.locked) ? "locked" : "unlocked" }
    }

    // Pre-warm the chibi PNG frames at startup (and whenever the chibi changes), so the GIF
    // shows instantly when the lock engages. The extraction script is idempotent (re-runs are
    // cheap), and LockContent runs it again on show — finding the frames already current.
    Process {
        id: chibiWarm
        command: ["bash", Quickshell.shellPath("scripts/lock-chibi-frames.sh"), Config.lockChibi]
        stdout: StdioCollector { onStreamFinished: LockNature.count(Config.lockChibi, text) }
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

        // After some wrong words pam_faillock refuses the right one too, for a while. It says so, last how long: "(10 minutes left to unlock)",
        // in the language of the system, always in brackets.
        property string wait: ""
        onPamMessage: {
            if (responseRequired) respond(root._pw)      // every question: some stacks ask twice, and an unanswered one keeps the door shut
            else if (/^[(（].*\d.*[)）]$/.test(message)) wait = " " + message
        }
        onCompleted: function(result) {
            root._pw = ""
            if (result === PamResult.Success) root._release()
            else if (!root.unlocking) root._refuse(Config.t(wait || result === PamResult.MaxTries ? "lock.maxtries" : result === PamResult.Error ? "lock.autherr" : "lock.wrong") + wait)
        }
    }
    function _engage() {
        letIn.stop()
        var fresh = !root.engaged
        root.engaged = true
        if (fresh) Sounds.play("lock")      // last, so that a sound can never keep the screen from locking
    }
    // The lock comes on as soon as the still pictures are on the screens: a tenth of a second, longer on a busy machine; after 0.65 s in any case.
    Timer { id: letIn; interval: 8; repeat: true; onTriggered: if (Painted.frozen || Date.now() - root._since > 650) root._engage() }
    // both ways in (password, fingerprint) end here, once
    function _release() {
        if (root.unlocking || !root.engaged) return
        root.unlocking = true      // the words under the name stay: they leave with the login corner
        IdleState.exit()           // a finger is no input: hypridle would leave the screensaver over the desktop
        Painted.open()
        ModalState.dawn++          // the bar replays its staggered awakening
        releaseTimer.start()
        Sounds.play("unlock")      // here and not in LockContent: once, however many screens
    }

    FingerUnlock {
        id: finger
        watching: root.engaged && !root.unlocking && Config.lockFingerprint
        onMatched: root._release()
        onRefused: if (!pam.active) root.status = Config.t("lock.fingerNo")
    }

    // Release sequence after a correct password: fade (unlocking), drop locked=false for a clean
    // unlock, then — once the compositor confirms unlocked — destroy the lock object so the next
    // engage builds a fresh one. We NEVER destroy while still locked (that would strand the lock).
    // Not before the parting layer is drawn on every screen (Painted.covered); after 1.2 s in any case.
    property double _since: 0
    Timer { id: releaseTimer; interval: 340; onTriggered: { root._since = Date.now(); letGo.start() } }
    Timer { id: letGo; interval: 8; repeat: true; triggeredOnStart: true; onTriggered: {
        if (!Painted.covered && Date.now() - root._since < 860) return
        stop(); if (lockLoader.item) lockLoader.item.locked = false; Painted.released(); confirm.running = true; teardownFallback.restart() } }
    // Quickshell 0.3.2 never reports the unlock (no lockStateChanged with locked = false), so ask the
    // compositor. The marker goes only once it says the session is open; if it never does, the marker
    // stays and the next start locks again. The marker is gone before a new lock can write its own.
    Process {
        id: confirm
        command: ["sh", "-c", 'for i in 1 2 3 4 5 6 7 8 9 10; do if hyprctl -j locked 2>/dev/null | grep -q "locked.*false"; then rm -f "$1"; exit 0; fi; sleep 0.1; done; exit 1', "_", root.lockFlag]
        onExited: function(code) { if (code === 0 && root.unlocking) teardown.start() }
    }
    Timer { id: teardown;     interval: 80;  onTriggered: root._down() }
    // One end for every release. Both timers stop here: one left running would destroy the NEXT lock,
    // and the session would stay locked with nothing on screen to type into.
    property bool relock: false
    function _down() {
        teardown.stop(); teardownFallback.stop(); confirm.running = false
        pam.abort(); root._pw = ""       // a finger was quicker than the password: its late yes would open the next lock
        root.engaged = false; root.held = false; root.unlocking = false; Painted.locked = false; root.status = ""; root.failed = false
        if (root.relock) { root.relock = false; relockTimer.start() }
    }
    Timer { id: relockTimer; interval: 1; onTriggered: root.engaged = true }
    // Hyprland lets another lock program take this lock over (allow_session_lock_restore), and nobody tells us when that one opens the
    // screen. This lock would then count as on for ever, and lock() would do nothing. So lock() asks the compositor, and starts anew.
    property bool held: false        // the compositor has confirmed this lock, or should have long ago:
    // asked for in the same instant as hyprlock, a lock gets no answer at all, neither yes nor no. A good one is confirmed after 5 s at the latest.
    Timer { interval: 10000; running: root.engaged && !root.held; onTriggered: root.held = true }
    property bool faceless: false    // its picture cannot be loaded (an update half done): nothing to type into, so hyprlock takes it over
    Process {
        id: stale
        property bool again: false      // lock() has asked: a new one afterwards
        command: ["sh", "-c", 'hyprctl -j locked 2>/dev/null | grep -q "locked.*false"']
        onExited: function(code) { if (code === 0 && root.held && root.engaged && !root.unlocking) { root.unlocking = true; root.relock = again; root._since = 0; letGo.start() } again = false }      // given back first: a second one beside it is refused
    }
    // Fallback: if the compositor never confirms unlocked (neither confirm nor onLockStateChanged),
    // force the spent lock object down so the NEXT lock builds a fresh one (a reused spent WlSessionLock
    // renders black). Safe to destroy here: it only ever starts AFTER releaseTimer requested locked=false,
    // so it can never strand a still-locked surface. Redundant no-op when the normal teardown ran.
    Timer { id: teardownFallback; interval: 1600; onTriggered: root._down() }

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

            // hyprlock, started by lock.sh because this lock was late, has just lost the screen to this one and would stay behind
            // (or it has to come now, because this one has no face; without settings of its own it does not start, so it gets the ones it came with, as in lock.sh)
            onSecureStateChanged: if (secure) { root.held = true; Quickshell.execDetached(["sh", "-c", root.faceless ? 'bash "$1" on; pkill -x hyprlock; c=$HOME/.config/hypr/hyprlock.conf; [ -f "$c" ] || c=/usr/share/hypr/hyprlock.conf; hyprlock --config "$c"; bash "$1" off; exec qs ipc -c selene call lock over' : 'pkill -x hyprlock; bash "$1" off', "_", root.cover]) }
            onLockStateChanged: {
                console.log("[Selene lock] locked =", locked, "secure =", secure)
                if (locked) {
                    Painted.locked = true
                    Quickshell.execDetached(["touch", root.lockFlag])   // mark locked for crash-recovery
                    root.status = ""; root.failed = false; root.unlocking = false; WeatherData.fetch()
                } else {
                    confirm.running = true     // clears the marker, then lets this object go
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
                        onStatusChanged: if (status !== Loader.Null) root.faceless = status === Loader.Error
                        onLoaded: {
                            item.active    = Qt.binding(function() { return sessionLock.locked })
                            item.unlocking = Qt.binding(function() { return root.unlocking })
                            item.status    = Qt.binding(function() { return root.status })
                            item.failed    = Qt.binding(function() { return root.failed })
                            item.waiting   = Qt.binding(function() { return JournalState.unread })
                            item.layout    = Qt.binding(function() { return root.layout })
                            item.hintText  = Qt.binding(function() { return finger.busy ? Config.t("lock.fingerBusy") : finger.enrolled ? Config.t("lock.finger") : Config.t("lock.hint") })
                            item.submitted.connect(function() { if (root.authenticate(item.word())) item.sent = item.password.length })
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
