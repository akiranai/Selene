pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// The shortcuts of hyprland.lua, for the map of them and for the settings. hyprctl binds only says "__lua" for a config in Lua,
// so scripts/parse-binds.py reads the file; read again whenever it changes.
QtObject {
    id: bm
    property var bindings: []          // [{mods:[], key, descKey, desc, category}]

    readonly property var categoryOrder: ["WINDOWS", "WORKSPACES", "SELENE SURFACES",
                                          "MEDIA", "SYSTEM", "PROGRAMS", "PERSONAL"]

    // the action in words: a name from the word file, or the user's own label
    function label(b) { return b && b.descKey ? Config.t("shortcuts." + b.descKey).replace("%1", b.desc) : b && b.desc || "" }
    function reload() { parseProc.buf = ""; parseProc.running = true }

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
