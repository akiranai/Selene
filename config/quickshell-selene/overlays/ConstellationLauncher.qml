import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "../search-logic.js" as Search
import "../settings-index.js" as SettingsIndex
import "../glyphs.js" as Glyphs
import "../files-logic.js" as Files
import "../calc-logic.js" as Calc
import QtQuick.Effects

// Astrolabe launcher (supersedes the old §4.6 fullscreen constellation).
// Compact 400px centered disc over a light scrim; desktop stays visible.
// Public surface is unchanged: SUPER+SPACE / `ipc call launcher toggle`, Esc to close.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay   // fullscreen modal layer (consistent w/ switcher/console)
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:launcher"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler { target: "launcher"; function toggle(): void { root.toggle() } }

    // Close if another modal opens (mutual exclusion).
    Connections {
        target: ModalState
        function onCall(name) { if (name === "launcher") root.open() }
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "launcher" && root.visible) root.close()
        }
    }

    // ── geometry constants — 520px centered-disc family (gold rim r=258, icons r=195) ──
    readonly property int  discSize: 520
    readonly property real cx: 260
    readonly property real cy: 260
    readonly property real appRadius: 195

    // ── state ──────────────────────────────────────────────────────────────
    property string query: ""
    property int    selIdx: 0
    // up to 12 plain snapshots {id,name,icon,genericName,comment,categories} — NEVER the live
    // DesktopEntry objects: Quickshell replaces them whenever an application folder changes
    // (package install/update), and a delegate binding still holding a freed one segfaults qs.
    property var    houses: []

    function snap(e) {
        return { id: e.id, name: e.name || "", icon: e.icon || "", genericName: e.genericName || "",
                 comment: e.comment || "", categories: e.categories ? Array.prototype.slice.call(e.categories) : [] }
    }
    // the catalogue changed under us, which every program in it says for itself: seen once for all of them, and who is chosen stays so
    Connections {
        target: DesktopEntries.applications
        ignoreUnknownSignals: true
        function onValuesChanged() { Qt.callLater(root.caught) }
    }
    function caught() {
        iconsAhead.restart()
        if (mode === 0) askAgain(function() { rebuild((houses[selIdx] || {}).id) })       // else the list is another search's; on the way back to the apps they are asked anew
    }
    // the same question once more while its list is open: the mark stays on what it was on, wherever that stands now, and nothing scrolls
    function askAgain(ask) {
        function who(r) { return !r ? "" : r.address || JSON.stringify(r) }
        var at = rsel, on = who(results[at]), top = first
        ask()
        fresh = true; first = Math.max(0, Math.min(top, results.length - 6)); fresh = false
        if (at < 0) return
        var i = results.findIndex(function(r) { return who(r) === on })
        rsel = i >= 0 ? i : Math.max(lowest, Math.min(at, results.length - 1))
    }
    // where every program's icon lies is asked once, a while after the start or a change: while one writes, none has to be looked for first
    Timer { id: iconsAhead; interval: 4000; onTriggered: DesktopEntries.applications.values.forEach(function (e) { if (e && !e.noDisplay) Config.iconUrl(e.icon) }) }

    function rebuild(chosen) {
        function seat() { return chosen ? Math.max(0, houses.findIndex(function(h) { return h.id === chosen })) : 0 }
        var all = DesktopEntries.applications.values.filter(function (e) { return e && !e.noDisplay })
        var q = query.toLowerCase().trim()
        // typing searches the FULL catalogue: best match first, then what is launched most (search-logic.js)
        if (q) {
            var used = Config.appUsage || ({})
            houses = Search.rank(q, all, function (e) {
                return [e.name, [e.genericName].concat(Array.prototype.slice.call(e.keywords || [])), used[e.id] ? used[e.id].n || 0 : 0]
            }, 12).map(snap)
            selIdx = seat(); rebuildExtras(); return
        }
        results = []; rsel = -1
        // Empty query → favorites (pin order) → recents (most recently launched) → alphabetical fill.
        var favs = Config.appFavorites || [], usage = Config.appUsage || ({})
        var byId = ({}); for (var i = 0; i < all.length; i++) byId[all[i].id] = all[i]
        var picked = ({}), ordered = []
        for (var f = 0; f < favs.length; f++) { var fe = byId[favs[f]]; if (fe && !picked[fe.id]) { ordered.push(fe); picked[fe.id] = true } }
        var recents = all.filter(function (e) { return usage[e.id] && !picked[e.id] })
        recents.sort(function (a, b) { return (usage[b.id].t || 0) - (usage[a.id].t || 0) })
        for (var r = 0; r < recents.length; r++) { ordered.push(recents[r]); picked[recents[r].id] = true }
        var rest = all.filter(function (e) { return !picked[e.id] })
        rest.sort(function (a, b) { return (a.name || "").localeCompare(b.name || "") })
        for (var s = 0; s < rest.length; s++) ordered.push(rest[s])
        houses = ordered.slice(0, 12).map(snap); selIdx = seat()
    }

    // ── under the disc while typing: what the chosen app can do, open windows, settings, power ──
    onSelIdxChanged: { if (mode === 0 && query.trim()) rebuildExtras(); if (visible && dialProg >= 1) ripple(0.45) }
    // a ring runs over the lake from the chosen app
    function ripple(strength) {
        var a = selIdx * Math.PI / 6 - Math.PI / 2, r = appRadius * Theme.discScale("launcher", height)
        ModalState.touched(0.5 + Math.cos(a) * r / Math.max(1, width), 0.5 + Math.sin(a) * r / Math.max(1, height), strength)
    }
    function rebuildExtras() {
        var q = query.trim(), out = [], h = houses[selIdx]
        var live = h ? DesktopEntries.byId(h.id) : null, acts = live ? live.actions || [] : []
        for (var i = 0; i < acts.length && i < 3; i++)
            out.push({ act: "action", id: h.id, aid: acts[i].id, glyph: "✦", primary: acts[i].name, secondary: h.name, badge: Config.t("launcher.badge-app") })
        if (q.length > 1) out = out.concat(OrbitState.search(q), windowProvider(q).slice(0, 2), settingsProvider(q).slice(0, 2), q.length > 2 ? powerProvider(q).slice(0, 1) : [])
        var code = /^qr(?:\s+(.+))?$/i.exec(q)       // "qr some text", or "qr" for what was copied last
        if (code && Config.has("qrencode")) out.unshift({ act: "qr", text: code[1] || "", glyph: "▦", primary: Config.t("launcher.make-qr"), secondary: code[1] || Config.t("launcher.make-qr-clip"), badge: "QR" })
        if (!houses.length && !out.length) out = webProvider(q)
        results = out
        rsel = houses.length ? -1 : 0          // -1: the disc has the selection, Enter opens the app
    }

    function subtitleFor(e) {
        if (!e) return ""
        return e.genericName || e.comment || ((e.categories && e.categories.length) ? e.categories[0] : "")
    }

    // ════════════ Command Palette — prefix-routed modes (command-palette spec) ════════════
    // Apps (no prefix) keeps the orbital disc; a prefix opens a mode-coloured results drawer.
    readonly property var modes: [
        { px:"",  label:Config.t("launcher.mode-apps"),     color: "gold",      glyph:"✦", badge:Config.t("launcher.badge-app")  },
        { px:">", label:Config.t("launcher.mode-shell"),    color: "aurora",    glyph:"$", badge:Config.t("launcher.badge-term") },
        { px:"?", label:Config.t("launcher.mode-web"),      color: "crystal",   glyph:"?", badge:Config.t("launcher.badge-web")  },
        { px:"=", label:Config.t("launcher.mode-calcul"),   color: "starlight", glyph:"=", badge:Config.t("launcher.badge-math") },
        { px:"/", label:Config.t("launcher.mode-fichiers"), color: "magenta",   glyph:"/", badge:Config.t("launcher.badge-file") },
        { px:":", label:Config.t("launcher.mode-reglages"), color: "rose",      glyph:":", badge:Config.t("launcher.badge-set")  },
        { px:"@", label:Config.t("launcher.mode-windows"),   color: "cyan",      glyph:"@", badge:Config.t("launcher.badge-win")  },
        { px:";", label:Config.t("launcher.mode-clipboard"), color: "crystalGlow", glyph:";", badge:Config.t("launcher.badge-clip") },
        { px:"*", label:Config.t("launcher.mode-glyphs"),    color: "teal",      glyph:"✱", badge:Config.t("launcher.badge-glyph") },
        { px:"!", label:Config.t("launcher.mode-power"),     color: "rose",      glyph:"!", badge:Config.t("launcher.badge-power") }
    ]
    property int  mode: 0
    readonly property var  modeDef: modes[mode]
    readonly property bool cmdMode: mode !== 0
    property var results: []        // drawer rows: {act,glyph,primary,secondary,badge, + what the act needs}
    property int rsel: 0
    readonly property bool drawerOn: cmdMode || (query.trim() !== "" && results.length > 0)
    // six rows show; the list follows the selection
    property int first: 0
    onRselChanged: { armed = ""; early = 0; if (rsel < first) first = Math.max(0, rsel); else if (rsel > first + 5) first = rsel - 5; if (drawerOn) mark() }
    onResultsChanged: { armed = ""; if (holds()) { fresh = true; first = 0; fresh = false }; keep() }
    // what the drawer shows. It keeps its last rows, colour, words and the marked place while it goes
    function holds() { return mode !== 0 || query.trim() !== "" && results.length > 0 }      // looked at, not bound (`drawerOn` may still say what was)
    property var    kept: []
    property var    look: modes[0]
    property string said: ""
    property bool   marked: false
    property bool   fresh: false        // other rows: they do not scroll, they are there
    property int    markAt: 0
    function mark() { var on = rsel >= 0 && results.length > 0; if (on) markAt = rsel; marked = on }      // in this order: where nothing was marked it does not glide, it lights up
    function keep() { if (holds()) { kept = results; look = modes[mode]; mark() } }
    onModeDefChanged: keep()
    onDrawerOnChanged: keep()
    // the rows rise when another search begins, not at every letter (its first opening is the Sheet's)
    property real risen: 1
    function riseAgain() { if (Motion.on) rise.restart(); else risen = 1 }
    NumberAnimation { id: rise; target: root; property: "risen"; from: 0; to: 1; duration: Motion.pace(300) }
    Binding { target: ModalState; property: "rightTaken"; value: root.drawerOn && drawer.beside; when: root.visible }      // the arrow to the next menu stands there
    // Enter (1, with Shift 2) or Ctrl+C (3) came before the answer: it is for the one on its way, not for what still stands there
    property int early: 0
    function press(key) { if (busy && rsel === 0) early = key; else pressed(key) }
    function pressed(key) { if (key === 3) copyRow(); else execResult(key === 2) }
    function answered() { var key = early; early = 0; if (key) pressed(key) }
    // an answer is still on its way: say nothing about there being none
    readonly property bool busy: mode === 3 ? calcDebounce.on || calcProc.running : mode === 4 ? fileDebounce.on || fileProc.running : mode === 7 && clipProc.running
    function emptyText() {
        var q = said.trim() && !drawerOn ? said.trim() : query.trim()
        return busy ? "…" : Config.t(mode === 3 ? (q ? "launcher.empty-sum" : "launcher.empty-calc") : q ? "launcher.empty-none"
            : mode === 4 ? "launcher.empty-file" : mode === 6 ? "launcher.empty-windows" : mode === 7 ? (Config.has("cliphist") ? "launcher.empty-clips" : "clipboard.noCliphist") : mode === 1 ? "launcher.empty-shell" : "launcher.empty-query")
    }
    property int way: 0             // the side one went to last: -1 left, 1 right, 0 one wrote
    function step(d) { var n = Math.max(houses.length, 1); way = d; selIdx = (selIdx + d + n) % n }
    function choose(i) { way = i === selIdx ? way : (i - selIdx + 12) % 12 < 6 ? 1 : -1; selIdx = i }
    readonly property int lowest: cmdMode || !houses.length ? 0 : -1        // above the list are the programs
    // the wheel: through the list where there is one, else the hand on the clock
    function scroll(d) {
        var most = Math.max(0, results.length - 6)
        if (!most) { rsel = Math.max(lowest, Math.min(rsel + d, results.length - 1)); return }
        first = Math.max(0, Math.min(first + d, most))
        if (rsel >= 0) rsel = Math.max(first, Math.min(rsel, first + 5))
    }
    property string armed: ""        // a power action waiting for its second Enter
    Timer { running: root.armed !== ""; interval: 3000; onTriggered: root.armed = "" }

    function cycleMode(dir) { way = dir; mode = (mode + dir + modes.length) % modes.length; rsel = 0; route() }
    onModeChanged: { early = 0; results = []; if (mode === 7) clipProc.reload(); if (cmdMode && drawer.p > 0.5) riseAgain() }
    readonly property string modeName: small(modeDef.label)
    function small(w) { return w.charAt(0) + w.slice(1).toLowerCase() }

    // detect & consume a leading prefix while in Apps mode
    property bool consuming: false
    function detectPrefix() {
        if (mode !== 0) return false
        for (var i = 1; i < modes.length; i++) {
            if (input.text.indexOf(modes[i].px) === 0) {
                mode = i; rsel = 0
                consuming = true                                    // routed below, once
                input.text = input.text.slice(modes[i].px.length)   // consume → re-fires onTextChanged
                consuming = false
                route()
                return true
            }
        }
        return false
    }

    function handleQuery() {
        early = 0
        if (detectPrefix()) return
        if (consuming) return
        if (query !== "") said = query
        way = 0; route()
    }

    function route() {
        if (mode === 0) { rebuild(); return }
        var q = visible ? input.text.trim() : ""       // closed: nobody waits for an answer
        if      (mode === 1) results = shellProvider(q)
        else if (mode === 2) results = webProvider(q)
        else if (mode === 3) { if (q) calcDebounce.begin(); else { calcDebounce.end(); results = calcRows() } }
        else if (mode === 4) { if (q) fileDebounce.begin(); else { fileDebounce.end(); results = [] } }
        else if (mode === 5) results = settingsProvider(q)
        else if (mode === 6) results = windowProvider(q)
        else if (mode === 7) results = clipProvider(q)
        else if (mode === 8) results = glyphProvider(q)
        else if (mode === 9) results = powerProvider(q)
        rsel = 0
    }

    // ── providers ──
    function shellProvider(q) {
        if (!q) return []
        return [{ glyph:"$", primary: "$ " + q, secondary: Config.t("launcher.shell-hint"), badge:Config.t("launcher.badge-term"), act:"shell", copy:q }]
    }
    readonly property var webEngines: [
        { k:"w",   name:Config.t("launcher.engine-wikipedia"),   url:"https://" + (Config.uiLocale === "fr" ? "fr" : "en") + ".wikipedia.org/w/index.php?search=" },
        { k:"gh",  name:Config.t("launcher.engine-github"),           url:"https://github.com/search?q=" },
        { k:"yt",  name:Config.t("launcher.engine-youtube"),          url:"https://www.youtube.com/results?search_query=" },
        { k:"so",  name:Config.t("launcher.engine-stackoverflow"),   url:"https://stackoverflow.com/search?q=" },
        { k:"nix", name:Config.t("launcher.engine-nixos"),   url:"https://search.nixos.org/packages?query=" },
        { k:"aw",  name:Config.t("launcher.engine-archwiki"),        url:"https://wiki.archlinux.org/index.php?search=" }
    ]
    // default engine (no sub-shortcut) — configurable in Selene Control ▸ Intégrations
    readonly property var webDefaults: ({
        "duckduckgo": { name:Config.t("launcher.engine-duckduckgo"), url:"https://duckduckgo.com/?q=" },
        "google":     { name:Config.t("launcher.engine-google"),     url:"https://www.google.com/search?q=" },
        "brave":      { name:Config.t("launcher.engine-brave"),       url:"https://search.brave.com/search?q=" },
        "startpage":  { name:Config.t("launcher.engine-startpage"),   url:"https://www.startpage.com/sp/search?query=" }
    })
    function defaultEngine() { return webDefaults[Config.paletteWebDefault] || webDefaults["duckduckgo"] }
    function webProvider(q) {
        for (var i = 0; i < webEngines.length; i++) {
            var e = webEngines[i]
            if (q.indexOf(e.k + " ") === 0) {
                var rest = q.slice(e.k.length + 1)
                return [{ glyph:"?", primary: Config.t("launcher.web-search-prefix") + rest + Config.t("launcher.web-search-suffix"), secondary: e.name, badge:Config.t("launcher.badge-web"), act:"web", url: e.url + encodeURIComponent(rest) }]
            }
        }
        var de = defaultEngine()
        return [{ glyph:"?", primary: q ? Config.t("launcher.web-search-prefix") + q + Config.t("launcher.web-search-suffix") : Config.t("launcher.web-type-query"),
                  secondary: de.name + Config.t("launcher.web-engines-hint"),
                  badge:Config.t("launcher.badge-web"), act: q ? "web" : "", url: de.url + encodeURIComponent(q) }]
    }
    // every setting (settings-index.js), then whole chapters by their name and keywords
    readonly property var settingsList: {
        var ch = SettingsIndex.chapters.map(function(n) { return Config.t("control.chap" + n + "Name") })
        return SettingsIndex.rows.filter(function(r) { return Laptop.present || SettingsIndex.laptop.indexOf(r[0]) < 0 })
            .map(function(r) { return { key: r[0], name: Config.t(r[0]), more: [r[1]].concat(r[3]).filter(function(k) { return k }).map(function(k) { return Config.t(k) }), where: ch[r[2]] } })
            .concat(SettingsIndex.chapters.map(function(n, i) {
                return { key: "control.chap" + n + "Name", name: ch[i], more: [Config.t("control.chap" + n + "Keys")], where: small(Config.t("launcher.mode-reglages")) } }))
    }
    function settingsProvider(q) {
        return Search.rank(q, settingsList, function(s) { return [s.name, s.more] }, 30).map(function(s) {
            return { act: "settings", key: s.key, glyph: ":", primary: s.name, secondary: s.where, badge: Config.t("launcher.badge-set") } })
    }
    // open windows — plain copies, never the live objects
    function windowProvider(q) {
        var l = (Hyprland.toplevels ? Hyprland.toplevels.values : []).filter(function(t) { return t && t.address && t.title }).map(function(t) {
            return { address: String(t.address).replace(/^0x/, ""), title: t.title, app: (t.wayland && t.wayland.appId) || "", ws: (t.workspace && t.workspace.name) || "" } })
        return Search.rank(q, l, function(w) { return [w.title, [w.app]] }, 20).map(function(w) {
            return { act: "window", address: w.address, glyph: "@", primary: w.title, badge: Config.t("launcher.badge-win"),
                     secondary: w.app + (w.ws ? " · " + Config.t("launcher.workspace") + " " + w.ws.replace(/^special:/, "✦ ") : "") } })
    }
    // windows come, go and change their names while their list is open: it follows
    Connections { target: Hyprland; enabled: root.visible && root.mode === 6
        function onRawEvent(e) { if (/^(openwindow|closewindow|movewindowv2|windowtitlev2)$/.test(e.name)) again.start() } }
    Timer { id: again; interval: 120; onTriggered: {
        if (root.mode !== 6 || closeAnim.running) return
        var l = root.windowProvider(root.query.trim())
        if (JSON.stringify(l) !== JSON.stringify(root.results)) root.askAgain(function() { root.results = l })
    } }
    property var clips: []          // [{id, text}] newest first, read when the mode opens
    Process {
        id: clipProc
        function reload() { root.clips = []; if (Config.has("cliphist")) running = true }
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.clips = text.split("\n").map(function(l) { var t = l.indexOf("\t"); return t > 0 ? { id: l.slice(0, t), text: l.slice(t + 1) } : null })
                    .filter(function(c) { return c && /^\d+$/.test(c.id) && c.text.trim().length > 2 })
                if (root.mode === 7) { root.route(); root.answered() }
            }
        }
    }
    function clipProvider(q) {
        var k = Search.fold(q)
        return clips.filter(function(c) { return !k || Search.fold(c.text).indexOf(k) >= 0 }).slice(0, 30).map(function(c) {
            var img = /^\[\[ binary data /.test(c.text)
            return { act: "clip", id: c.id, isText: Search.isText(c.text), glyph: ";", primary: img ? Config.t("launcher.clip-image") : c.text.trim(), secondary: img ? c.text.replace(/[\[\]]/g, "").trim() : "", badge: Config.t("launcher.badge-clip") } })
    }
    function glyphProvider(q) {
        var fr = Config.uiLocale === "fr", found = Glyphs.find(q, 40)
        if (!q) {       // used last first
            var last = (Config.glyphRecents || []).map(function(g) { return Glyphs.all.find(function(x) { return x.g === g }) }).filter(function(x) { return x })
            found = last.concat(found.filter(function(x) { return last.indexOf(x) < 0 }))
        }
        return found.map(function(e) {
            var g = Search.toned(e, Config.glyphTone)
            return { act: "glyph", copy: g, plain: e.g, glyph: g, primary: Glyphs.named(e, fr), secondary: Config.t(Config.pasteDirect ? "launcher.paste-hint" : "launcher.glyph-hint"), badge: Config.t("launcher.badge-glyph") } })
    }
    // `sure`: asks for a second Enter
    readonly property var powerList: [
        { k: "lock",     kw: "verrouiller lock",                 cmd: ["loginctl", "lock-session"] },
        { k: "suspend",  kw: "veille suspend sleep",             cmd: ["systemctl", "suspend"] },
        { k: "reboot",   kw: "redemarrer reboot restart",        cmd: ["systemctl", "reboot"],   sure: true },
        { k: "firmware", kw: "bios uefi firmware restart redemarrer", cmd: ["systemctl", "reboot", "--firmware-setup"], sure: true },
        { k: "poweroff", kw: "eteindre shutdown power off",      cmd: ["systemctl", "poweroff"], sure: true },
        { k: "logout",   kw: "deconnexion log out quit session", cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"], sure: true }
    ]
    function powerProvider(q) {
        var l = powerList.filter(function(p) { return p.k !== "firmware" || LunarConsoleState.canFirmware })
        return (q ? Search.rank(q, l, function(p) { return [Config.t("power." + p.k), [p.kw]] }) : l).map(function(p) {
            return { act: "power", k: p.k, cmd: p.cmd, sure: !!p.sure, glyph: "!", primary: Config.t("power." + p.k), secondary: "", badge: Config.t("launcher.badge-power") } })
    }

    // sums copied before, newest first
    function calcRows() {
        return (Config.calcHistory || []).map(function(h) { return { glyph: "=", primary: h.r, secondary: h.q, badge: Config.t("launcher.badge-math"), act: "calc", q: h.q, copy: h.r } })
    }

    // async calc (qalc) + files (fd) — debounced, parsed into results
    Pause { id: calcDebounce; interval: 220; onTriggered: calcProc.ask() }
    Process {
        id: calcProc
        property string buf: ""
        property string asked: ""
        property string sum: ""
        // twice: the answer alone, and everything qalc says about it (calc-logic.js: does it mean anything?)
        function ask() {
            if (running || root.mode !== 3) return
            asked = input.text; sum = Calc.into(Calc.ask(asked, Config.uiLocale === "fr" || Qt.locale().decimalPoint === ",", Qt.locale().groupSeparator === "."))
            command = ["sh", "-c", "s=$1; shift; timeout 3 qalc -t -set 'prec 12' -set 'ignore dot off' \"$@\" -- \"$s\" </dev/null; [ $? = 124 ] && exit; printf '\\035'; timeout 3 qalc -set 'prec 12' \"$@\" -- \"$s\" </dev/null 2>&1", "_", sum].concat(Calc.options(sum)); running = true      // some sums have no end (factor(2^257-1)), and the next one waits for them
        }
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ calcProc.buf += t } }
        onExited: function() {
            var both = calcProc.buf.split("\x1d"), r = Calc.sense(calcProc.sum, both[1] || "") ? Calc.plain(both[0]) : ""; calcProc.buf = ""
            if (root.mode !== 3) return
            if (input.text !== calcProc.asked) { Qt.callLater(calcProc.ask); return }     // typed on meanwhile
            if (!input.text.trim()) { root.answered(); return }
            root.results = !r ? [] : [{ glyph:"=", primary: r, secondary:"= " + input.text + Config.t("launcher.calc-copy-hint"), badge:Config.t("launcher.badge-math"), act:"calc", q: input.text.trim(), copy:r.replace(/\u2212/g, "-") }]   // qalc prints a typographic minus: paste a real one
                .concat(root.calcRows())
            root.rsel = 0; root.answered()
        }
    }
    readonly property string homeDir: Config.paletteFileRoot || Quickshell.env("HOME")
    Pause { id: fileDebounce; interval: 250; onTriggered: {
        if (fileProc.running && fileProc.asked !== input.text.trim()) fileProc.running = false      // nobody waits for that one any more (it may even hang on a dead drive); its end asks again
        fileProc.ask()
    } }
    Process {
        id: fileProc
        property string asked: ""
        function ask() {
            var q = input.text.trim(); if (running || root.mode !== 4 || !q) return
            asked = q; command = ["fd", "--print0"].concat(Files.ask(q, root.homeDir, Quickshell.env("HOME"), Config.fileHidden).slice(1)); running = true      // a name may hold a line break
        }
        stdout: StdioCollector { id: filesOut }      // whole: a letter cut in two between pieces came out broken
        onExited: function() {
            if (root.mode !== 4) return
            if (input.text.trim() !== fileProc.asked) { Qt.callLater(fileProc.ask); return }
            root.results = Files.sort(filesOut.text.split("\0"), fileProc.asked, Quickshell.env("HOME")).map(function(f) {
                var end = /.\.([\w-]{1,7})$/.exec(f.name)
                return { glyph: f.folder ? "▸" : "/", primary: f.name.replace(/\n/g, " "), secondary: f.dir.replace(/\n/g, " "), badge: f.folder ? Config.t("launcher.badge-folder") : end ? end[1].toUpperCase() : Config.t("launcher.badge-file"), path: f.path, act: "file" }
            })
            root.rsel = 0; root.answered()
        }
    }

    // execute the focused result (alt = secondary action: copy/private/reveal)
    function execResult(alt) {
        if (mode === 0 && rsel < 0) { launch(houses[selIdx]); return }
        var r = results[rsel]; if (!r || !r.act) return
        var run = Quickshell.execDetached
        switch (r.act) {
        case "shell":    run(alt ? ["wl-copy", "--", r.copy] : ["kitty", "--hold", "sh", "-c", r.copy]); break
        case "web":      run(["xdg-open", r.url]); break
        case "copy":     run(["wl-copy", "--", r.copy]); break
        case "calc":     Config.calcHistory = Search.remember(Config.calcHistory, { q: r.q, r: r.copy }, 20, function(x) { return x.q }); Config.save(); run(["wl-copy", "--", r.copy]); break
        case "glyph":    Config.glyphRecents = Search.remember(Config.glyphRecents, r.plain, 24); Config.save(); run(["wl-copy", "--", r.copy]); if (alt !== Config.pasteDirect) run(["bash", Quickshell.shellPath("scripts/paste.sh")]); break
        case "qr":       CaptureState.share(r.text); break
        case "file":     run(["xdg-open", alt ? r.path.slice(0, r.path.lastIndexOf("/")) || "/" : r.path]); break
        case "settings": run(["timeout", "3", "qs", "ipc", "-c", "selene", "call", "settings", "find", r.key]); break
        case "clip":     take(r); if (alt !== Config.pasteDirect) run(["bash", Quickshell.shellPath("scripts/paste.sh")]); break
        case "window":   run(["sh", "-c", 'sleep 0.05; exec hyprctl --batch "$1"', "_", Workspaces.windowCall(r.address)]); break   // Hyprland ignores it while the launcher holds the keyboard
        case "action":
            var e = DesktopEntries.byId(r.id), l = e ? e.actions || [] : []
            for (var i = 0; i < l.length; i++) if (l[i].id === r.aid) { Config.recordAppUse(r.id); begin(e, l[i]); break }
            break
        case "extension": OrbitState.run(r); break
        case "power":
            var step = Search.confirmStep(armed, r.k, r.sure); armed = step.armed
            if (!step.go) return
            run(r.cmd); break
        }
        root.close()
    }

    // Ctrl+C: the chosen row, or the name of the chosen program where no list is. The launcher stays
    function copyRow() {
        var list = cmdMode || rsel >= 0, r = list ? results[rsel] : null
        if (r && r.act === "clip") take(r)      // all of it, not the piece that is shown
        else if (r || !list) Quickshell.execDetached(["wl-copy", "--", r ? r.copy || r.path || r.primary : (houses[selIdx] || {}).name || ""])
    }

    // from the history back to the clipboard; an entry that is gone meanwhile leaves the clipboard as it is
    function take(r) { Quickshell.execDetached(["bash", "-c", 'cliphist decode "$1" >/dev/null && cliphist decode "$1" | wl-copy $2', "_", r.id, r.isText ? "--type text/plain" : ""]) }

    onQueryChanged: handleQuery()

    PointerSense { id: ptr }
    function open()  { closeAnim.stop(); ptr.reset(); eclipseGlow = 0; ModalState.requestOpen("launcher"); swapArrival = CarouselManager.transitioning; surgeArmed = false; if (swapArrival || !Motion.on) dialProg = 1; if (CarouselManager.styled) { anim = 1; prog = 1 } dry = lake && Motion.on && !swapArrival && anim < 0.02 ? 120 : 0; mode = 0; results = []; rsel = 0; rebuild(); query = ""; visible = true; input.text = ""; input.forceActiveFocus(); focusDelay.restart(); openAnim.restart() }

    // open() gives the text field the focus at once, for letters that come before Qt calls the window active; once more when it surely is
    Timer { id: focusDelay; interval: 80; onTriggered: input.forceActiveFocus() }
    function close() { if (closeAnim.running) return; early = 0; openAnim.stop(); ModalState.released("launcher"); closeAnim.restart() }
    // mid-eclipse the window is still visible — treat as closed so re-summon reopens
    function toggle(){ (visible && !closeAnim.running) ? close() : open() }
    // DesktopEntry's method is execute(), NOT launch() (which doesn't exist → would throw).
    // Route through close() so ModalState is released — otherwise `active` stays "launcher"
    // and CarouselNav's prev/next arrows linger on screen after the app opens.
    // The selected house bursts into stardust as the disc eclipses — the app flies off.
    function launch(e) { var live = e ? DesktopEntries.byId(e.id) : null; if (live) { Config.recordAppUse(e.id); begin(live, live); if (mode === 0) { launchDust.burst(); ripple(1) } } root.close() }
    // the program, or one of its actions. execute() leaves out the terminal that btop, Vim and the like ask for: they ended at once, without a word
    function begin(e, what) { if (e.runInTerminal) Quickshell.execDetached({ command: ["kitty"].concat(Array.prototype.slice.call(what.command)), workingDirectory: e.workingDirectory }); else what.execute() }

    // ── open/close animation driver (0 = closed, 1 = open) ─────────────────
    property real anim: 0
    property real prog: 0           // linear reveal clock — staggers the house sweep-in
    property real eclipseGlow: 0    // gold rim flash while the disc collapses
    // the clock-dial story (DialRings + houses + ModalState.nightfall): 0 closed → 1 settled.
    // Arriving by a carousel swap shows it settled (no replay); typing is never gated on it.
    property real dialProg: 0
    property bool swapArrival: false
    readonly property bool lake: Config.menuScene !== "nebula"
    property bool surgeArmed: false  // rising edge = the rings' alignment "click" → rim surge
    readonly property int dialDur: Motion.pace(1200)
    // everything has its turn on that clock: lake, clock, programs, words, and last the keys at the foot. Closing runs it backwards
    function wave(a, b) { return Math.max(0, Math.min(1, (dialProg - a) / (b - a))) }
    property int dry: 0             // the lake first: so long until it lies under the clock
    ParallelAnimation {
        id: openAnim
        SequentialAnimation {
            PauseAnimation { duration: root.dry }
            NumberAnimation { target: root; property: "anim"; to: 1; duration: Motion.on ? 220 : 0; easing.type: Motion.easeOpen }
        }
        NumberAnimation { target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 8; easing.type: Easing.Linear }
        NumberAnimation { target: root; property: "dialProg"; to: 1; duration: (root.swapArrival || !Motion.on) ? 0 : root.dialDur; easing.type: Easing.Linear }
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "anim"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: CarouselManager.styled ? Easing.InExpo : Easing.InCubic }
            // reduced motion: the dial stays whole and fades with the disc (no dusk replay, no pop)
            NumberAnimation { target: root; property: "dialProg"; to: Motion.on ? Motion.shutTo : 1; duration: Motion.on ? Motion.shutDur : 0; easing.type: Easing.InCubic }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : root.lake ? 0 : 1; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0; root.anim = 0; root.query = ""; root.dialProg = 0; dial.drift = 0 } }
    }

    // ── shared ambience: pointer parallax (CosmicBackdropWindow reads ModalState) ──
    readonly property real parNX: parHover.hovered ? (parHover.point.position.x / width - 0.5) * 2 : 0
    readonly property real parNY: parHover.hovered ? (parHover.point.position.y / height - 0.5) * 2 : 0
    Binding { target: ModalState; property: "parX"; value: root.parNX; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: root.parNY; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "nightfall"; value: root.dialProg; when: root.visible }

    // 8-pointed compass star, used by the static canvas
    function drawStar(ctx, x, y, points, rOuter, rInner, fill) {
        ctx.beginPath()
        for (var i = 0; i < points * 2; i++) {
            var r = (i % 2 === 0) ? rOuter : rInner
            var a = (i * Math.PI / points) - Math.PI / 2
            var px = x + r * Math.cos(a), py = y + r * Math.sin(a)
            if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
        }
        ctx.closePath(); ctx.fillStyle = fill; ctx.fill()
    }

    // a wheel or two fingers, notch by notch
    component Wheel: WheelHandler {
        property real sum: 0
        signal turned(int d)
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(e) { sum += e.angleDelta.y; while (Math.abs(sum) >= 120) { var d = sum > 0 ? -1 : 1; sum += d * 120; turned(d) } }
    }
    component Heading: Column {
        property string title: ""
        property string sub: ""
        spacing: 2
        Text { textFormat: Text.PlainText
            width: 620; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: parent.title; color: Theme.moonstone
            font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight
        }
        Text { textFormat: Text.PlainText
            width: 620; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: parent.sub; color: Theme.tint(Theme.cyan, 0.7)
            font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 1
            SoftShade {}
        }
    }
    // one program in its seat on the lake: its icon in a moon of dark glass, a letter where there is none, the star of a favourite
    component Face: Item {
        id: face
        property var app: null
        property bool chosen: false
        property real outward: 0
        property real unit: 1
        readonly property string icon: app && app.icon ? app.icon : ""
        width: 46; height: 46; visible: opacity > 0.01
        HouseMoon {
            id: moon
            anchors.centerIn: parent; chosen: face.chosen; outward: face.outward; unit: face.unit; silver: Config.menuIcons === "silver" ? 1 : 0
            source: Config.iconUrl(face.icon)
        }
        Text { textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: moon.none && (face.icon === "" || face.icon in Config.iconCache)       // not while the icon is still being looked for
            text: face.app && face.app.name ? face.app.name.charAt(0).toUpperCase() : ""
            color: face.chosen ? Theme.gold : Theme.crystalGlow
            font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(18)
        }
        Text {       // right click; on the rim of the seat, not on the icon
            property real on: face.app && Config.isFavorite(face.app.id) ? 1 : 0
            Behavior on on { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            visible: on > 0.01; opacity: on; scale: 0.6 + 0.4 * on
            x: 41 - width / 2; y: 5 - height / 2
            text: "★"; color: Theme.gold; font.pixelSize: Theme.textSM; style: Text.Outline; styleColor: Painted.sky[0]
        }
    }

    Item {
        id: scope
        anchors.fill: parent
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }

        // backdrop is the shared CosmicBackdropWindow (continuous across carousel swaps)
        MouseArea { anchors.fill: parent; onClicked: root.close() }
        Wheel { onTurned: function(d) { if (root.cmdMode) root.scroll(d); else root.step(d) } }

        // everything below scales together as one unit (per-menu scale)
        DiscVeil {
            id: veil; menu: "launcher"; shown: root.visible; prog: root.anim; closing: closeAnim.running; zoom: Theme.discScale("launcher", root.height)
            DiscCrown {
                id: crown; host: veil; four: true; open: root.dialProg; choice: root.cmdMode || root.houses.length === 0 ? -1 : root.selIdx * 30
                // soft elliptical drop shadow under the disc of the earlier scene. What only that one shows is not loaded on the lake
                Loader {
                    anchors.fill: parent; active: !root.lake
                    sourceComponent: Canvas {
                        onPaint: {
                            var ctx = getContext("2d"); ctx.reset()
                            var g = ctx.createRadialGradient(260, 278, 117, 260, 278, 260)
                            g.addColorStop(0, "rgba(0,0,0,0.55)")
                            g.addColorStop(1, "rgba(0,0,0,0)")
                            ctx.fillStyle = g; ctx.fillRect(0, 0, 520, 520)
                        }
                    }
                }
                // the clock dial: engraved rings click into alignment, sun sets, moon crowns
                DialRings {
                    id: dial
                    discSize: crown.size
                    prog: root.dialProg
                    plain: root.lake
                    walk: crown.lamp; moonHere: crown.holds; moonSize: Dial.on ? Dial.moon : 1; sunShare: Dial.on ? Dial.more : 1
                    idle: root.visible && root.dialProg >= 1
                    onSettleChanged: if (settle >= 0.98 && root.visible && !closeAnim.running && !root.surgeArmed) root.surgeArmed = true
                }
            }
        Item {
            id: scaleWrap
            anchors.fill: parent; scale: veil.zoom
            opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

        // ── the chosen program's name and what it is, above the clock ──
        Item {
            id: heading
            anchors.horizontalCenter: disc.horizontalCenter
            anchors.bottom: disc.top
            anchors.bottomMargin: 104     // clears the great moon crowning the dial (orbit r=308)
            width: 620; height: words.height
            opacity: root.anim * root.wave(0.72, 0.94)
            readonly property string title: root.cmdMode ? root.modeName : !root.houses.length && root.query.trim() ? Config.t("launcher.no-app") : (root.houses[root.selIdx] || { name: "" }).name || ""
            readonly property string sub: root.cmdMode ? Config.t("launcher.prefix-hint").arg(root.modeDef.px) : root.subtitleFor(root.houses[root.selIdx])
            onTitleChanged: Qt.callLater(take)
            onSubChanged: Qt.callLater(take)
            // the old words go, the new ones come from the side one went to. A key that is held or quick typing only changes them
            property real turn: 1
            property int side: 0
            property double last: 0
            function take() {
                if (words.title === title && words.sub === sub) return
                var now = Date.now(), quick = now - last < 200; last = now
                if (!quick && Motion.on && root.visible && opacity > 0.02) { before.title = words.title; before.sub = words.sub; side = root.way; turning.restart() }
                words.title = title; words.sub = sub
            }
            NumberAnimation { id: turning; target: heading; property: "turn"; from: 0; to: 1; duration: Motion.pace(220) }
            Heading { id: before; opacity: Math.max(0, 1 - heading.turn / 0.4); visible: opacity > 0 }
            Heading { id: words; readonly property real t: Math.max(0, (heading.turn - 0.25) / 0.75); opacity: 1 - (1 - t) * (1 - t); x: heading.side * 14 * (1 - t) * (1 - t) }
        }

        // ── the astrolabe disc ───────────────────────────────────────────
        Item {
            id: disc
            // opening surge — a gold flare laps the rim as the disc summons (card-life)
            DiscSurge { anchors.fill: parent; own: true; trigger: root.surgeArmed; z: 60 }
            width: root.discSize; height: root.discSize
            anchors.centerIn: parent
            opacity: root.anim
            // open: gentle settle · close: collapse toward the centre (eclipse)
            scale: (0.92 + 0.08 * root.anim) * Motion.grow(root.prog, closeAnim.running)
            transformOrigin: Item.Center
            // pointer-depth parallax — the disc drifts a touch opposite the cursor
            transform: [
                Translate { x: Dial.leanX; y: Dial.leanY },
                // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
                Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
            ]

            // launch flourish — stardust burst at the selected house as the disc closes
            Stardust {
                id: launchDust
                z: 60
                x: root.cx + root.appRadius * Math.cos(root.selIdx * 30 * Math.PI / 180 - Math.PI / 2)
                y: root.cy + root.appRadius * Math.sin(root.selIdx * 30 * Math.PI / 180 - Math.PI / 2)
                tint: Theme.gold; travel: 42; count: 10; life: 460
            }

            // static linework of the earlier scene: rings, hairlines, dotted search circle, star.
            // Interior is TRANSPARENT (no fill): the shared backdrop shows through
            Loader {
                anchors.fill: parent; active: !root.lake
                sourceComponent: Canvas {
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var cx = 260, cy = 260
                        // cardinal hairlines (under everything)
                        ctx.lineWidth = 0.5; ctx.strokeStyle = Theme.tint(Theme.gold, 0.18)
                        ctx.beginPath(); ctx.moveTo(cx, 8); ctx.lineTo(cx, 512); ctx.moveTo(8, cy); ctx.lineTo(512, cy); ctx.stroke()
                        // middle ring (icon radius)
                        ctx.lineWidth = 0.5; ctx.strokeStyle = Theme.tint(Theme.gold, 0.22)
                        ctx.beginPath(); ctx.arc(cx, cy, 195, 0, 2 * Math.PI); ctx.stroke()
                        // (the r=248/258 rims now come from DialRings' engraved outer ring)
                        // dotted search circle around the centre (r=44)
                        ctx.setLineDash([2, 5]); ctx.lineWidth = 1
                        ctx.strokeStyle = Theme.tint(Theme.gold, 0.45)
                        ctx.beginPath(); ctx.arc(cx, cy, 44, 0, 2 * Math.PI); ctx.stroke()
                        ctx.setLineDash([])
                        // compass star
                        root.drawStar(ctx, cx, cy, 8, 11, 4, Theme.tint(Theme.starlight, 0.70))
                    }
                }
            }

            // ── 12 app houses ─────────────────────────────────────────────
            SlowPhase { id: bob; period: 4493; running: root.visible && Motion.on }      // 5200 ms, as fast as Qt ran them at 144 Hz (see MoonWidget)
            Repeater {
                model: 12                    // always the same twelve seats: only who sits there changes
                Item {
                    id: house
                    width: 46; height: 46
                    readonly property var now: root.houses[index] || null
                    property var app: null                     // also while it leaves
                    property var was: null                     // who sat there before fades into who comes
                    property real turn: 1
                    NumberAnimation { id: swap; target: house; property: "turn"; from: 0; to: 1; duration: 160; easing.type: Easing.InOutSine; onFinished: house.was = null }
                    onNowChanged: {
                        if (!now) return
                        var other = app && app.id !== now.id && root.lake && Motion.on && root.visible && here > 0.02
                        if (other && (!was || turn > 0.5)) was = app
                        app = now
                        if (other) swap.restart()
                    }
                    Component.onCompleted: app = now
                    property real here: now ? 1 : 0
                    Behavior on here { enabled: Motion.on && root.visible; NumberAnimation { duration: 170; easing.type: Easing.InOutSine } }
                    visible: here > 0.01
                    // staggered constellation-forming reveal: each house sweeps into its
                    // slot along the ring (angle from -12°, radius from 85%) on its beat
                    property real hp: { var t = Math.max(0, Math.min(1, (root.dialProg - 0.55 - index * 0.015) / 0.15)); return 1 - Math.pow(1 - t, 3) }
                    property real angle: (index * 30 - 12 * (1 - hp)) * Math.PI / 180 - Math.PI / 2
                    property bool sel: index === root.selIdx && !!now && !root.cmdMode
                    property real rest: root.cmdMode ? 1 : 0       // another search: the apps rest, their seats are dark
                    Behavior on rest { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.InOutSine } }
                    opacity: hp * here * (root.lake ? 1 : 1 - 0.65 * rest)
                    x: root.cx + root.appRadius * (0.85 + 0.15 * hp) * Math.cos(angle) - 23
                    y: root.cy + root.appRadius * (0.85 + 0.15 * hp) * Math.sin(angle) - 23
                    scale: (sel ? 1.18 : 1.0) * (0.7 + 0.3 * hp)
                    Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                    // gentle idle float, phase-offset per house (stops with the disc hidden)
                    transform: IdleBob { phase: index; amp: 3; turn: bob.p }

                    // the seat of the earlier scene: crystal tile, glow, icon, name under it
                    Loader {
                        anchors.fill: parent; active: !root.lake
                        sourceComponent: Item {
                            // bloom — white-hot core like the Archives' glowing book
                            GlowBloom { active: house.sel; pad: 16 }
                            // soft gold halo (selected) — slow breathing pulse
                            Item {
                                anchors.centerIn: parent
                                visible: house.sel
                                Rectangle { anchors.centerIn: parent; width: 72; height: 72; radius: 36; color: Theme.tint(Theme.gold, 0.12) }
                                Rectangle { anchors.centerIn: parent; width: 56; height: 56; radius: 28; color: Theme.tint(Theme.gold, 0.22) }
                                SequentialAnimation on opacity {
                                    running: house.sel && root.visible; loops: Animation.Infinite
                                    NumberAnimation { from: 1.0; to: 0.4; duration: 1800; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.4; to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
                                }
                                SequentialAnimation on scale {
                                    running: house.sel && root.visible; loops: Animation.Infinite
                                    NumberAnimation { from: 1.0; to: 1.12; duration: 1800; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 1.12; to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
                                }
                            }
                            // crystal seat — baked neutral tile art (idle/selected crossfade);
                            // the gold border below stays procedural so palettes keep tracking
                            Repeater {
                                model: ["house-seat", "house-seat-selected"]
                                Image {
                                    required property string modelData
                                    required property int index
                                    anchors.centerIn: parent
                                    width: 76; height: 76
                                    source: Config.assetUrl("ui/" + modelData + ".png")
                                    sourceSize: Qt.size(width, height)
                                    smooth: true; asynchronous: true
                                    opacity: house.sel === (index === 1) ? 1 : 0
                                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160 } }
                                }
                            }
                            // tile — gold/crystal border + faint selection wash over the seat
                            Rectangle {
                                anchors.fill: parent; radius: 9
                                color: house.sel ? Qt.rgba(36 / 255, 52 / 255, 108 / 255, 0.35) : "transparent"
                                border.color: house.sel ? Theme.tint(Theme.gold, 0.85) : Theme.tint(Theme.crystal, 0.32)
                                border.width: house.sel ? 1.8 : 1
                                Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 200 } }
                                Image {
                                    id: ico
                                    anchors.centerIn: parent; width: 26; height: 26
                                    // check-mode (2nd arg true) → "" when the icon can't be resolved in the
                                    // active theme, so we fall back to the letter instead of the magenta placeholder
                                    source: house.app && house.app.icon ? Config.iconUrl(house.app.icon) : ""
                                    fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
                                    visible: status === Image.Ready
                                }
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    visible: ico.status !== Image.Ready
                                    text: (house.app && house.app.name) ? house.app.name.charAt(0).toUpperCase() : "?"
                                    color: house.sel ? Theme.gold : Theme.crystalGlow
                                    font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(18)
                                }
                                // favorite star badge (right-click an app to pin/unpin)
                                Text {
                                    visible: house.app && Config.isFavorite(house.app.id)
                                    x: parent.width - width - 3; y: 2
                                    text: "★"; color: Theme.gold; font.pixelSize: Theme.textXS
                                }
                            }
                            // name caption under the hovered/selected house — ends the icon guessing (on the lake the title says it and the hand points here)
                            Text { textFormat: Text.PlainText
                                visible: house.sel
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.bottom; anchors.topMargin: 5
                                text: (house.app && house.app.name) || ""
                                color: Theme.moonstone
                                font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                                width: 92; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                                opacity: house.hp
                            }
                        }
                    }

                    readonly property real unit: scaleWrap.scale * (root.screen ? root.screen.devicePixelRatio : 1) * 1.18
                    Face { app: root.lake ? house.was : null; opacity: root.lake && house.was ? 1 : 0; chosen: house.sel; outward: index * 30; unit: house.unit }
                    Face { app: root.lake ? house.app : null; opacity: root.lake ? house.turn : 0; chosen: house.sel; outward: index * 30; unit: house.unit }
                    Rectangle { visible: root.lake && house.rest > 0; anchors.centerIn: parent; width: 52; height: 52; radius: 26; color: Painted.sky[0]; opacity: 0.66 * house.rest }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; enabled: !root.cmdMode && !!house.now
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: if (ptr.moved(this, mouseX, mouseY)) root.choose(index)
                        onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y)) root.choose(index) }
                        onClicked: function(e) {
                            root.choose(index)
                            // right-click pins/unpins (badge updates live; reorder applies next open)
                            if (e.button === Qt.RightButton) { if (house.app) Config.toggleFavorite(house.app.id); return }
                            root.launch(house.app)
                        }
                    }
                }
            }

            // ── center alidade (search) ───────────────────────────────────
            Rectangle {
                id: hubEdge; visible: false; width: input.width; height: input.height; layer.enabled: true
                readonly property real sharp: Math.max(1, veil.zoom * (root.screen ? root.screen.devicePixelRatio : 1))
                readonly property bool cutLeft: input.cursorPosition / Math.max(1, input.text.length) * input.contentWidth > input.width - 2
                readonly property bool cutRight: input.cursorPosition < input.text.length
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: hubEdge.cutLeft ? "transparent" : "white" }
                    GradientStop { position: 0.26; color: "white" }
                    GradientStop { position: 0.74; color: "white" }
                    GradientStop { position: 1; color: hubEdge.cutRight ? "transparent" : "white" } }
            }
            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: root.lake ? (hubTag.height + spacing) / 2 * (1 - hubTag.opacity) : 0       // alone it stands in the middle; without the lake a star is there
                spacing: 3
                property real typed: input.text !== "" ? 1 : 0        // what one writes is there at once
                Behavior on typed { enabled: Motion.on; NumberAnimation { duration: 90 } }
                opacity: Math.max(typed, root.wave(0.60, 0.80))

                // Real TextInput as the focus sink — a bare FocusScope doesn't reliably
                // receive key events without a focused child, which broke typing + Enter.
                TextInput {
                    id: input
                    focus: true
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 74; clip: true             // the dark of the hub, not its rim
                    horizontalAlignment: TextInput.AlignHCenter
                    color: Theme.moonstone
                    font.family: Theme.fontMono; font.pixelSize: Theme.cfs(16)
                    selectionColor: Theme.tint(Theme.gold, 0.35)
                    // longer than the hub: it runs out softly at the side
                    layer.enabled: contentWidth > width - 2
                    layer.textureSize: Qt.size(Math.ceil(width * hubEdge.sharp), Math.ceil(height * hubEdge.sharp))
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: hubEdge; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                    cursorVisible: blinkOn && activeFocus
                    Connections { target: ModalState; enabled: ModalState.active === "launcher"; function onTyped(s) { input.insert(input.cursorPosition, s) } }
                    property bool blinkOn: true
                    Timer { id: blink; interval: 1000; running: root.visible; repeat: true; onTriggered: input.blinkOn = !input.blinkOn }
                    onTextChanged: { root.query = text; blinkOn = true; if (root.visible) blink.restart() }
                    // Nav/launch keys intercepted here; Backspace + printable chars fall
                    // through to TextInput's native editing (which drives onTextChanged).
                    Keys.onPressed: function (e) {
                        var shift = (e.modifiers & Qt.ShiftModifier) !== 0
                        var ctrl  = (e.modifiers & Qt.ControlModifier) !== 0
                        if (ctrl && (e.key === Qt.Key_Right || e.key === Qt.Key_Left)) { CarouselManager.navigate(e.key === Qt.Key_Right ? 1 : -1); e.accepted = true; return }
                        if (e.key === Qt.Key_Escape) {
                            if (input.text !== "") { root.mode = 0; input.text = "" } else root.close()   // clear → Apps, else close
                            e.accepted = true
                        }
                        else if (e.key === Qt.Key_Backspace && input.text === "" && root.cmdMode) { root.mode = 0; root.route(); e.accepted = true }
                        else if (e.key === Qt.Key_Tab)     { root.cycleMode(1);  e.accepted = true }
                        else if (e.key === Qt.Key_Backtab) { root.cycleMode(-1); e.accepted = true }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.press(shift ? 2 : 1); e.accepted = true }
                        else if (ctrl && e.key === Qt.Key_C) { root.press(3); e.accepted = true }
                        else if (!root.cmdMode && root.drawerOn && (e.key === Qt.Key_Down || (e.key === Qt.Key_Up && root.rsel >= 0))) {
                            if (e.key === Qt.Key_Down) root.rsel = Math.min(root.rsel + 1, root.results.length - 1)
                            else root.rsel = Math.max(root.rsel - 1, root.lowest)
                            e.accepted = true
                        }
                        else if (e.key === Qt.Key_Down || (!root.cmdMode && e.key === Qt.Key_Right)) {
                            if (root.cmdMode) { var m = Math.max(root.results.length, 1); root.rsel = (root.rsel + 1) % m } else root.step(1)
                            e.accepted = true
                        }
                        else if (e.key === Qt.Key_Up || (!root.cmdMode && e.key === Qt.Key_Left)) {
                            if (root.cmdMode) { var m2 = Math.max(root.results.length, 1); root.rsel = (root.rsel - 1 + m2) % m2 } else root.step(-1)
                            e.accepted = true
                        }
                        else if (root.drawerOn && (e.key === Qt.Key_PageDown || e.key === Qt.Key_PageUp)) {
                            root.rsel = Math.max(root.lowest, Math.min(root.rsel + (e.key === Qt.Key_PageDown ? 6 : -6), root.results.length - 1)); e.accepted = true
                        }
                        else if (ctrl && e.key === Qt.Key_D) { if (!root.cmdMode && root.houses[root.selIdx]) Config.toggleFavorite(root.houses[root.selIdx].id); e.accepted = true }
                    }
                }
                Text { textFormat: Text.PlainText
                    id: hubTag
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 74; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                    text: root.cmdMode ? root.modeDef.label : Config.t("launcher.search-label")
                    color: root.cmdMode ? Theme.hue(root.modeDef.color) : Theme.textSecondary
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: root.cmdMode ? Font.Bold : Font.Normal
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: 200 } }
                    // fade out once the user starts typing (always show the mode tag in command mode)
                    opacity: (root.cmdMode || root.query === "") ? 1 : 0
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }
        }

        // ── what the search has found: a window beside the clock (on a narrow screen and without the lake: under it) ──
        Sheet {
            id: drawer
            // it goes with the menu; when the menu changes into the next one the veil takes it along
            shown: root.drawerOn && root.visible && (!closeAnim.running || Motion.shutTo > 0); atOnce: CarouselManager.styled || !root.visible
            openMs: Math.round(Motion.summonDur * 1.2)       // one is waiting for the answer
            zoom: scaleWrap.scale
            // whole pixels on the screen, counted from its middle
            function whole(v) { return Math.round(v * zoom) / zoom }
            // on the lake it stands beside the clock, if the screen is wide enough; else under the disc, on a short screen over its lower half.
            // Its upper edge has one place, whatever is found
            readonly property real roomRight: parent.width / 2 / zoom - 352 - 20
            readonly property bool beside: root.lake && roomRight >= 380
            readonly property real lowest: parent.height / 2 + parent.height / 2 / zoom     // the screen's lower edge in here
            readonly property real tallest: header.height + 42 + 6 * 44 - 2
            y: parent.height / 2 + whole(beside ? -tallest / 2 : Math.min(disc.y + disc.height + 10, lowest - tallest - 24) - parent.height / 2)
            x: parent.width / 2 + whole(beside ? 352 : -width / 2)
            readonly property int count: Math.min(6, root.kept.length)
            readonly property color ink: Theme.hue(root.look.color)
            width: whole(beside ? Math.min(480, roomRight) : 480); room: whole(24)
            property real tall: header.height + 42 + (count ? count * 44 - 2 : nothing.height)
            Behavior on tall { enabled: Motion.on && drawer.p > 0.5; NumberAnimation { duration: 200; easing.type: Easing.InOutSine } }
            height: whole(tall)
            radius: 14
            Wheel { onTurned: function(d) { if (root.drawerOn) root.scroll(d) } }

            // header: mode badge + echoed query
            Row {
                id: header
                x: 21; y: 15; spacing: 9; width: parent.width - 42; height: 26        // clear of the frame's corner stars
                Rectangle {
                    width: 24; height: 24; radius: 12; anchors.verticalCenter: parent.verticalCenter
                    color: "transparent"; border.color: drawer.ink; border.width: 1.4
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: root.look.glyph; color: drawer.ink; font.family: Theme.fontMono; font.pixelSize: Theme.textMD; font.weight: Font.Bold }
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter; radius: 4; height: 16; width: badgeT.implicitWidth + 12
                    color: Theme.tint(drawer.ink, 0.18)
                    Text { textFormat: Text.PlainText; id: badgeT; anchors.centerIn: parent; text: root.look.label; color: drawer.ink; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
                }
                Text { textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter; width: Math.max(20, header.width - x - (range.visible ? range.width + 12 : 0)); elide: Text.ElideLeft
                    text: root.drawerOn ? input.text : root.said; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textMD
                }
            }
            Text { textFormat: Text.PlainText
                id: range
                visible: root.kept.length > 6
                anchors.right: parent.right; anchors.rightMargin: 24; anchors.verticalCenter: header.verticalCenter
                text: (root.first + 1) + "–" + Math.min(root.first + 6, root.kept.length) + " / " + root.kept.length
                color: Theme.tint(Theme.mist, 0.62); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
            Rectangle { anchors.top: header.bottom; anchors.topMargin: 6; x: 21; width: parent.width - 42; height: 1; color: Qt.rgba(1,1,1,0.07) }

            // result rows: always the same seven, only what they say changes. Six show, the seventh comes in while they scroll
            Item {
                id: rows
                anchors.top: header.bottom; anchors.topMargin: 13
                x: 13; width: parent.width - 26; height: Math.max(0, parent.height - y - 14); clip: true
                property real gone: root.first            // so many rows have gone out above
                Behavior on gone { enabled: Motion.on && !root.fresh && drawer.p > 0.5; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                // the light on the chosen row glides from one to the next
                Rectangle {
                    property real at: root.markAt
                    Behavior on at { enabled: Motion.on && drawer.p > 0.5 && root.marked; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    y: (at - rows.gone) * 44; width: parent.width; height: 42; radius: 9
                    color: Theme.tint(drawer.ink, 0.16)
                    opacity: root.marked && root.kept.length > 0 ? 1 : 0
                    Behavior on opacity { enabled: Motion.on && drawer.p > 0.5; NumberAnimation { duration: 120 } }
                }
                Repeater {
                    model: 7
                    Item {
                        id: resRow
                        readonly property int at: Math.floor(rows.gone) + index
                        y: (at - rows.gone) * 44; width: parent.width; height: 42
                        readonly property var now: root.kept[at] || null
                        property var row: ({})
                        onNowChanged: if (now) row = now
                        Component.onCompleted: if (now) row = now
                        property real here: now ? 1 : 0
                        Behavior on here { enabled: Motion.on && drawer.p > 0.5; NumberAnimation { duration: 120 } }
                        readonly property bool armed: row.act === "power" && root.armed === row.k
                        readonly property bool path: row.act === "file"
                        readonly property real rise: { var t = Math.max(0, Math.min(1, (root.risen * 300 - index * 24) / 150)); return 1 - Math.pow(1 - t, 3) }
                        visible: here > 0.01 && y < parent.height
                        opacity: rise * here
                        transform: Translate { y: 8 * (1 - resRow.rise) }
                        Rectangle {
                            id: gcirc; anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 26; height: 26; radius: 13; color: Theme.tint(drawer.ink, 0.14)
                            border.color: Theme.tint(drawer.ink, 0.5); border.width: 1
                            Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: resRow.row.glyph || (resRow.row.primary||"?").charAt(0); color: drawer.ink; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(12) }
                        }
                        Column {
                            anchors.left: gcirc.right; anchors.leftMargin: 10; anchors.right: badgeR.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text { textFormat: Text.PlainText; width: parent.width; elide: resRow.path ? Text.ElideMiddle : Text.ElideRight; text: resRow.row.primary || ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.Bold }
                            Text { textFormat: Text.PlainText; width: parent.width; elide: resRow.path ? Text.ElideMiddle : Text.ElideRight; visible: text !== ""; text: resRow.armed ? Config.t("launcher.power-again") : resRow.row.secondary || ""; color: resRow.armed ? Theme.rose : Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                        }
                        Rectangle {
                            id: badgeR; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            radius: 3; height: 15; width: bt.implicitWidth + 10; color: "transparent"
                            border.color: Theme.tint(drawer.ink, 0.55); border.width: 1
                            Text { textFormat: Text.PlainText; id: bt; anchors.centerIn: parent; text: resRow.row.badge || ""; color: drawer.ink; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: root.drawerOn
                            onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y)) root.rsel = resRow.at }
                            onClicked: { root.rsel = resRow.at; root.execResult(false) } }
                    }
                }
            }
            // nothing there: said when the rows have gone, and it goes before others come
            Text { textFormat: Text.PlainText
                id: nothing
                property real empty: root.kept.length ? 0 : 1
                Behavior on empty { enabled: Motion.on && drawer.p > 0.5; NumberAnimation { duration: Motion.pace(220) } }
                readonly property real lift: { var t = Math.min(1, root.risen * 2); return 1 - Math.pow(1 - t, 3) }        // like the rows; `rise` is an id here
                opacity: lift * Math.max(0, root.kept.length ? empty * 6 - 5 : empty * 2 - 1); visible: opacity > 0.01
                transform: Translate { y: 8 * (1 - nothing.lift) }
                anchors.top: rows.top; x: 22; width: parent.width - 44; wrapMode: Text.Wrap; bottomPadding: 6
                // while rows come it stays what it was: "…" does not turn into "No results" on its way out
                readonly property string now: root.emptyText()
                function say() { if (!root.kept.length) text = now }
                onNowChanged: Qt.callLater(say)
                Connections { target: root; function onKeptChanged() { nothing.say() } }
                Component.onCompleted: text = now
                color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
        }

        // eclipse flash — gold ring riding the collapsing rim (close only)
        EclipseFlash {
            anchors.centerIn: disc
            width: root.discSize; height: root.discSize
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.anim
            minD: 80
        }

        // ── inline footer hint (family style: '·' separators, no keycap boxes) ──
        HintLine {
            id: hint
            readonly property string says: Config.t(root.cmdMode ? (root.query === "" ? "launcher.footer-mode" : root.mode === 4 ? "launcher.footer-file" : "launcher.footer-mode-typed")
                : root.query.trim() === "" ? "launcher.footer-hint" : root.rsel >= 0 ? "launcher.footer-list" : root.drawerOn ? "launcher.footer-found" : "launcher.footer-typed")
            property real up: 1
            onSaysChanged: if (Motion.on && root.visible && opacity > 0.02) other.restart(); else { other.stop(); text = says; up = 1 }
            Component.onCompleted: text = says
            SequentialAnimation {
                id: other
                NumberAnimation { target: hint; property: "up"; to: 0; duration: 90 }
                ScriptAction { script: hint.text = hint.says }
                NumberAnimation { target: hint; property: "up"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            }
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height / 2 * (1 - 1 / scaleWrap.scale) + (root.lake ? 22 : 55)
            opacity: root.drawerOn && !drawer.beside ? 0 : root.anim * root.wave(0.84, 1) * up       // the drawer may stand here
        }
        } }  // scaleWrap, veil
    }
}
