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

    // A screen that comes back at once: Quickshell still waits for the answer it asked for when the screen went, drops its new question,
    // and the late answer takes the new screen away again. Its marks then stayed shut. So both are asked once more when it is quiet:
    // the spaces first, they make the screen known again, then the screens, which say what is open on them.
    property var _screens: Connections { target: Hyprland; function onRawEvent(e) { if (/^monitor(added|removed)$/.test(e.name)) w._again.restart() } }
    property var _again: Timer { interval: 700; onTriggered: { Hyprland.refreshWorkspaces(); Hyprland.refreshMonitors() } }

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
            bm[mon].push({ id: ipc.id, name: wv[i].name || ipc.name, windows: wv[i].toplevels.values.length })      // counted here: what Hyprland told is only as new as the last new space
        }
        for (var k in bm) bm[k].sort(function(x, y){ return x.id - y.id })
        return bm
    }

    function listFor(mon)   { return byMon[mon] || [] }
    // Lua Hyprland: `dispatch workspace N` errors (parsed as Lua); use the Lua dispatch API.
    function go(id)         { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({workspace=\"" + id + "\"})"]) }
    // To a window, on whatever space it is. The focus alone leaves a floating one under the others, so it is raised as well.
    function windowCall(address) { return "dispatch hl.dsp.focus({window=\"address:0x" + String(address).replace(/^0x/, "") + "\"}) ; dispatch hl.dsp.window.bring_to_top()" }      // for hyprctl --batch
    function goWindow(address)   { Quickshell.execDetached(["hyprctl", "--batch", windowCall(address)]) }
}
