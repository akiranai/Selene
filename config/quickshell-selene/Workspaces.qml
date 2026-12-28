pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Live Hyprland workspace state, monitor-aware (this setup PINS workspaces per monitor —
// e.g. DP-2 owns 1-10, DP-1 owns 11-20). Derived reactively from Quickshell's native
// Hyprland workspace/monitor models, which self-update from the event socket — no socat
// and no hyprctl polling. Consumed by the bar's per-screen indicator and the Workspace
// Overview.
QtObject {
    id: w

    // The native models populate lazily — only once something OBSERVES them. These
    // Instantiators are that observer, forcing eager population + keeping them live.
    property var _wsObserver:  Instantiator { model: Hyprland.workspaces; delegate: QtObject {} }
    property var _monObserver: Instantiator { model: Hyprland.monitors;   delegate: QtObject {} }

    // monitorName -> active workspace id
    readonly property var active: {
        var a = {}
        var mv = Hyprland.monitors ? Hyprland.monitors.values : []
        for (var i = 0; i < mv.length; i++) {
            var m = mv[i]
            if (m && m.activeWorkspace) a[m.name] = m.activeWorkspace.id
        }
        return a
    }

    // monitorName -> [{id, name, windows}] sorted by id (special workspaces skipped)
    readonly property var byMon: {
        var bm = {}
        var wv = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (var i = 0; i < wv.length; i++) {
            var ipc = wv[i] ? wv[i].lastIpcObject : null
            if (!ipc || !(ipc.id > 0)) continue                // skip special and named ones (newer Hyprland gives those no id at all)
            var mon = wv[i].monitor ? wv[i].monitor.name : ipc.monitor      // ipc is old news after an unplug
            if (!bm[mon]) bm[mon] = []
            bm[mon].push({ id: ipc.id, name: wv[i].name || ipc.name, windows: ipc.windows })
        }
        for (var k in bm) bm[k].sort(function(x, y){ return x.id - y.id })
        return bm
    }

    function listFor(mon)   { return byMon[mon] || [] }
    // Lua Hyprland: `dispatch workspace N` errors (parsed as Lua); use the Lua dispatch API.
    function go(id)         { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({workspace=\"" + id + "\"})"]) }
}
