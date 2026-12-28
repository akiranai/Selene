import Quickshell
import Quickshell.Io
import QtQuick
import "almanac-logic.js" as Almanac

// Lunaison — moon-phase auto-accent. When Config.lunaison is on, the accent drifts with the
// real lunar phase (new = deep indigo, full = silver-blue) and cascades to apps; the palette stays.
// Off by default; picking a palette or an accent by hand turns it off. Toggle via the
// `lunaison` IPC or SeleneControl.
// Instantiated once in shell.qml.
QtObject {
    id: root

    // 0 new, 0.5 full
    function phase() { return Almanac.phaseAt(Date.now()) }
    function lerpHex(a, b, t) {
        function ch(h, i) { return parseInt(h.substr(i, 2), 16) }
        function h2(n) { var s = Math.round(Math.max(0, Math.min(255, n))).toString(16); return s.length < 2 ? "0" + s : s }
        return "#" + h2(ch(a,1)+(ch(b,1)-ch(a,1))*t) + h2(ch(a,3)+(ch(b,3)-ch(a,3))*t) + h2(ch(a,5)+(ch(b,5)-ch(a,5))*t)
    }
    function phaseAccent() {
        var illum = Math.round(20 * (1 - Math.cos(2 * Math.PI * phase()))) / 40   // 0 new … 1 full, in steps: about twice a day the other programs get new colours, not every half hour
        return lerpHex("#2c3a6e", "#cfe0f5", illum)             // deep indigo → silver-blue
    }
    function apply() {
        var now = phaseAccent()
        if (!Config.lunaison || Config.accent === now) return
        Config.put("accent", now); Config.spreadColours()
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
