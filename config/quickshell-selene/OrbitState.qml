pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "orbit-logic.js" as Orbit
import "sun-logic.js" as Sun

// OrbitState — what circles around Selene: commands run on events, chips set by scripts, the apps of
// each workspace, and extensions. All of it lives in ~/.config/selene/orbit.json, apart from
// selene.json on purpose: a settings profile from someone else can never bring a command along.
Singleton {
    id: orbit
    readonly property string dir: Quickshell.env("HOME") + "/.config/selene/"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/selene/"

    FileView {
        id: file; path: orbit.dir + "orbit.json"; watchChanges: true; printErrors: false; blockLoading: true
        onFileChanged: reload()
        onSaved: orbit._saved()
        onSaveFailed: orbit._saved()
        JsonAdapter { id: data
            property var  events: ({})          // event → command
            property bool restore: false        // reopen each workspace's apps at login
            property var  session: []           // [{ws, id}]
            property bool sessionFixed: false   // the list was made by hand: what is open no longer changes it
            property var  extensions: []        // names switched on
        }
    }
    // as in Config: once after all the changes of a moment, one write at a time, and what changes meanwhile is not undone
    property bool _busy: false
    property bool _more: false
    function save() { Qt.callLater(_write) }
    function _write() {
        if (_busy) { _more = true; return }
        _busy = true; file.writeAdapter(); file.adapter = null; written.restart()
    }
    function _saved() { written.stop(); file.adapter = data; _busy = false; if (_more) { _more = false; save() } }
    Timer { id: written; interval: 600; onTriggered: orbit._saved() }      // when nothing was different, no word comes

    // ── events ──
    readonly property var events: data.events || ({})
    function setEvent(name, cmd) { if (name === "sky" && !events.sky) part = Sun.part(new Date(), Config.weatherLat, Config.weatherLon)       // from now on, not since the last look
        var e = Object.assign({}, data.events || {}); if (cmd.trim()) e[name] = cmd.trim(); else delete e[name]; data.events = e; save() }
    function emit(name, value) {
        var cmd = (data.events || {})[name]; if (!cmd) return
        Quickshell.execDetached(["env", "SELENE_EVENT=" + name, "SELENE_VALUE=" + (value || ""), "sh", "-c", cmd])
    }
    property bool armed: false                  // the first values are not changes
    Timer { interval: 4000; running: true; onTriggered: orbit.armed = true }
    readonly property string look: Config.activePalette + " " + Config.accent
    onLookChanged: if (armed) lookSoon.restart()
    Timer { id: lookSoon; interval: 800; onTriggered: orbit.emit("palette", Config.activePalette || "Selene") }
    property string part: Sun.part(new Date(), Config.weatherLat, Config.weatherLon)
    onPartChanged: if (armed) emit("sky", part)
    Timer { interval: 60000; repeat: true; running: !!orbit.events["sky"]; onTriggered: orbit.part = Sun.part(new Date(), Config.weatherLat, Config.weatherLon) }
    // a menu over the game is still the game; a few seconds' look elsewhere is not its end
    property bool game: false
    readonly property bool gameNow: ModalState.active === "" ? Effects.gamesActive : game
    onGameNowChanged: gameSoon.restart()
    // the same for a game that is surely one (Effects.gameForSure): the idle times wait only then
    property bool sureGame: false
    readonly property bool sureNow: ModalState.active === "" ? Effects.gameForSure : sureGame
    onSureNowChanged: sureSoon.restart()
    Timer { id: sureSoon; interval: 5000; onTriggered: orbit.sureGame = orbit.sureNow }
    Timer { id: gameSoon; interval: 5000; onTriggered: if (orbit.game !== orbit.gameNow) { orbit.game = orbit.gameNow; orbit.emit(orbit.game ? "game-start" : "game-end", "") } }

    // ── chips set by scripts ──
    property var chips: []
    function dropChip(id) { chips = chips.filter(function(c) { return c.id !== id }) }
    IpcHandler {
        target: "chip"
        function set(id: string, icon: string, text: string, color: string): string {
            var c = Orbit.chip(id, icon, text, color); if (!c) return "error: needs a simple id, and an icon or a text"
            orbit.chips = Orbit.put(orbit.chips, c, 6); return "ok"
        }
        function clear(id: string): void { orbit.dropChip(id) }
    }

    // ── each workspace's apps ──
    readonly property bool restore: data.restore
    readonly property var session: data.session || []
    readonly property bool sessionFixed: data.sessionFixed
    readonly property var places: Orbit.byPlace(session)
    function setRestore(on) { data.restore = on; save(); if (on && !data.sessionFixed) remember() }
    function setFixed(on) { data.sessionFixed = on; save(); if (!on) remember() }
    function addApp(ws, id) { data.session = Orbit.added(data.session, ws, id); data.sessionFixed = true; save() }
    function dropApp(ws, id) { data.session = Orbit.without(data.session, ws, id); data.sessionFixed = true; save() }
    function appId(cls) { var e = DesktopEntries.heuristicLookup(cls); return e ? "" + e.id : "" }
    function appName(id) { var e = DesktopEntries.byId(id); return e ? "" + e.name : id }
    IpcHandler { target: "session"; function remember(): void { orbit.remember() } function reopen(): void { orbit.reopen() } }
    property string task: ""
    function askClients(what) { task = what; clients.running = true }
    function remember() { askClients("remember") }
    function reopen() { askClients("reopen") }
    Process { id: clients; command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector { onStreamFinished: {
            var now; try { now = Orbit.snapshot(JSON.parse(text), orbit.appId) } catch (e) { return }
            if (orbit.task === "remember") { if (JSON.stringify(now) !== JSON.stringify(orbit.session)) { data.session = now; orbit.save() } return }
            Orbit.missing(orbit.session, now).slice(0, 24).forEach(function(w) {
                Quickshell.execDetached(["hyprctl", "eval", "hl.exec_cmd('gtk-launch " + w.id + "', { workspace = '" + w.ws + " silent' })"]) })
        } }
    }
    // Half a minute without a change before remembering: at logout the windows close one by one, and
    // that must not be what is remembered.
    property bool settled: false
    Connections { target: Hyprland; enabled: orbit.restore && orbit.settled && !orbit.sessionFixed
                  function onRawEvent(e) { if (/^(openwindow|closewindow|movewindow)$/.test(e.name)) calm.restart() } }
    Timer { id: calm; interval: 30000; onTriggered: orbit.remember() }
    // once per login, not at each restart of the shell
    Process { id: once; running: true
        command: ["sh", "-c", 'f="$XDG_RUNTIME_DIR/selene-session-$HYPRLAND_INSTANCE_SIGNATURE"; [ -e "$f" ] && echo again || { : > "$f"; up=$(ps -o etimes= -p "$(pgrep -o -x Hyprland)" 2>/dev/null); [ "${up:-999}" -lt 120 ] && echo login || echo again; }']
        stdout: StdioCollector { onStreamFinished: { if (text.trim() === "login" && orbit.restore) reopenSoon.start(); else orbit.settled = true } } }
    Timer { id: reopenSoon; interval: 5000; onTriggered: { orbit.reopen(); settle.start() } }
    Timer { id: settle; interval: 60000; onTriggered: orbit.settled = true }

    // ── extensions: ~/.config/selene/extensions/<name>/Extension.qml (docs/EXTENDING.md) ──
    property var found: []                      // names in the folder
    property var loaded: []                     // [{name, item}]
    property var problems: ({})                 // name → what went wrong
    readonly property var wanted: data.extensions || []
    function scan() { finder.running = true }
    Process { id: finder; running: true; command: ["sh", "-c", 'cd "$1" 2>/dev/null || exit 0; for f in */Extension.qml; do [ -f "$f" ] && echo "${f%/*}"; done', "_", orbit.dir + "extensions"]
              stdout: StdioCollector { onStreamFinished: { orbit.found = text.split("\n").filter(function(n) { return /^[\w.-]+$/.test(n) }); orbit.begin() } } }
    // The name is on disk while an extension starts. Still there next time: it took Selene down, so it stays off.
    FileView { id: trying; path: orbit.stateDir + "extension-starting"; printErrors: false; blockLoading: true; blockWrites: true }
    property bool begun: false
    property var queue: []
    function begin() {
        if (begun) return; begun = true
        var bad = (trying.text() || "").trim()
        if (bad) { problem(bad, Config.t("orbit.extCrashed")); trying.setText("") }
        queue = wanted.filter(function(n) { return n !== bad && orbit.found.indexOf(n) >= 0 }); step.start()
    }
    Timer { id: step; interval: 1500; repeat: true
        onTriggered: { if (trying.text()) trying.setText(""); if (!orbit.queue.length) { stop(); return } var n = orbit.queue[0]; orbit.queue = orbit.queue.slice(1); orbit.start(n) } }
    function farewell() { if (trying.text()) trying.setText("") }          // the shell is stopped, nothing crashed (SeleneControl.qml calls it: in a singleton onDestruction never runs)
    function problem(n, why) { var p = Object.assign({}, problems); if (why) p[n] = why; else delete p[n]; problems = p }
    function start(n) {
        if (loaded.some(function(x) { return x.name === n })) return
        trying.setText(n)
        var c = Qt.createComponent("file://" + dir + "extensions/" + n + "/Extension.qml")
        if (c.status !== Component.Ready) { problem(n, c.errorString().split("\n")[0].replace(/^.*\/extensions\//, "")); return }
        var o = null; try { o = c.createObject(orbit, { selene: api }) } catch (e) { problem(n, "" + e); return }
        if (!o) { problem(n, c.errorString() || "?"); return }
        problem(n, ""); loaded = loaded.concat([{ name: n, item: o }])
    }
    function setExtension(n, on) {
        data.extensions = wanted.filter(function(x) { return x !== n }).concat(on ? [n] : []); save()
        if (on) { queue = queue.concat([n]); step.start(); return }
        var gone = loaded.filter(function(x) { return x.name === n }); if (openName === n) openName = ""
        loaded = loaded.filter(function(x) { return x.name !== n }); problem(n, "")
        gone.forEach(function(x) { x.item.destroy(200) })
    }
    function piece(n, what) { var x = loaded.find(function(l) { return l.name === n }); return x && x.item[what] ? x.item[what] : null }
    function search(q) {
        var out = []
        loaded.forEach(function(x) { if (typeof x.item.search !== "function") return
            try { out = out.concat(Orbit.rows(x.item.search(q), x.name, 3)) } catch (e) { orbit.problem(x.name, "search: " + e) } })
        return out
    }
    function run(r) { var x = loaded.find(function(l) { return l.name === r.ext }); if (!x || typeof x.item.run !== "function") return
                      try { x.item.run(r.item) } catch (e) { problem(r.ext, "run: " + e) } }
    property string openName: ""                // extension whose disc is up (overlays/ExtensionDisc.qml)
    IpcHandler { target: "extension"
        function open(name: string): string { if (!orbit.piece(name, "disc")) return "error: no such disc"; orbit.openName = name; return "ok" }
        function state(): string { return JSON.stringify({ found: orbit.found, loaded: orbit.loaded.map(function(x) { return x.name }), problems: orbit.problems, chips: orbit.chips, session: orbit.session, events: orbit.events }) } }

    // what an extension is given as `selene`
    QtObject { id: api
        readonly property color gold: Theme.gold
        readonly property color crystal: Theme.crystal
        readonly property color rose: Theme.rose
        readonly property color text: Theme.moonstone
        readonly property color muted: Theme.textSecondary
        readonly property color panel: Theme.indigo
        readonly property string font: Theme.fontSans
        readonly property string serif: Theme.fontSerif
        readonly property bool motion: Motion.on
        readonly property string language: Config.uiLocale || "en"
        function exec(argv) { Quickshell.execDetached(argv) }
        function notify(title, text) { Quickshell.execDetached(["notify-send", "-a", "Selene", "--", "" + title, "" + (text || "")]) }
        function openDisc(name) { if (orbit.piece(name, "disc")) orbit.openName = name }
        function closeDisc() { orbit.openName = "" }
    }
}
