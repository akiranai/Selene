pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Shared keyboard-bindings model for the Shortcuts Visualizer (and later the Selene Control
// editor). hyprctl binds returns opaque "__lua" for this Lua config, so scripts/parse-binds.py
// reads ~/.config/hypr/hyprland.lua and emits structured JSON. Re-parses live when the Lua
// file changes. Also owns the visualizer's open state (toggled via `shortcuts` IPC).
QtObject {
    id: bm
    property var bindings: []          // [{mods:[], key, descKey, desc, category}]
    property bool open: false
    property string query: ""

    readonly property var categoryOrder: ["WINDOWS", "WORKSPACES", "SELENE SURFACES",
                                          "MEDIA", "SYSTEM", "PROGRAMS", "PERSONAL"]

    // localized display label for a binding: parse-binds emits a stable descKey (resolved here
    // via the lexicon) plus a French `desc` fallback for user labels / unknown programs.
    function label(b) { return (b && b.descKey) ? Config.t("shortcuts." + b.descKey) : ((b && b.desc) || "") }

    function reload() { parseProc.buf = ""; parseProc.running = true }

    function countByMod(mod) {
        var n = 0
        for (var i = 0; i < bindings.length; i++) {
            var m = bindings[i].mods || []
            if (mod === "") { if (m.length === 0) n++ }
            else if (m.indexOf(mod) >= 0) n++
        }
        return n
    }

    // bindings in a category, filtered by the live query
    function inCategory(cat) {
        var q = query.trim().toLowerCase()
        var res = []
        for (var i = 0; i < bindings.length; i++) {
            var b = bindings[i]
            if (b.category !== cat) continue
            if (q !== "") {
                var combo = ((b.mods || []).join(" ") + " " + b.key).toLowerCase()
                if (label(b).toLowerCase().indexOf(q) < 0 && combo.indexOf(q) < 0) continue
            }
            res.push(b)
        }
        return res
    }
    function visibleCount() {
        var q = query.trim().toLowerCase(); if (q === "") return bindings.length
        var n = 0
        for (var i = 0; i < bindings.length; i++) {
            var b = bindings[i]
            var combo = ((b.mods || []).join(" ") + " " + b.key).toLowerCase()
            if (label(b).toLowerCase().indexOf(q) >= 0 || combo.indexOf(q) >= 0) n++
        }
        return n
    }

    property Process parseProc: Process {
        command: ["python3", Quickshell.shellPath("scripts/parse-binds.py")]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t) { parseProc.buf += t } }
        onExited: { try { bm.bindings = JSON.parse(parseProc.buf) } catch (e) {} parseProc.buf = "" }
    }

    property FileView watcher: FileView {
        path: Quickshell.env("HOME") + "/.config/hypr/hyprland.lua"
        watchChanges: true
        onFileChanged: bm.reload()
    }

    Component.onCompleted: reload()
}
