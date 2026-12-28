pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Selene's sounds — real instruments, very quiet, for the shell's key moments: a menu opens (open), turns into another
// one (change), closes (close); a message (message, urgent), a reminder that rings (reminder), lock, unlock, wrong
// password (wrong), something saved (saved), and the volume, whose notes climb with the level (tick-0 … tick-10).
// Opt-in via Config.uiSounds; volume via Config.uiSoundVolume. Playback is a detached pw-play so nothing ever blocks
// the scene graph (bundled assets from scripts/build-sounds.py).
//
// User overrides (decor-pack pattern): drop same-named WAVs in ~/.config/selene/sounds/ and they win over the bundled
// ones; one tick.wav serves for every level. The names of before 2026-12-28 still work. Restart the shell after adding.
QtObject {
    id: root

    property var userFiles: ({})
    property Process lsProc: Process {
        running: true
        command: ["sh", "-c", "ls -1 \"$HOME/.config/selene/sounds\" 2>/dev/null"]
        property var _l: []
        stdout: SplitParser { onRead: function(line){ if (line.trim()) root.lsProc._l.push(line.trim()) } }
        onExited: function() {
            var m = ({})
            for (var i = 0; i < root.lsProc._l.length; i++) m[root.lsProc._l[i]] = true
            root.userFiles = m; root.lsProc._l = []
        }
    }
    readonly property var _once: ({ open: "summon", close: "eclipse", message: "toast", saved: "sparkle" })
    function pathFor(name) {
        var own = [name, _once[name]].find(function(n) { return n && root.userFiles[n + ".wav"] })
        return own ? Quickshell.env("HOME") + "/.config/selene/sounds/" + own + ".wav" : Quickshell.shellPath("assets/sounds/" + name + ".wav")
    }

    function play(name) {
        if (!Config.uiSounds || !Config.has("pw-play")) return
        Quickshell.execDetached(["pw-play", "--volume", String(Config.uiSoundVolume), pathFor(name)])
    }

    // rate-limited volume blip — sink-volume changes arrive in bursts while
    // dragging an arc / scrolling a pip, so cap at one tick per 90 ms
    property double _lastTick: 0
    function tick(level) {
        var now = Date.now()
        if (now - _lastTick < 90) return
        _lastTick = now
        play(userFiles["tick.wav"] ? "tick" : "tick-" + Math.max(0, Math.min(10, Math.round(level * 10))))
    }
    // from one menu to the next: with the arrow held down only now and then
    property double _lastChange: 0
    function change() {
        var now = Date.now()
        if (now - _lastChange < 240) return
        _lastChange = now
        play("change")
    }
}
