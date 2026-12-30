pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io

// ReplayState — "save what just happened": while a game runs, the last seconds of its screen stay in
// memory (scripts/replay.sh, gpu-screen-recorder). Nothing is written until you ask. Off by default.
//   qs ipc -c selene call replay save     (Super+Alt+R)
Singleton {
    id: rp
    readonly property bool can: Config.has("gpu-screen-recorder")
    readonly property bool wanted: Config.replayOn && can && OrbitState.game
    property bool running: false
    property bool saving: false
    readonly property string script: Quickshell.shellPath("scripts/replay.sh")
    function say(title, body) { Quickshell.execDetached(["notify-send", "-a", "Selene", "--", title, body || ""]) }
    onWantedChanged: sync()
    // a changed length or rate counts from the next game
    function sync() { if (!ctl.running) { ctl.on = wanted; ctl.command = wanted ? ["bash", script, "start", "" + Config.replaySeconds, "" + Config.recordFps, Config.recordMic ? "2" : "1"] : ["bash", script, "stop"]; ctl.running = true } }
    Component.onCompleted: sync()        // one left over from before a restart of the shell is stopped, or taken over
    Process {
        id: ctl
        property bool on: false
        property string err: ""
        stderr: StdioCollector { onStreamFinished: ctl.err = text.trim() }
        onExited: function(code) {
            rp.running = on && code === 0
            if (on && code !== 0) rp.say(Config.t("replay.noStart"), err)
            if (on !== rp.wanted) Qt.callLater(rp.sync)
        }
    }
    // the recorder can end by itself (a screen unplugged): while the game goes on it starts again
    Timer { interval: 30000; repeat: true; running: rp.running; onTriggered: look.running = true }
    Process { id: look; command: ["bash", rp.script, "status"]; stdout: StdioCollector { onStreamFinished: if (text.trim() === "idle") { rp.running = false; rp.sync() } } }

    function save(): string {
        if (!Config.replayOn) { say(Config.t("replay.off"), Config.t("replay.offHint")); return "off" }
        if (!running) { say(Config.t("replay.none"), ""); return "idle" }
        if (saving) return "busy"
        saving = true; saver.running = true; return "ok"
    }
    Process {
        id: saver
        property string out: ""
        property string err: ""
        command: ["bash", rp.script, "save", "" + Config.replaySeconds]
        stdout: StdioCollector { onStreamFinished: saver.out = text.trim() }
        stderr: StdioCollector { onStreamFinished: saver.err = text.trim() }
        onExited: function(code) {
            rp.saving = false
            if (code === 0) { Sounds.play("saved"); rp.say(Config.t("replay.saved").replace("%1", Config.replaySeconds), out.replace(Quickshell.env("HOME"), "~")) }
            else rp.say(Config.t("replay.noSave"), err)
        }
    }
    IpcHandler { target: "replay"; function save(): string { return rp.save() } function state(): string { return rp.running ? "running" : "idle" } }
}
