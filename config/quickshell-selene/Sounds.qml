pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Selene UI chimes — tiny celestial bells for the shell's key moments (disc summon /
// eclipse, toast arrival, unlock, volume tick). Opt-in via Config.uiSounds; volume via
// Config.uiSoundVolume. Playback is a detached pw-play so nothing ever blocks the
// scene graph (bundled assets from scripts/build-sounds.py).
//
// User overrides (decor-pack pattern): drop same-named WAVs in
// ~/.config/selene/sounds/ — summon.wav, eclipse.wav, toast.wav, unlock.wav,
// tick.wav — and they win over the bundled ones. Restart the shell after adding.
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
    function pathFor(name) {
        var f = name + ".wav"
        return (userFiles && userFiles[f])
            ? Quickshell.env("HOME") + "/.config/selene/sounds/" + f
            : Quickshell.shellPath("assets/sounds/" + f)
    }

    function play(name) {
        if (!Config.uiSounds || !Config.has("pw-play")) return
        Quickshell.execDetached(["pw-play", "--volume", String(Config.uiSoundVolume), pathFor(name)])
    }

    // rate-limited volume blip — sink-volume changes arrive in bursts while
    // dragging an arc / scrolling a pip, so cap at one tick per 90 ms
    property double _lastTick: 0
    function tick() {
        var now = Date.now()
        if (now - _lastTick < 90) return
        _lastTick = now
        play("tick")
    }
}
