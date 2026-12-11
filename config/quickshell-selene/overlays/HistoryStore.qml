pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io

// 24h telemetry history for the Astrolabe's detail views. A per-minute
// lightweight sampler (scripts/history-sample.sh — a couple of /proc reads,
// nothing like the heavy live feed) appends to ~/.cache/selene/history.jsonl;
// this singleton runs it on a 60s clock (gated on Config.astrolabeHistory)
// and reads the buffer back when the Astrolabe opens.
QtObject {
    id: root

    property var samples: []        // [{t, cpu, mem, tmp, rx, tx}] oldest → newest

    property Timer _clock: Timer {
        interval: 60000; repeat: true
        running: Config.astrolabeHistory
        triggeredOnStart: true
        onTriggered: sampleProc.running = true
    }
    property Process sampleProc: Process {
        command: ["bash", Quickshell.shellPath("scripts/history-sample.sh")]
    }

    function load() { readProc.running = true }
    property Process readProc: Process {
        command: ["sh", "-c", "tail -n 1440 \"$HOME/.cache/selene/history.jsonl\" 2>/dev/null"]
        property var _acc: []
        stdout: SplitParser {
            onRead: function(l) {
                try { var o = JSON.parse(l); if (o && o.t) readProc._acc.push(o) } catch (e) {}
            }
        }
        onExited: { root.samples = readProc._acc.slice(); readProc._acc = [] }
    }

    // series for a metric key → [{t, v}]; net = rx+tx in KB/s
    function series(key) {
        var out = []
        for (var i = 0; i < samples.length; i++) {
            var s = samples[i]
            var v = key === "cpu" ? s.cpu : key === "ram" ? s.mem : key === "temp" ? s.tmp
                  : key === "net" ? (s.rx + s.tx) : null
            if (v !== null && v !== undefined) out.push({ t: s.t, v: v })
        }
        return out
    }
}
