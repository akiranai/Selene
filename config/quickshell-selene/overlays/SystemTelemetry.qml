pragma Singleton
import "."
import Quickshell
import Quickshell.Io
import QtQuick

// Astrolabe data bridge. Runs scripts/telemetry.sh as a long-lived process emitting one
// JSON tick per line (1 Hz; a new order or beat is written to it) and exposes the parsed metrics as reactive properties, plus
// derived aggregates (cpuPct/netMbps/diskPct) and 60-sample rolling history buffers that
// drive the constellation cards' comet-tail sparklines. Only runs while the Astrolabe
// surface is open (start()/stop() gated by Astrolabe.qml). See ASTROLABE-CONSTELLATION.md.
QtObject {
    id: t

    // ── raw fields from the feed ──
    property var cores: []        // [{util:0-100, freq:MHz}]
    property real ramPct: 0
    property real swapPct: 0
    property real ramGb: 0
    property real usedGb: 0
    property var storage: []      // [{mount, cap_gb, used_pct}]
    property var net: []          // [{iface, rx_mbps, tx_mbps, up}]
    property real cpuTemp: 0
    property var load: [0, 0, 0]
    property string uptime: ""
    property int procs: 0
    property int zombie: 0
    property var top: []          // [{name, pct, pid}] pct: part of the whole PC, or of its memory
    property string topBy: ""     // the order this list really has: cpu | mem
    property var temps: []        // [{name, c}] one per device; name: a known kind (cpu, drive …) or the chip's own name
    property string host: "selene"
    property int gpuPct: -1       // -1 = unavailable
    property int batPct: -1       // -1 = no battery
    property bool live: false
    property bool known: false    // there are figures, and they are not from an earlier look
    property var ended: []        // ended from the menu; the list is looked up every few seconds, they would stand in it until then
    function gone(pid) { ended = ended.concat([pid]); top = top.filter(function(p) { return p.pid !== pid }) }

    // ── derived aggregates (one value per constellation card) ──
    property real cpuPct: 0       // mean core utilisation
    property real netDown: 0      // Mb/s in
    property real netUp: 0        // Mb/s out
    property real diskPct: 0      // root (or busiest) volume use; -1 = none found

    // ── 60-sample rolling history (newest last) → comet sparklines ──
    property var cpuHist:  []
    property var ramHist:  []
    property var swapHist: []
    property var netHist:  []
    property var diskHist: []
    property var tempHist: []
    property var gpuHist:  []
    property var batHist:  []
    function _push(a, v) { var b = a.slice(); b.push(v); if (b.length > 60) b.shift(); return b }

    property bool _active: false   // Astrolabe open → feed should be running
    property double _last: 0
    function start() {
        // the small graphs are about the last minute: what is left from an earlier look does not belong in them
        if (Date.now() - _last > 6000 * Math.max(1, Config.astrolabeRefresh)) { cpuHist = []; ramHist = []; swapHist = []; netHist = []; diskHist = []; tempHist = []; gpuHist = []; batHist = []; top = []; known = false }
        ended = []; _active = true; feed.running = true
    }
    function stop()  { _active = false; feed.running = false; live = false }
    // the feed ended by itself while the menu is open: start it again a little later
    property Timer _bounceTimer: Timer { id: bounceTimer; interval: 400; onTriggered: if (t._active) feed.running = true }
    property Connections _cfg: Connections {
        target: Config
        function onAstrolabeRefreshChanged() { if (t.feed.running) t.feed.write(Config.astrolabeRefresh + "\n") }
        function onAstrolabeTopSortChanged()  { if (t.feed.running) t.feed.write(Config.astrolabeTopSort + "\n") }
    }

    // ── bar net-pill lite sampler — independent of the Astrolabe feed above.
    // A 2 s /proc/net/dev delta (all ifaces except lo) + a 30 s IPv4 lookup,
    // both gated on Config.barNet so they cost nothing when the pill is off.
    property real barRx: 0          // KB/s down
    property real barTx: 0          // KB/s up
    property string ipv4: ""
    property double _pRx: -1
    property double _pTx: -1
    property double _pT: 0
    property Timer _barNetTick: Timer {
        interval: 2000; repeat: true; running: Config.barNet; triggeredOnStart: true
        onTriggered: barNetFile.reload()
    }
    // /proc/net/dev via FileView — no `cat` fork per tick. procfs has no inotify, so the 2 s tick
    // drives an explicit reload(); the accumulate+delta math is unchanged from the old process path.
    property FileView barNetFile: FileView {
        path: "/proc/net/dev"
        onLoaded: {
            var rx = 0, tx = 0
            var lines = text().split("\n")
            for (var i = 0; i < lines.length; i++) {
                var m = lines[i].match(/^\s*([^:\s]+):\s*(\d+)(?:\s+\d+){7}\s+(\d+)/)
                if (!m || m[1] === "lo") continue
                rx += parseFloat(m[2]); tx += parseFloat(m[3])
            }
            var now = Date.now()
            if (t._pRx >= 0 && now > t._pT) {
                var dt = (now - t._pT) / 1000
                t.barRx = Math.max(0, (rx - t._pRx) / dt / 1024)
                t.barTx = Math.max(0, (tx - t._pTx) / dt / 1024)
            }
            t._pRx = rx; t._pTx = tx; t._pT = now
        }
    }
    property Timer _ipTick: Timer {
        interval: 30000; repeat: true; running: Config.barNet; triggeredOnStart: true
        onTriggered: ipProc.running = true
    }
    property Process ipProc: Process {
        command: ["sh", "-c", "ip -4 -o addr show scope global 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1"]
        stdout: SplitParser { onRead: function(l) { if (l.trim()) t.ipv4 = l.trim() } }
    }

    property Process feed: Process {
        running: false
        stdinEnabled: true
        command: ["bash", Quickshell.shellPath("scripts/telemetry.sh"),
                  String(Config.astrolabeRefresh), Config.astrolabeTopSort]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                if (!line) return
                try {
                    var d = JSON.parse(line)
                    t.top = (d.top || []).filter(function(p) { return t.ended.indexOf(p.pid) < 0 }); t.topBy = d.top_by || ""
                    if (d.again) return          // the same figures, only the list has another order
                    t.cores   = d.cores   || []
                    t.ramPct  = d.ram_pct  || 0
                    t.swapPct = d.swap_pct || 0
                    t.ramGb   = d.ram_gb   || 0
                    t.usedGb  = d.used_gb  || 0
                    t.storage = d.storage  || []
                    t.net     = d.net      || []
                    t.cpuTemp = d.cpu_temp || 0
                    t.load    = d.load     || [0, 0, 0]
                    t.uptime  = d.uptime   || ""
                    t.procs   = d.procs    || 0
                    t.zombie  = d.zombie   || 0
                    t.temps   = d.temps    || []
                    t.host    = d.host     || "selene"
                    t.gpuPct  = (d.gpu_pct === undefined ? -1 : d.gpu_pct)
                    t.batPct  = (d.bat_pct === undefined ? -1 : d.bat_pct)

                    // aggregates
                    var cs = t.cores, sum = 0
                    for (var i = 0; i < cs.length; i++) sum += (cs[i].util || 0)
                    t.cpuPct = cs.length ? sum / cs.length : 0

                    var nd = 0, nu = 0
                    for (var j = 0; j < t.net.length; j++) { nd += (t.net[j].rx_mbps || 0); nu += (t.net[j].tx_mbps || 0) }
                    t.netDown = nd; t.netUp = nu

                    var dp = -1
                    for (var k = 0; k < t.storage.length; k++) {
                        if (t.storage[k].mount === "/") { dp = t.storage[k].used_pct; break }
                        if (t.storage[k].used_pct > dp) dp = t.storage[k].used_pct
                    }
                    t.diskPct = dp

                    // history
                    t.cpuHist  = t._push(t.cpuHist,  t.cpuPct)
                    t.ramHist  = t._push(t.ramHist,  t.ramPct)
                    t.swapHist = t._push(t.swapHist, t.swapPct)
                    t.netHist  = t._push(t.netHist,  t.netDown + t.netUp)
                    t.diskHist = dp < 0 ? [] : t._push(t.diskHist, dp)
                    t.tempHist = t._push(t.tempHist, t.cpuTemp)
                    t.gpuHist  = t.gpuPct < 0 ? [] : t._push(t.gpuHist, t.gpuPct)
                    t.batHist  = t.batPct < 0 ? [] : t._push(t.batHist, t.batPct)

                    t.live = true; t.known = true; t._last = Date.now()
                } catch (e) { /* partial line — ignore */ }
            }
        }
        // telemetry.sh died while the panel is still open → show an honest "disconnected" state and
        // re-arm the feed via the existing bounce timer (stop() handles the deliberate close path).
        onExited: { if (t._active) { t.live = false; bounceTimer.restart() } }
    }
}
