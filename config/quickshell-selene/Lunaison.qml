import Quickshell
import Quickshell.Io
import QtQuick

// Lunaison — moon-phase auto-accent. When Config.lunaison is on, the accent drifts with the
// real lunar phase (new = deep indigo, full = silver-blue) and cascades to apps. Off by
// default; picking a Vision/SeleneControl palette turns it off (manual wins). Toggle via the
// `lunaison` IPC or SeleneControl. Phase ticks every 30 min (it drifts over days).
// Instantiated once in shell.qml.
QtObject {
    id: root

    // synodic phase 0..1 (0 = new, 0.5 = full) from a known new moon (2000-01-06 18:14 UTC)
    function phase() {
        var ref = new Date(Date.UTC(2000, 0, 6, 18, 14, 0))
        var p = ((new Date() - ref) / 86400000) / 29.530588853
        p = p % 1
        return p < 0 ? p + 1 : p
    }
    function lerpHex(a, b, t) {
        function ch(h, i) { return parseInt(h.substr(i, 2), 16) }
        function h2(n) { var s = Math.round(Math.max(0, Math.min(255, n))).toString(16); return s.length < 2 ? "0" + s : s }
        return "#" + h2(ch(a,1)+(ch(b,1)-ch(a,1))*t) + h2(ch(a,3)+(ch(b,3)-ch(a,3))*t) + h2(ch(a,5)+(ch(b,5)-ch(a,5))*t)
    }
    function phaseAccent() {
        var illum = (1 - Math.cos(2 * Math.PI * phase())) / 2   // 0 new … 1 full
        return lerpHex("#2c3a6e", "#cfe0f5", illum)             // deep indigo → silver-blue
    }
    function apply() {
        if (!Config.lunaison) return
        Config.accent = phaseAccent()
        Config.paletteTokens = ({})
        Config.activePalette = "Lunaison"
        Config.save()
        Quickshell.execDetached([Quickshell.shellPath("scripts/apply-palette.sh")])
    }

    property var ipc: IpcHandler {
        target: "lunaison"
        function toggle(): void { Config.lunaison = !Config.lunaison; Config.save() }
        function on(): void { Config.lunaison = true; Config.save() }
        function off(): void { Config.lunaison = false; Config.save() }
    }
    property var conn: Connections {
        target: Config
        function onLunaisonChanged() { if (Config.lunaison) root.apply() }
    }
    property var tick: Timer {
        interval: 1800000; running: Config.lunaison; repeat: true; triggeredOnStart: true
        onTriggered: root.apply()
    }
}
