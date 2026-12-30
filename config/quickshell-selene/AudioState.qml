pragma Singleton
import "."
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

// AudioState — where the sound goes. One key walks through the outputs (Super+D), and Bluetooth headphones
// take the sound when they connect and give it back when they leave (Config.audioFollowBt).
Singleton {
    id: root
    // real outputs only: a program's stream is a "sink" too for Quickshell
    readonly property var sinks: (Pipewire.nodes ? Pipewire.nodes.values : []).filter(function(n) { return n && n.isSink && n.audio && !n.isStream })
    readonly property var current: Pipewire.defaultAudioSink
    function label(n) { return n ? n.description || n.nickname || n.name || "" : "" }
    signal switched(string name)

    function use(n) { if (!n) return; Pipewire.preferredDefaultAudioSink = n; switched(label(n)) }
    function next() {
        var l = sinks.slice().sort(function(a, b) { return a.name < b.name ? -1 : 1 })
        if (l.length < 2) { switched(label(current)); return }
        var at = l.findIndex(function(n) { return current && n.name === current.name })
        use(l[(at + 1) % l.length])
    }

    // names, not objects: a node is gone the moment the headphones are
    property var known: null
    property string before: ""       // the output that had the sound when the headphones took it
    property string taken: ""
    function bluetooth(name) { return name.indexOf("bluez_output") === 0 }
    onSinksChanged: settle.restart()
    onCurrentChanged: settle.restart()
    Timer {
        id: settle
        interval: 700       // a card shows several profiles for a moment while it connects
        onTriggered: {
            var names = root.sinks.map(function(n) { return n.name })
            if (root.known && Config.audioFollowBt) {
                var fresh = names.filter(function(n) { return root.bluetooth(n) && root.known.indexOf(n) < 0 })
                if (fresh.length) {
                    if (root.current && !root.bluetooth(root.current.name)) root.before = root.current.name
                    root.taken = fresh[0]
                    root.use(root.sinks.find(function(n) { return n.name === fresh[0] }))
                } else if (root.taken && names.indexOf(root.taken) < 0) {
                    var back = root.sinks.find(function(n) { return n.name === root.before })
                    root.taken = ""
                    if (back) root.use(back)
                } else if (root.current && root.current.name !== root.taken) root.taken = ""      // another one was chosen by hand meanwhile: that one stays
            }
            root.known = names
        }
    }

    IpcHandler {
        target: "audio"
        function next(): string { root.next(); return "ok" }
        function outputs(): string { return JSON.stringify(root.sinks.map(function(n) { return { name: n.name, label: root.label(n), on: !!root.current && n.name === root.current.name } })) }
    }
}
