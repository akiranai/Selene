pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io

// HyprOptions — the Hyprland settings Selene offers (Settings, Windows and mouse). A change is used at
// once but goes back by itself after 15 s unless kept; scripts/hypr-options.py does the work, and its
// timer runs outside the shell.
Singleton {
    id: hy
    property var all: ({})               // name → {v: now, was: the config's own, kept}
    property var asked: ({})             // changed here, not sent yet
    property int secs: 0                 // seconds before it goes back
    property string note: ""
    property bool saved: false           // the last thing said is good news
    readonly property bool trying: secs > 0
    readonly property string script: Quickshell.shellPath("scripts/hypr-options.py")

    function has(n) { return all[n] !== undefined }
    function get(n, or) { return asked[n] !== undefined ? asked[n] : has(n) ? all[n].v : or }
    // null: back to what the config says
    function set(n, v) {
        if (!has(n)) return
        var a = Object.assign({}, asked); a[n] = v === null ? all[n].was : v; asked = a; note = ""
        soon.restart()
    }
    function refresh() { if (!trying) lister.running = true }
    function keep() { run("keep") }
    function back() { asked = ({}); soon.stop(); run("revert") }
    function run(step, input) { if (doer.running) { doer.next = [step, input || ""]; return } doer.step = step; doer.input = input || ""; doer.running = true }

    Timer { id: soon; interval: 220; onTriggered: if (Object.keys(hy.asked).length) hy.run("try", JSON.stringify(hy.asked)) }
    Timer { interval: 1000; repeat: true; running: hy.secs > 0; onTriggered: { hy.secs--; if (hy.secs === 0) { hy.asked = ({}); lateList.restart() } } }
    Timer { id: lateList; interval: 1200; onTriggered: lister.running = true }
    Process { id: lister; command: ["python3", hy.script, "list"]
              stdout: StdioCollector { onStreamFinished: { try { hy.all = JSON.parse(text) } catch (e) {} } } }
    Process {
        id: doer
        property string step: ""
        property string input: ""
        property string err: ""
        property var next: null
        command: ["python3", hy.script, step]
        stdinEnabled: true
        onStarted: { if (input) write(input); stdinEnabled = false }
        stderr: StdioCollector { onStreamFinished: doer.err = text.trim() }
        onExited: function(code) {
            stdinEnabled = true
            hy.saved = false
            if (step === "try" && code === 0) hy.secs = 14
            else {
                if (code !== 0) hy.note = Config.t("hypr.refused") + " " + err
                else if (step === "keep") { hy.note = Config.t("hypr.kept"); hy.saved = true }
                hy.secs = 0; hy.asked = ({}); lister.running = true
            }
            if (next) { var n = next; next = null; Qt.callLater(function() { hy.run(n[0], n[1]) }) }
        }
    }
}
