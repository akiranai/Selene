pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io

// DriveState — USB sticks, outside drives and memory cards (scripts/drives.sh, through udisks). Tells
// when one is plugged in, opens it, and says when it is safe to pull out. Drives inside the PC are left
// to Lunaris.
Singleton {
    id: ds
    property var drives: []              // [{disk, name, size, parts: [{dev, label, size, at}], locked}]
    property string busy: ""             // the disk being opened or removed
    readonly property string script: Quickshell.shellPath("scripts/drives.sh")
    function label(d) { var l = d.parts.map(function(p) { return p.label }).filter(Boolean); return l.length ? l.join(", ") : d.name || Config.t("drive.title") }
    function size(b) { var u = ["o", "Ko", "Mo", "Go", "To"], i = 0; while (b >= 1000 && i < 4) { b /= 1000; i++ } return (b < 10 && i > 2 ? b.toFixed(1) : Math.round(b)) + " " + (Config.uiLocale === "fr" ? u[i] : u[i].replace("o", "B")) }
    function mounted(d) { return d.parts.some(function(p) { return p.at !== "" }) }
    function say(title, body) { Quickshell.execDetached(["notify-send", "-a", "Selene", "-i", "drive-removable-media", "--", title, body || ""]) }

    Process {
        id: watcher
        running: Config.barDrives && Config.has("udisksctl")
        command: ["bash", ds.script, "watch"]
        property bool first: true
        stdout: SplitParser { onRead: function(l) {
            var now; try { now = JSON.parse(l) } catch (e) { return }
            var had = ds.drives.map(function(d) { return d.disk + d.serial }); ds.drives = now
            if (!watcher.first) now.forEach(function(d) { if (had.indexOf(d.disk + d.serial) < 0) asker.createObject(ds, { drive: d }) })
            watcher.first = false
        } }
    }
    // "plugged in" stays in the journal; its button opens the drive
    Component { id: asker
        Process {
            id: ask
            property var drive
            running: true
            command: ["notify-send", "-a", "Selene", "-i", "drive-removable-media", "-A", "open=" + Config.t("drive.open"), "--", ds.label(drive), drive.locked ? Config.t("drive.locked") : Config.t("drive.here").replace("%1", ds.size(drive.size))]
            stdout: StdioCollector { onStreamFinished: if (text.trim() === "open") ds.open(ask.drive) }
            onExited: ask.destroy(1000)
        }
    }
    function open(d) {
        if (busy) return
        if (!d.parts.length) { Quickshell.execDetached(["xdg-open", Quickshell.env("HOME")]); return }     // locked: the file manager asks for its password
        var p = d.parts.slice().sort(function(a, b) { return (b.at !== "") - (a.at !== "") || b.size - a.size })[0]
        busy = d.disk; work.what = "open"; work.drive = d; work.command = ["bash", script, "open", p.dev]; work.running = true
    }
    function remove(d) { if (busy) return; busy = d.disk; work.what = "remove"; work.drive = d; work.command = ["bash", script, "remove", d.disk]; work.running = true }
    Process {
        id: work
        property string what: ""
        property var drive: null
        property string out: ""
        property string err: ""
        stdout: StdioCollector { onStreamFinished: work.out = text.trim() }
        stderr: StdioCollector { onStreamFinished: work.err = text.trim() }
        onExited: function(code) {
            var n = ds.label(drive); ds.busy = ""
            if (code === 0 && what === "open") Quickshell.execDetached(["xdg-open", out])
            else if (code === 0) ds.say(n, Config.t("drive.safe"))
            else if (err.indexOf("busy:") === 0) ds.say(n, Config.t("drive.busy").replace("%1", function() { return err.slice(5) }))
            else ds.say(Config.t(what === "open" ? "drive.noOpen" : "drive.noRemove").replace("%1", function() { return n }), err)
        }
    }
}
