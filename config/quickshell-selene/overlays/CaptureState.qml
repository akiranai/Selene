pragma Singleton
import "."
import ".."
import QtQuick
import Quickshell
import Quickshell.Io
import "../capture-logic.js" as Logic

// CaptureState — one tool for the screen. Every screen is frozen first (scripts/capture.sh), the
// selector (Capture.qml) picks an area on the frozen pictures, and the result arrives on a card
// (CaptureCard.qml) that can open the editor (CaptureEditor.qml).
QtObject {
    id: cap
    readonly property var modes: [
        { key: "picture", cp: 0xe3b4 }, { key: "monitor", cp: 0xef5b }, { key: "record", cp: 0xe04b },
        { key: "text", cp: 0xe262 }, { key: "qr", cp: 0xef6b }, { key: "colour", cp: 0xe3b8 } ]
    property string mode: "picture"
    property string after: ""              // "edit": go straight to the editor
    property bool selecting: false
    property bool busy: false
    property var files: ({})               // screen name → frozen picture
    property var windows: []
    property string focused: ""
    property string script: Quickshell.shellPath("scripts/capture.sh")

    // {kind: picture|text|qr|video|code|error, path, text, name}
    property var result: null
    property bool card: false              // the card of the last one is on the screen
    property bool clear: false             // it goes at once: it must not be in the next picture
    property string over: ""               // the screen under the mouse
    property var pointer: null             // where it was when the picture was made
    signal whole(string screen)            // take all of this screen
    property string editing: ""            // picture open in the editor
    property bool unsaved: false           // …with marks that are not saved
    property string next: ""               // a picture that waits until something is said about them
    function edit(path) { result = null; if (unsaved && editing !== "" && editing !== path) next = path; else { next = ""; editing = path } }
    function safe(path) { return String(path || "").split("/").map(encodeURIComponent).join("/") }      // names can hold # and %
    signal colourPicked(string hex)

    function open(m, then) {
        if (selecting) { if (m) mode = m; return }
        if (busy) return
        if (m === "record" && LunarConsoleState.recording) { LunarConsoleState.toggleRecord(); return }   // a second press stops
        mode = modes.some(function(x) { return x.key === m }) ? m : "picture"
        after = then || ""; busy = true; clear = true; result = null
        if (card) soon.restart(); else freeze.running = true
    }
    property Timer soon: Timer { interval: 50; onTriggered: cap.freeze.running = true }      // the card has drawn itself away
    function cancel() { if (selecting) { selecting = false; ModalState.released("capture"); forget() } }
    function forget() { files = ({}); Quickshell.execDetached(["bash", script, "clean"]) }

    property Process freeze: Process {
        command: ["bash", cap.script, "freeze"]
        stdout: StdioCollector {
            onStreamFinished: {
                cap.busy = false; cap.clear = false
                var j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (!j || j.error) { cap.result = { kind: "error", text: Config.t("capture.failed") }; return }
                cap.files = j.files; cap.windows = j.windows; cap.focused = j.focused; cap.pointer = j.pointer
                var c = j.pointer, on = c ? Quickshell.screens.find(function(m) { return c.x >= m.x && c.x < m.x + m.width && c.y >= m.y && c.y < m.y + m.height }) : null
                cap.over = on ? on.name : j.focused
                cap.selecting = true
                ModalState.requestOpen("capture")      // after the picture, so an open disc can be captured
            }
        }
    }

    property Connections others: Connections { target: ModalState; function onActiveChanged() { if (cap.selecting && ModalState.active !== "" && ModalState.active !== "capture") { cap.selecting = false; cap.forget() } } }

    // r: points on that screen
    function take(r, screen) {
        var src = files[screen.name], m = mode, g = Logic.geometry(r, screen.k)
        selecting = false; ModalState.released("capture")
        if (!src) { forget(); return }
        if (m === "record") {
            forget()
            if (!Config.has("gpu-screen-recorder")) { result = { kind: "error", text: Config.t("capture.noRecorder") }; return }
            filmed = { screen: screen.name, x: r.x, y: r.y, w: r.w, h: r.h }; begins.restart(); LunarConsoleState.recordArea(Logic.desktopRegion(r, screen))
            return
        }
        busy = true
        work.kind = m === "monitor" ? "picture" : m
        work.command = m === "colour" ? ["bash", script, "colour", src, g.split("+")[1] + "," + g.split("+")[2]]
                     : ["bash", script, work.kind === "picture" ? "crop" : m, src, g]
        work.running = true
    }
    // the area that is being filmed (CaptureMarks): until the recorder stops, or when it never began
    property var filmed: null
    property Timer begins: Timer { interval: 7000; onTriggered: if (!LunarConsoleState.recording) cap.filmed = null }
    property Connections recorder: Connections { target: LunarConsoleState; function onRecordingChanged() { if (!LunarConsoleState.recording) cap.filmed = null } }
    property Process work: Process {
        property string kind: ""
        property string out: ""
        stdout: StdioCollector { onStreamFinished: cap.work.out = text }
        onExited: function(code) {
            var t = cap.work.out.replace(/\s+$/, ""), k = kind
            cap.busy = false; cap.work.out = ""; cap.forget()
            if (code === 3) cap.result = { kind: "error", text: Config.t(k === "text" ? "capture.noTesseract" : "capture.noZbar") }
            else if (code !== 0) cap.result = { kind: "error", text: Config.t("capture.failed") }
            else if (k === "colour") { if (/^#[0-9A-F]{6}$/i.test(t)) cap.colourPicked(t.toUpperCase()) }
            else if (k === "picture") { Sounds.play("saved"); if (cap.after === "edit" && !cap.unsaved) cap.edit(t); else cap.result = { kind: k, path: t } }
            else if (t === "") cap.result = { kind: "error", text: Config.t(k === "text" ? "capture.noText" : "capture.noCode") }
            else { Quickshell.execDetached(["wl-copy", "--", t]); cap.result = { kind: k, text: t } }
        }
    }

    // the known network's name and key as a code: the phone joins on scanning it
    function shareWifi(ssid) { code.name = ssid; code.command = ["bash", script, "wifi", ssid]; code.running = true }
    // text → a QR code to scan with a phone; without a text, what the clipboard holds
    function share(text) {
        code.name = String(text || "").trim().split("\n")[0]
        code.command = text ? ["bash", "-c", 'printf %s "$2" | bash "$1" qrmake', "_", script, text]
                            : ["bash", "-c", 'wl-paste -n -t text 2>/dev/null | bash "$1" qrmake', "_", script]
        code.running = true
    }
    property Process code: Process {
        property string name: ""
        stdout: StdioCollector { onStreamFinished: { var f = text.trim(); cap.result = f === "none" ? { kind: "error", text: Config.t("capture.noWifi") } : f === "long" ? { kind: "error", text: Config.t("capture.tooLong") } : f ? { kind: "code", path: f, name: cap.code.name } : { kind: "error", text: Config.t("capture.noShare") } } }
    }

    property IpcHandler ipc: IpcHandler {
        target: "capture"
        function open(mode: string): string { cap.open(mode); return "ok" }
        function edit(): string { cap.open("picture", "edit"); return "ok" }
        function editFile(path: string): void { cap.edit(path) }
        function recorded(path: string): string { cap.filmed = null; cap.result = { kind: "video", path: path }; return "ok" }
        function share(): void { cap.share("") }
        function wifi(ssid: string): void { cap.shareWifi(ssid) }
        function cancel(): void { cap.cancel() }
        function state(): string { return cap.selecting ? "selecting" : cap.busy ? "busy" : cap.result ? cap.result.kind : "idle" }
    }
}
