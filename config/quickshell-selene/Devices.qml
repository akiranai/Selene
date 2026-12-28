pragma Singleton
import "."
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
import QtQuick

// Devices — who is using the microphone or the camera, and the battery of a wireless mouse,
// keyboard or headset.
//   microphone  a PipeWire link from a real input to a program. Visualisers listen to the
//               speakers' monitor (a sink), so they never count.
//   camera      the driver's open count in /sys, read every 3 s; the program's name is looked
//               up only when the count changes.
//   batteries   /sys/class/power_supply, every 5 min; Bluetooth ones as BlueZ reports them.
Singleton {
    id: root

    // ── microphone ──────────────────────────────────────────────────────────
    readonly property var micLinks: Pipewire.linkGroups.values.filter(function(g) {
        return g && g.source && g.target && !g.source.isStream && !g.source.isSink && !!g.source.audio && g.target.isStream })
    PwObjectTracker { objects: root.micLinks }       // makes `state` live: a paused program is not listening
    readonly property var micApps: {
        var out = []
        micLinks.forEach(function(g) {
            if (g.state === PwLinkState.Paused) return
            var n = g.target.description || g.target.nickname || g.target.name || "?"
            if (out.indexOf(n) < 0) out.push(n)
        })
        return out
    }
    readonly property bool micOn: micApps.length > 0

    // ── camera ──────────────────────────────────────────────────────────────
    property var _cams: []
    property int camCount: 0
    property var camApps: []
    readonly property bool camOn: camCount > 0
    onCamCountChanged: { if (camCount > 0) who.running = true; else camApps = [] }
    Process {
        id: who
        command: ["bash", Quickshell.shellPath("scripts/devices.sh"), "camera-users"]
        stdout: StdioCollector { onStreamFinished: root.camApps = text.trim() ? text.trim().split("\n") : [] }
    }
    // the kernel says when a webcam comes or goes (setpriv: it ends with the shell, however that ends)
    Process {
        running: Config.has("udevadm")
        command: ["setpriv", "--pdeathsig", "TERM", "udevadm", "monitor", "--udev", "--subsystem-match=video4linux"]
        stdout: SplitParser { onRead: function(l) { if (l.indexOf("UDEV") === 0) camSoon.restart() } }
    }
    Timer { id: camSoon; interval: 500; onTriggered: findCams.running = true }
    Process {
        id: findCams
        command: ["bash", Quickshell.shellPath("scripts/devices.sh"), "cameras"]
        stdout: StdioCollector {
            onStreamFinished: {
                var l = text.trim() ? text.trim().split("\n") : []
                if (JSON.stringify(l) !== JSON.stringify(root._cams)) root._cams = l
            }
        }
    }
    Instantiator {
        id: cams
        model: root._cams
        FileView {
            required property string modelData
            property int count: 0
            path: modelData; printErrors: false; watchChanges: false
            onLoaded: { count = parseInt(text()) || 0; root._sum() }
            onLoadFailed: { count = 0; root._sum() }
        }
        onObjectRemoved: root._sum()
    }
    function _sum() { var n = 0; for (var i = 0; i < cams.count; i++) { var o = cams.objectAt(i); if (o) n += o.count } camCount = n }
    Timer { interval: 3000; repeat: true; running: root._cams.length > 0
            onTriggered: { for (var i = 0; i < cams.count; i++) cams.objectAt(i).reload() } }

    // ── batteries ───────────────────────────────────────────────────────────
    property var wired: []           // what the kernel lists
    readonly property var bluetooth: (Bluetooth.devices ? Bluetooth.devices.values : []).filter(function(d) { return d && d.connected && d.batteryAvailable })
        .map(function(d) { return { name: d.name || d.address, pct: Math.round(d.battery * 100), charging: false, bt: true } })
    readonly property var batteries: wired.concat(bluetooth.filter(function(b) { return !wired.some(function(w) { return w.name === b.name }) }))       // [{ name, pct, charging }]
    onBluetoothChanged: _warn()
    readonly property var lowest: { var b = null; batteries.forEach(function(x) { if (!b || x.pct < b.pct) b = x }); return b }
    property var _warned: ({})
    Process {
        id: bats
        command: ["bash", Quickshell.shellPath("scripts/devices.sh"), "batteries"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                text.trim().split("\n").forEach(function(l) { try { if (l) out.push(JSON.parse(l)) } catch (e) {} })
                root.wired = out; root._warn()
            }
        }
    }
    // once at 20% and once at 10%, until it has been charged
    Connections { target: Config; function onWordsReadyChanged() { root._warn() } }
    function _warn() {
        if (!Config.wordsReady) return
        var w = Object.assign({}, _warned)
        batteries.forEach(function(b) {
            var t = b.charging || b.pct > 25 ? 100 : b.pct <= 10 ? 10 : b.pct <= 20 ? 20 : (w[b.name] || 100)
            if (t < (w[b.name] || 100) && Config.deviceBattery)
                Quickshell.execDetached(["notify-send", "-a", "Selene", "-i", "battery-caution", Config.t("devices.lowTitle"),
                                         Config.t("devices.lowBody").replace("%1", b.name).replace("%2", String(b.pct))])
            w[b.name] = t
        })
        _warned = w
    }
    Timer { interval: 300000; repeat: true; running: true; triggeredOnStart: true
            onTriggered: { bats.running = true; findCams.running = true } }

    IpcHandler {
        target: "devices"
        function state(): string { return JSON.stringify({ mic: root.micApps, camera: root.camCount, cameraApps: root.camApps, batteries: root.batteries }) }
    }
}
