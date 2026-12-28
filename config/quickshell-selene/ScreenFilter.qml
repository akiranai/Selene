pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// ScreenFilter — colours the whole picture: black and white, inverted, sepia, stronger contrast, and
// help for the three kinds of colour blindness. Hyprland draws it (decoration:screen_shader) with one
// of filters/*.frag; it stays until switched off, also after a restart.
//   qs ipc -c selene call filter set mono | off     ·  call filter toggle  ·  call filter next
Singleton {
    id: sf
    readonly property var names: ["mono", "invert", "sepia", "contrast", "protan", "deutan", "tritan"]
    readonly property string now: names.indexOf(Config.screenFilter) >= 0 ? Config.screenFilter : ""
    property string last: "mono"
    function set(n) { Config.screenFilter = names.indexOf(n) >= 0 ? n : ""; Config.save() }
    function toggle() { set(now ? "" : last) }
    function next() { var i = names.indexOf(now); set(i + 1 < names.length ? names[i + 1] : "") }
    function push() {
        var f = now ? Quickshell.shellPath("filters/" + now + ".frag") : ""
        if (/["\\\n]/.test(f)) return
        Quickshell.execDetached(["hyprctl", "eval", 'hl.config({ decoration = { screen_shader = "' + f + '" } })'])
    }
    onNowChanged: { if (now) last = now; push() }
    Component.onCompleted: if (now) push()
    // a reload reads hyprland.lua again, which has no filter
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded" && sf.now) again.restart() } }
    Timer { id: again; interval: 200; onTriggered: sf.push() }
    IpcHandler {
        target: "filter"
        function set(name: string): string { if (name !== "off" && sf.names.indexOf(name) < 0) return "error: off, " + sf.names.join(", "); sf.set(name); return "ok" }
        function toggle(): void { sf.toggle() }
        function next(): void { sf.next() }
        function state(): string { return sf.now || "off" }
    }
}
