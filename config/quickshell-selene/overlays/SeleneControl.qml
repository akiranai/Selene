import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Selene Control — Réglages (selene-control/SELENE-CONTROL.md). Codex two-page spread:
// 8-chapter illuminated table of contents on the left, selected chapter's content on the
// right. Reads/writes Config (selene.json, live). The
// Raccourcis chapter renders bindings read-only via BindingModel (parsed hyprland.lua);
// inline editing + Lua write-back is a later step. `settings toggle` IPC / SUPER+, / Esc.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:settings"

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
        // jump to the n-th chapter of the spine (0 = first), opening Settings if needed
        function chapter(n: int): void {
            var o = root.chapterOrder
            if (n < 0 || n >= o.length) return
            root.cat = o[n]
            if (!root.visible) root.open()
        }
    }
    function stepChapter(d) {
        var o = root.chapterOrderFiltered
        if (!o.length) return
        var i = o.indexOf(root.cat)
        root.cat = o[i < 0 ? 0 : Math.max(0, Math.min(o.length - 1, i + d))]
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "settings" && root.visible) root.close()
        }
    }
    function open()   {
        closeAnim.stop()   // (no eclipseGlow here — settings has no rim-flash channel)
        ModalState.requestOpen("settings"); loadWallpapers(); loadLiveWallpapers(); refreshLwe(); loadLocales(); loadDecorPacks(); Effects.probeDynCursors(); loadRunningApps(); loadSysVersions()
        visible = true
        if (Motion.on) { prog = 0; openAnim.restart() } else prog = 1
        focusItem.forceActiveFocus()
    }
    function close()  {
        if (closeAnim.running) return
        if (root.editingLine >= 0) root.cancelEdit()
        ModalState.released("settings"); Config.save()
        openAnim.stop()
        if (Motion.on) closeAnim.restart()
        else { prog = 0; visible = false }
    }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    // codex choreography — the content page is readable first (within a disc's open time);
    // the spine settles alongside it
    property real prog: 0
    NumberAnimation { id: openAnim; target: root; property: "prog"; to: 1; duration: Motion.summonDur; easing.type: Easing.OutCubic }
    SequentialAnimation {
        id: closeAnim
        NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
        ScriptAction { script: root.visible = false }
    }
    // page reveal windows (cubic-out inside each window)
    readonly property real pageL: { var t = Math.max(0, Math.min(1, (prog - 0.10) / 0.60)); return 1 - Math.pow(1 - t, 3) }
    readonly property real pageR: { var t = Math.max(0, Math.min(1, prog / 0.55)); return 1 - Math.pow(1 - t, 3) }

    Timer { id: idleApply; interval: 700; onTriggered: Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/apply-idle.sh"]) }
    function scheduleIdleApply() { Config.save(); idleApply.restart() }
    // screensaver test: fires AFTER Settings has closed. Preview mode — mouse motion
    // doesn't exit (click/wheel does), unlike the real idle-triggered saver
    Timer { id: idleTestTimer; interval: 600; onTriggered: IdleState.enterPreview() }
    // pointer colour override → rebuild + reinstall the cursor theme (a few seconds;
    // the script hyprctl-setcursor's at the end so it applies live). Debounced past
    // Config.save() so the json is on disk when the script reads it.
    Timer { id: cursorThemeTimer; interval: 250
            onTriggered: Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/build-cursor-theme.sh")]) }
    // size needs no rebuild — setcursor rescales the theme live (env for XWayland
    // apps follows at next login via hyprland.lua's selene.json block)
    Timer { id: cursorSizeTimer; interval: 300
            onTriggered: Quickshell.execDetached(["hyprctl", "setcursor", "Selene-cursors", "" + Config.cursorSize]) }

    // ── Raccourcis editor: in-place key capture + Lua write-back via scripts/rebind.py ──
    // The panel holds exclusive keyboard focus while open, so we capture the combo straight
    // from Keys (the global-shortcut dispatch path is dead on this build). Editing only ever
    // rewrites the combo of one hl.bind() line; the dispatcher/action is left verbatim.
    property int editingLine: -1
    property var capMods: []
    property string capKey: ""
    property string capConflict: ""
    property string toast: ""
    property string scQuery: ""
    property int deletingLine: -1
    property bool addCapturing: false
    property bool adding: false
    property bool confirmingReset: false
    property string pendingMsg: ""

    function modsFromEvent(e) {
        var m = []
        if (e.modifiers & Qt.MetaModifier)    m.push("SUPER")
        if (e.modifiers & Qt.ControlModifier) m.push("CTRL")
        if (e.modifiers & Qt.AltModifier)     m.push("ALT")
        if (e.modifiers & Qt.ShiftModifier)   m.push("SHIFT")
        return m
    }
    function keyNameFromEvent(e) {
        var k = e.key
        if (k===Qt.Key_Super_L||k===Qt.Key_Super_R||k===Qt.Key_Shift||k===Qt.Key_Control||k===Qt.Key_Alt||k===Qt.Key_Meta||k===Qt.Key_AltGr||k===Qt.Key_CapsLock) return ""
        if (k>=Qt.Key_A && k<=Qt.Key_Z) return String.fromCharCode(k)
        if (k>=Qt.Key_0 && k<=Qt.Key_9) return String.fromCharCode(k)
        if (k>=Qt.Key_F1 && k<=Qt.Key_F12) return "F" + (k - Qt.Key_F1 + 1)
        switch (k) {
            case Qt.Key_Space: return "SPACE";          case Qt.Key_Tab: return "Tab"
            case Qt.Key_Left: return "left";            case Qt.Key_Right: return "right"
            case Qt.Key_Up: return "up";                case Qt.Key_Down: return "down"
            case Qt.Key_QuoteLeft: return "grave";      case Qt.Key_Comma: return "comma"
            case Qt.Key_Period: return "period";        case Qt.Key_Slash: return "slash"
            case Qt.Key_Minus: return "minus";          case Qt.Key_Equal: return "equal"
            case Qt.Key_BracketLeft: return "bracketleft";   case Qt.Key_BracketRight: return "bracketright"
            case Qt.Key_Semicolon: return "semicolon";  case Qt.Key_Apostrophe: return "apostrophe"
            case Qt.Key_Backslash: return "backslash";  case Qt.Key_Print: return "Print"
            case Qt.Key_Home: return "Home";            case Qt.Key_End: return "End"
            case Qt.Key_PageUp: return "Prior";         case Qt.Key_PageDown: return "Next"
            case Qt.Key_Delete: return "Delete";        case Qt.Key_Backspace: return "BackSpace"
        }
        if (e.text && e.text.length===1 && e.text.charCodeAt(0)>32) return e.text.toUpperCase()
        return ""
    }
    function sameMods(a, b) {
        if (a.length !== b.length) return false
        for (var i=0;i<a.length;i++) if (b.indexOf(a[i])<0) return false
        return true
    }
    function findConflict(mods, key) {
        var bs = BindingModel.bindings
        for (var i=0;i<bs.length;i++) {
            var b = bs[i]
            if (b.line === root.editingLine) continue
            if ((b.key||"").toUpperCase()===key.toUpperCase() && root.sameMods(mods, b.mods||[])) return BindingModel.label(b)
        }
        return ""
    }
    function captureKey(e) {
        var key = root.keyNameFromEvent(e)
        if (key === "") return
        root.capMods = root.modsFromEvent(e)
        root.capKey = key
        root.capConflict = root.findConflict(root.capMods, key)
    }
    function comboStr() { return root.capMods.concat([root.capKey]).join(" + ") }
    // Enter an empty submap (defined in hyprland.lua) so EVERY key reaches this surface during
    // capture — exclusive focus alone doesn't stop Hyprland from firing already-bound combos.
    function enterCapture() { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"selene-capture\")"]) }
    function exitCapture()  { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"]) }
    function startEdit(line) {
        if (line < 0) return
        root.editingLine = line; root.capMods = []; root.capKey = ""; root.capConflict = ""
        root.enterCapture()
        focusItem.forceActiveFocus()
    }
    function cancelEdit() { root.editingLine = -1; root.capMods = []; root.capKey = ""; root.capConflict = ""; root.exitCapture() }
    function runRebind(args, msg) {
        root.pendingMsg = msg
        rebindProc.command = ["python3", Quickshell.shellPath("scripts/rebind.py")].concat(args)
        rebindProc.buf = ""; rebindProc.running = true
    }
    function confirmEdit() {
        if (root.capKey === "" || root.editingLine < 0) return
        root.exitCapture()
        root.runRebind(["--line", String(root.editingLine), "--combo", root.comboStr()], Config.t("control.toastRebindUpdated"))
    }
    // delete a binding
    function startDelete(line) { if (line < 0) return; root.cancelEdit(); root.deletingLine = line }
    function cancelDelete()    { root.deletingLine = -1 }
    function confirmDelete()   { if (root.deletingLine < 0) return; root.runRebind(["--line", String(root.deletingLine), "--delete"], Config.t("control.toastRebindDeleted")) }
    // add a new exec binding
    function startAdd()        { root.adding = true; root.capMods = []; root.capKey = ""; root.capConflict = ""; addCmd.text = ""; addLbl.text = "" }
    function cancelAdd()       { root.adding = false; root.addCapturing = false; root.exitCapture(); root.capMods = []; root.capKey = "" }
    function startAddCapture() { root.addCapturing = true; root.capMods = []; root.capKey = ""; root.capConflict = ""; root.enterCapture(); focusItem.forceActiveFocus() }
    function confirmAdd() {
        if (root.capKey === "" || addCmd.text.trim() === "") return
        root.exitCapture()
        root.runRebind(["--add", "--combo", root.comboStr(), "--exec", addCmd.text.trim(), "--label", addLbl.text.trim()], Config.t("control.toastRebindAdded"))
    }
    // reset to the first-use snapshot
    function doReset() { root.confirmingReset = false; root.runRebind(["--reset"], Config.t("control.toastRebindReset")) }
    function showToast(t) { root.toast = t; toastTimer.restart() }

    // local search filter — independent of the Visualizer's shared BindingModel.query
    function rowsFor(cat) {
        var q = root.scQuery.trim().toLowerCase(), bs = BindingModel.bindings, res = []
        for (var i=0;i<bs.length;i++) {
            var b = bs[i]
            if (b.category !== cat) continue
            if (q !== "") {
                var combo = ((b.mods||[]).join(" ") + " " + b.key).toLowerCase()
                if (BindingModel.label(b).toLowerCase().indexOf(q)<0 && combo.indexOf(q)<0) continue
            }
            res.push(b)
        }
        return res
    }
    function scVisibleCount() {
        var q = root.scQuery.trim().toLowerCase(), bs = BindingModel.bindings
        if (q === "") return bs.length
        var n = 0
        for (var i=0;i<bs.length;i++) {
            var b = bs[i], combo = ((b.mods||[]).join(" ") + " " + b.key).toLowerCase()
            if (BindingModel.label(b).toLowerCase().indexOf(q)>=0 || combo.indexOf(q)>=0) n++
        }
        return n
    }

    Process { id: rebindProc; property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t) { rebindProc.buf += t } }
        onExited: {
            var ok = false; try { ok = JSON.parse(rebindProc.buf).ok === true } catch (e) {}
            root.showToast(ok ? root.pendingMsg : Config.t("control.toastWriteFailed"))
            if (ok) BindingModel.reload()
            // clear every transient editor state
            root.editingLine = -1; root.deletingLine = -1; root.addCapturing = false
            root.adding = false; root.confirmingReset = false
            root.capMods = []; root.capKey = ""; root.capConflict = ""
            root.exitCapture(); rebindProc.buf = ""
        }
    }
    Timer { id: toastTimer; interval: 2200; onTriggered: root.toast = "" }

    // ── Météore: geocoding (Open-Meteo) so the weather location is searchable ──
    property var geoResults: []
    Process { id: geoProc; property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t) { geoProc.buf += t } }
        onExited: {
            try {
                var r = JSON.parse(geoProc.buf), rs = r.results || []
                root.geoResults = rs.map(function(x) {
                    return { name: x.name, country: x.country || "", admin1: x.admin1 || "", lat: x.latitude, lon: x.longitude }
                })
            } catch (e) { root.geoResults = [] }
            geoProc.buf = ""
        }
    }
    function searchPlace(q) {
        if (!q || q.trim() === "") return
        geoProc.command = ["sh", "-c", "curl -sf 'https://geocoding-api.open-meteo.com/v1/search?name="
                           + encodeURIComponent(q.trim()) + "&count=6&language=fr'"]
        geoProc.buf = ""; geoProc.running = true
    }
    function pickPlace(r) {
        Config.weatherPlace = r.name; Config.weatherLat = r.lat; Config.weatherLon = r.lon; Config.save()
        root.geoResults = []
    }

    property int cat: 0
    // chapter CONTENT indices are stable (the visible: cat===N columns below);
    // chapterOrder decides the table-of-contents sequence: visual → behaviour →
    // surfaces/data → system → meta.
    // `keys` = translated keyword haystack for the TOC search (control.chap<X>Keys)
    readonly property var chapters: [
        { sigil: "✦", name: Config.t("control.chapAppearanceName"),     sub: Config.t("control.chapAppearanceSub"),    keys: Config.t("control.chapAppearanceKeys") },
        { sigil: "☾", name: Config.t("control.chapMotionName"),     sub: Config.t("control.chapMotionSub"),        keys: Config.t("control.chapMotionKeys") },
        { sigil: "◯", name: Config.t("control.chapSurfacesName"),      sub: Config.t("control.chapSurfacesSub"),      keys: Config.t("control.chapSurfacesKeys") },
        { sigil: "⌨", name: Config.t("control.chapShortcutsName"),    sub: "",                                       keys: Config.t("control.chapShortcutsKeys") },
        { sigil: "☁", name: Config.t("control.chapWeatherName"),       sub: Config.t("control.chapWeatherSub"),       keys: Config.t("control.chapWeatherKeys") },
        { sigil: "⚙", name: Config.t("control.chapIntegrationsName"),  sub: Config.t("control.chapIntegrationsSub"),  keys: Config.t("control.chapIntegrationsKeys") },
        { sigil: "ⓘ", name: Config.t("control.chapAboutName"),      sub: Config.t("control.chapAboutSub"),         keys: Config.t("control.chapAboutKeys") },
        { sigil: "✶", name: Config.t("control.chapAstrolabeName"),     sub: Config.t("control.chapAstrolabeSub"),     keys: Config.t("control.chapAstrolabeKeys") },
        { sigil: "⤢", name: Config.t("control.chapScalesName"),      sub: Config.t("control.chapScalesSub"),        keys: Config.t("control.chapScalesKeys") },
        { sigil: "❖", name: Config.t("control.chapNotifName"),       sub: Config.t("control.chapNotifSub"),         keys: Config.t("control.chapNotifKeys") },
        { sigil: "☽", name: Config.t("control.chapLockName"),        sub: Config.t("control.chapLockSub"),          keys: Config.t("control.chapLockKeys") },
        { sigil: "➤", name: Config.t("control.chapCursorName"),      sub: Config.t("control.chapCursorSub"),        keys: Config.t("control.chapCursorKeys") }
    ]
    readonly property var chapterOrder: [0, 2, 1, 11, 9, 10, 4, 7, 3, 5, 8, 6]
    // TOC search — matches chapter name, subtitle and keyword haystack
    property string chapterQuery: ""
    readonly property var chapterOrderFiltered: {
        var q = chapterQuery.trim().toLowerCase()
        if (!q) return chapterOrder
        var out = []
        for (var i = 0; i < chapterOrder.length; i++) {
            var ch = chapters[chapterOrder[i]]
            if ((ch.name + " " + ch.sub + " " + (ch.keys || "")).toLowerCase().indexOf(q) >= 0)
                out.push(chapterOrder[i])
        }
        return out
    }
    function subFor(i) { return i === 3 ? (BindingModel.bindings.length + Config.t("control.bindingsCountSuffix")) : root.chapters[i].sub }
    readonly property var accentSwatches: [ Theme.gold, Theme.cyan, Theme.magenta, Theme.aurora,
                                            Theme.rose, Theme.crystal, Theme.teal, Theme.starlight ]

    // ── font + wallpaper pickers (Apparence) ──────────────────────────────
    readonly property var serifFonts: [ {key:"DM Serif Display",label:Config.t("control.fontSerifDmSerif")}, {key:"Cormorant",label:Config.t("control.fontSerifCormorant")}, {key:"Lora",label:Config.t("control.fontSerifLora")} ]
    readonly property var sansFonts:  [ {key:"DM Sans",label:Config.t("control.fontSansDmSans")}, {key:"Inter",label:Config.t("control.fontSansInter")}, {key:"Fira Sans",label:Config.t("control.fontSansFiraSans")} ]
    readonly property var monoFonts:  [ {key:"Space Grotesk",label:Config.t("control.fontMonoSpaceGrotesk")}, {key:"JetBrains Mono",label:Config.t("control.fontMonoJetBrains")} ]
    // ── UI language ── built-in French (strings/fr.json) + any ~/.config/selene/lexicon.<code>.json
    property var localeFiles: []   // locale codes discovered as translation override files
    // autonyms — a language is always listed in its own name, so these are NOT translated
    readonly property var localeNames: ({ "fr":"Français", "en":"English", "es":"Español", "de":"Deutsch",
        "it":"Italiano", "pt":"Português", "nl":"Nederlands", "pl":"Polski", "ru":"Русский",
        "uk":"Українська", "ja":"日本語", "zh":"中文", "ko":"한국어", "ar":"العربية", "tr":"Türkçe" })
    function localeName(code) { return root.localeNames[code] || code.toUpperCase() }
    readonly property var localeOpts: {
        var seen = ({ "fr": true }), a = [ {key:"fr", label: root.localeName("fr")} ]   // French is built-in
        for (var i = 0; i < root.localeFiles.length; i++) {
            var c = root.localeFiles[i]
            if (c && !seen[c]) { seen[c] = true; a.push({ key:c, label: root.localeName(c) }) }
        }
        return a
    }
    property Process localeListProc: Process {
        command: ["sh","-c","ls -1 \"$HOME/.config/selene/\" 2>/dev/null | sed -n 's/^lexicon\\.\\(.*\\)\\.json$/\\1/p'"]
        property var _l: []
        stdout: SplitParser { onRead: function(l){ if (l) root.localeListProc._l.push(l.trim()) } }
        onExited: function(){ root.localeFiles = root.localeListProc._l.slice(); root.localeListProc._l = [] }
    }
    function loadLocales() { localeListProc.running = true }
    // command-palette (Intégrations)
    readonly property var webEngineOpts: [ {key:"duckduckgo",label:Config.t("control.webDuckDuckGo")}, {key:"google",label:Config.t("control.webGoogle")}, {key:"brave",label:Config.t("control.webBrave")} ]
    readonly property var fileRoots: [ {key:Quickshell.env("HOME"),label:Config.t("control.fileRootHome")}, {key:Quickshell.env("HOME")+"/Documents",label:Config.t("control.fileRootDocuments")}, {key:Quickshell.env("HOME")+"/.config",label:Config.t("control.fileRootConfig")} ]
    function hexValid(s) { return /^#[0-9a-fA-F]{6}$/.test(s) }

    // ── Astrolabe chapter (cat 8) ── module map + display/data options
    readonly property var astroModules: [
        {key:"cpu",label:Config.t("control.astroModCpu")},        {key:"ram",label:Config.t("control.astroModRam")},
        {key:"swap",label:Config.t("control.astroModSwap")},                    {key:"net",label:Config.t("control.astroModNet")},
        {key:"disk",label:Config.t("control.astroModDisk")},                  {key:"temp",label:Config.t("control.astroModTemp")},
        {key:"gpu",label:Config.t("control.astroModGpu")},    {key:"bat",label:Config.t("control.astroModBat")}
    ]
    function astroModuleOn(key) { var m = Config.astrolabeModules || ({}); return m[key] !== false }
    function setAstroModule(key, v) {
        var m = Object.assign({}, Config.astrolabeModules || ({})); m[key] = v
        Config.astrolabeModules = m; Config.save()
    }
    // ── Échelles chapter (cat 9) ── per-menu UI scale (keys match Theme.menuScale calls)
    readonly property var menuList: [
        {key:"launcher",   label:Config.t("control.menuLauncher")},
        {key:"console",    label:Config.t("control.menuConsole")},
        {key:"settings",   label:Config.t("control.menuSettings")},
        {key:"power",      label:Config.t("control.menuPower")},
        {key:"switcher",   label:Config.t("control.menuSwitcher")},
        {key:"calendar",   label:Config.t("control.menuCalendar")},
        {key:"journal",    label:Config.t("control.menuJournal")},
        {key:"workspaces", label:Config.t("control.menuWorkspaces")},
        {key:"astrolabe",  label:Config.t("control.menuAstrolabe")},
        {key:"skychart",   label:Config.t("control.menuSkychart")},
        {key:"meteore",    label:Config.t("control.menuMeteore")},
        {key:"shortcuts",  label:Config.t("control.menuShortcuts")}
    ]
    function menuScaleOf(key) { var m = Config.menuScales || ({}); return (m[key] && m[key] > 0) ? m[key] : 1.0 }
    function setMenuScale(key, v) {
        var m = Object.assign({}, Config.menuScales || ({})); m[key] = Math.round(v*20)/20
        Config.menuScales = m; Config.save()
    }
    readonly property var astroRefreshOpts: [ {key:"0.5",label:Config.t("control.astroRefreshHalf")}, {key:"1",label:Config.t("control.astroRefresh1")}, {key:"2",label:Config.t("control.astroRefresh2")}, {key:"5",label:Config.t("control.astroRefresh5")} ]
    readonly property var astroCountOpts:   [ {key:"3",label:"3"}, {key:"5",label:"5"}, {key:"8",label:"8"}, {key:"10",label:"10"} ]
    readonly property var astroSortOpts:    [ {key:"cpu",label:Config.t("control.astroSortCpu")}, {key:"mem",label:Config.t("control.astroSortMem")} ]
    readonly property var astroTempOpts:    [ {key:"celsius",label:"°C"}, {key:"fahrenheit",label:"°F"} ]
    property var wallpapers: []
    property Process wpListProc: Process {
        command: ["sh","-c","ls -1 \"$HOME/Pictures/Wallpapers/Selene/\" 2>/dev/null | grep -iE '\\.(png|jpe?g|webp)$'"]
        property var _l: []
        stdout: SplitParser { onRead: function(l){ if (l) root.wpListProc._l.push(l.trim()) } }
        onExited: function(){ root.wallpapers = root.wpListProc._l.slice(); root.wpListProc._l = [] }
    }
    function loadWallpapers() { wpListProc.running = true }

    // ── live wallpapers (Wallpaper Engine via linux-wallpaperengine) ──────────
    // Steam Workshop content for Wallpaper Engine (appid 431960). Hardcoded to the
    // default Steam library — see libraryfolders.vdf if WE is installed elsewhere.
    readonly property string weWorkshopDir: Quickshell.env("HOME") + "/.local/share/Steam/steamapps/workshop/content/431960"
    // is the linux-wallpaperengine renderer on PATH? drives the toggle/gallery grey-out
    property bool lweInstalled: false
    property Process lweDetectProc: Process {
        command: ["sh","-c","command -v linux-wallpaperengine >/dev/null 2>&1 && echo yes || echo no"]
        stdout: SplitParser { onRead: function(l){ root.lweInstalled = (l.trim() === "yes") } }
    }
    function refreshLwe() { lweDetectProc.running = true }
    property var liveWallpapers: []   // [{ id, title, preview }]
    property Process weListProc: Process {
        property var _l: []
        // emit one "id<TAB>title<TAB>previewPath" line per subscribed wallpaper
        command: ["sh","-c","d=\"" + root.weWorkshopDir + "\"; [ -d \"$d\" ] || exit 0; for p in \"$d\"/*/; do id=$(basename \"$p\"); [ -f \"$p/project.json\" ] || continue; t=$(jq -r '.title // empty' \"$p/project.json\" 2>/dev/null); pv=$(ls \"$p\"preview.* 2>/dev/null | head -1); printf '%s\\t%s\\t%s\\n' \"$id\" \"$t\" \"$pv\"; done"]
        stdout: SplitParser { onRead: function(l){ if (!l) return; var a = l.split("\t"); root.weListProc._l.push({ id: a[0]||"", title: a[1]||"", preview: a[2]||"" }) } }
        onExited: function(){ root.liveWallpapers = root.weListProc._l.slice(); root.weListProc._l = [] }
    }
    function loadLiveWallpapers() { weListProc.running = true }
    // expand a target to concrete output names ("*" = every screen, the "All screens" chip)
    function screensFor(screen) {
        if (screen === "*") { var a = []; for (var i = 0; i < Quickshell.screens.length; i++) a.push(Quickshell.screens[i].name); return a }
        return screen ? [screen] : []
    }
    // re-launch the live renderers so fps/audio/scaling flag changes take effect
    function reapplyLive() { Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/apply-wallpapers.sh"]) }
    // per-monitor live-wallpaper settings (fps/scale/audio) — override map, falling back to the global.
    function lwSetting(screen, key) {
        var glob = key === "fps" ? Config.liveWallpaperFps
                 : key === "scale" ? Config.liveWallpaperScale
                 : key === "audio" ? Config.liveWallpaperAudio
                 : key === "volume" ? Config.liveWallpaperVolume
                 : key === "mouse" ? Config.liveWallpaperMouse
                 : key === "parallax" ? Config.liveWallpaperParallax
                 : key === "particles" ? Config.liveWallpaperParticles
                 : Config.liveWallpaperPause
        var m = Config.liveWallpaperByScreen || ({})
        var s = screen === "*" ? root.screensFor("*")[0] : screen   // "*" shows the first screen's value
        var o = s ? m[s] : null
        return (o && o[key] !== undefined) ? o[key] : glob
    }
    function lwSet(screen, key, val) {
        var ss = root.screensFor(screen); if (!ss.length) return
        var m = Object.assign({}, Config.liveWallpaperByScreen || ({}))
        for (var i = 0; i < ss.length; i++) { var o = Object.assign({}, m[ss[i]] || ({})); o[key] = val; m[ss[i]] = o }
        Config.liveWallpaperByScreen = m
        Config.save(); root.reapplyLive()
    }
    // ── About chapter: live stack versions (probed once per settings open) ──
    property string sysHyprland: ""
    property string sysQuickshell: ""
    function loadSysVersions() {
        if (sysHyprland === "") sysHyprProc.running = true
        if (sysQuickshell === "") sysQsProc.running = true
    }
    property Process sysHyprProc: Process {
        command: ["sh", "-c", "hyprctl version | head -1"]
        stdout: SplitParser { onRead: function(l) {
            var m = l.match(/Hyprland (\S+)/)
            if (m) root.sysHyprland = m[1].replace(/,$/, "")
        } }
    }
    property Process sysQsProc: Process {
        command: ["sh", "-c", "qs --version 2>/dev/null | head -1"]
        stdout: SplitParser { onRead: function(l) {
            var m = l.match(/Quickshell (\S+)/i)
            if (m) root.sysQuickshell = m[1]
        } }
    }

    // ── fullscreen-effects exclusions (Effects.gamesActive whitelist) ──────
    property var runningApps: []
    function loadRunningApps() { runAppsProc.buf = ""; runAppsProc.running = true }
    property Process runAppsProc: Process {
        command: ["hyprctl", "-j", "clients"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ root.runAppsProc.buf += t } }
        onExited: {
            var out = []
            try {
                var cs = JSON.parse(root.runAppsProc.buf)
                for (var i = 0; i < cs.length; i++) {
                    var c = (cs[i].class || cs[i].initialClass || "").toLowerCase()
                    if (c && out.indexOf(c) < 0) out.push(c)
                }
            } catch(e) {}
            out.sort(); root.runningApps = out; root.runAppsProc.buf = ""
        }
    }
    function addExclusion(id) {
        id = ("" + id).toLowerCase()
        var ex = (Config.effectsExclusions || []).slice()
        if (ex.indexOf(id) >= 0) return
        ex.push(id); Config.effectsExclusions = ex; Config.save()
    }
    function removeExclusion(id) {
        var ex = (Config.effectsExclusions || []).filter(function(e){ return e !== id })
        Config.effectsExclusions = ex; Config.save()
    }

    // ── per-wallpaper user properties (lwe --list-properties / --set-property) ──
    // Scenes ship their own knobs (colours, speeds, toggles); we list them from the
    // renderer, render boolean/slider/color rows, persist choices per workshop id
    // in Config.liveWallpaperProps, and relaunch with --set-property flags.
    property var weProps: []
    property bool wePropsLoading: false
    property string wePropsId: ""
    function weActiveId(screen) {
        var s = screen === "*" ? root.screensFor("*")[0] : screen
        var v = (s && root.wpFor(s)) || ""
        return v.indexOf("we:") === 0 ? v.substring(3) : ""
    }
    function loadWeProps(id) {
        if (!id || wePropsLoading) return
        wePropsId = id; weProps = []; wePropsLoading = true
        wePropsProc.buf = ""
        wePropsProc.command = ["timeout", "25", "linux-wallpaperengine", "--list-properties", id]
        wePropsProc.running = true
    }
    property Process wePropsProc: Process {
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ root.wePropsProc.buf += t } }
        onExited: { root.weProps = root.parseWeProps(root.wePropsProc.buf); root.wePropsProc.buf = ""; root.wePropsLoading = false }
    }
    function parseWeProps(text) {
        var out = []
        var saved = (Config.liveWallpaperProps || ({}))[wePropsId] || ({})
        var blocks = text.split(/\n(?=\S)/)
        for (var i = 0; i < blocks.length; i++) {
            var lines = blocks[i].split("\n")
            var m = lines[0].match(/^(\S+) - (\w+)\s*$/)
            if (!m) continue
            var p = { name: m[1], type: m[2], label: "", min: 0, max: 1, step: 0.1, value: "" }
            if (p.type !== "boolean" && p.type !== "slider" && p.type !== "color") continue
            for (var l = 1; l < lines.length; l++) {
                var t = lines[l].trim()
                if (t.indexOf("Text: ") === 0)  p.label = t.substring(6).replace(/<[^>]*>/g, "").trim()
                else if (t.indexOf("Min: ") === 0)   p.min  = parseFloat(t.substring(5)) || 0
                else if (t.indexOf("Max: ") === 0)   p.max  = parseFloat(t.substring(5)) || 1
                else if (t.indexOf("Step: ") === 0)  p.step = parseFloat(t.substring(6)) || 0.1
                else if (t.indexOf("Value: ") === 0) p.value = t.substring(7).trim()
            }
            if (!p.label) p.label = p.name.substring(0, 32)
            if (p.label.length > 48) p.label = p.label.substring(0, 48) + "…"
            if (saved[p.name] !== undefined) p.value = "" + saved[p.name]   // user's choice wins
            out.push(p)
        }
        return out
    }
    function setWeProp(name, val) {
        if (!wePropsId) return
        var all = Object.assign({}, Config.liveWallpaperProps || ({}))
        var cur = Object.assign({}, all[wePropsId] || ({}))
        cur[name] = val; all[wePropsId] = cur
        Config.liveWallpaperProps = all
        Config.save(); root.reapplyLive()
    }
    function resetWeProps(id) {
        if (!id) return
        var all = Object.assign({}, Config.liveWallpaperProps || ({}))
        delete all[id]
        Config.liveWallpaperProps = all
        Config.save(); root.reapplyLive()
        loadWeProps(id)   // re-read the scene defaults
    }
    // lwe colours are "r, g, b(, a)" floats 0-1 ↔ the picker's #rrggbb
    function weColorToHex(v) {
        var p = ("" + v).split(/[, ]+/).map(parseFloat)
        if (p.length < 3 || isNaN(p[0]) || isNaN(p[1]) || isNaN(p[2])) return "#ffffff"
        function h(x) { var s = Math.round(Math.max(0, Math.min(1, x)) * 255).toString(16); return s.length < 2 ? "0" + s : s }
        return "#" + h(p[0]) + h(p[1]) + h(p[2])
    }
    function hexToWeColor(hex) {
        var r = parseInt(hex.substr(1, 2), 16) / 255, g = parseInt(hex.substr(3, 2), 16) / 255, b = parseInt(hex.substr(5, 2), 16) / 255
        return r.toFixed(6) + " " + g.toFixed(6) + " " + b.toFixed(6)
    }
    // apply a Wallpaper Engine live wallpaper to one or all outputs (persists "we:<id>").
    // Leaves Config.wallpaper untouched so the lockscreen keeps its static fallback.
    function applyLiveWallpaper(id, screen) {
        if (!id || !root.lweInstalled || !Config.liveWallpaperEnabled) return
        var ss = root.screensFor(screen); if (!ss.length) return
        var m = Object.assign({}, Config.wallpapersByScreen || ({}))
        for (var i = 0; i < ss.length; i++) {
            Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/apply-live-wallpaper.sh", ss[i], id])
            m[ss[i]] = "we:" + id
        }
        Config.wallpapersByScreen = m
        Config.save()
    }

    // ── decor packs: bundled assets/decor/* + user ~/.config/selene/decor/* ──
    property var decorPacks: []
    property Process decorListProc: Process {
        property var _l: []
        command: ["sh", "-c", "ls -1 '" + Quickshell.shellPath("assets/decor") + "' 2>/dev/null; ls -1 \"$HOME/.config/selene/decor\" 2>/dev/null"]
        stdout: SplitParser { onRead: function(l){ if (l.trim()) root.decorListProc._l.push(l.trim()) } }
        onExited: function(){
            var seen = ({}), out = []
            for (var i = 0; i < decorListProc._l.length; i++) { var n = decorListProc._l[i]; if (!seen[n]) { seen[n] = true; out.push(n) } }
            root.decorPacks = out; decorListProc._l = []
        }
    }
    function loadDecorPacks() { decorListProc.running = true }
    readonly property string wpDir: Quickshell.env("HOME") + "/Pictures/Wallpapers/Selene/"

    // ── per-screen wallpaper ──────────────────────────────────────────────
    // Which monitor the gallery currently edits. Options come from Quickshell.screens.
    readonly property var screenOpts: {
        var a = []
        for (var i = 0; i < Quickshell.screens.length; i++) a.push({ key: Quickshell.screens[i].name, label: Quickshell.screens[i].name })
        if (a.length > 1) a.unshift({ key: "*", label: Config.t("control.screenAll") })   // broadcast to every screen
        return a
    }
    property string wpScreen: Quickshell.screens.length ? Quickshell.screens[0].name : ""
    // absolute path currently shown on a given output (per-screen override → global default → none).
    // For "*" (All screens) return the common value across every screen, else "" (no single highlight).
    function wpFor(screen) {
        var m = Config.wallpapersByScreen || ({})
        var fallback = Config.wallpaper ? wpDir + Config.wallpaper : ""
        if (screen === "*") {
            var ss = root.screensFor("*"); if (!ss.length) return ""
            var v0 = m[ss[0]] || fallback
            for (var i = 1; i < ss.length; i++) { if ((m[ss[i]] || fallback) !== v0) return "" }
            return v0
        }
        if (m[screen]) return m[screen]
        return fallback
    }
    // apply an absolute image path to one or all outputs and persist the override(s)
    function applyWallpaperPath(path, screen) {
        var ss = root.screensFor(screen); if (!ss.length) return
        var m = Object.assign({}, Config.wallpapersByScreen || ({}))
        for (var i = 0; i < ss.length; i++) {
            var s = ss[i]
            // drop any Wallpaper Engine renderer on this output so awww shows through
            // (CONT first so a power-saver-stopped renderer can be reaped, not just signalled)
            Quickshell.execDetached(["pkill","-CONT","-f","--","linux-wallpaperengine.*screen-root " + s])
            Quickshell.execDetached(["pkill","-f","--","linux-wallpaperengine.*screen-root " + s])
            Quickshell.execDetached(["awww","img", path, "-o", s, "--resize","crop","--crop-gravity","center","--transition-type","fade","--transition-duration","1"])
            m[s] = path
        }
        Config.wallpapersByScreen = m
        Config.wallpaper = path.split("/").pop()   // remember last as the global default (lockscreen/fallback)
        Config.save()
    }
    function applyWallpaper(name, screen) { applyWallpaperPath(wpDir + name, screen || root.wpScreen) }

    // import an arbitrary image: pick via zenity, copy into the Selene gallery, apply to wpScreen
    property string wpImportTarget: ""
    property Process wpImportProc: Process {
        property string _name: ""
        stdout: SplitParser { onRead: function(l){ if (l) root.wpImportProc._name = l.trim() } }
        onExited: function(){
            var n = root.wpImportProc._name; root.wpImportProc._name = ""
            if (n !== "") { root.loadWallpapers(); root.applyWallpaper(n, root.wpImportTarget) }
        }
    }
    // POSIX single-quote a string for safe interpolation into an `sh -c …` command (so a
    // localized dialog title/filter containing an apostrophe can't break out of the quoting).
    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function importWallpaper(screen) {
        wpImportTarget = screen || root.wpScreen
        wpImportProc._name = ""
        var imgFilter = Config.t("control.importImageFilter") + " | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP"
        wpImportProc.command = ["sh","-c",
            "f=$(zenity --file-selection --title=" + root.shq(Config.t("control.importImageTitle")) + " " +
            "--file-filter=" + root.shq(imgFilter) + " 2>/dev/null); " +
            "[ -z \"$f\" ] && exit 0; b=$(basename \"$f\"); " +
            "mkdir -p \"$HOME/Pictures/Wallpapers/Selene\"; cp -f \"$f\" \"$HOME/Pictures/Wallpapers/Selene/$b\" && echo \"$b\""]
        wpImportProc.running = true
    }
    // pick a sky background via zenity → store its ABSOLUTE path as an override (no copy;
    // Config.skyImage() makes it win over the generated sky). kind: "disc" | "switcher".
    property string skyPickKind: ""
    property Process skyPickProc: Process {
        property string _path: ""
        stdout: SplitParser { onRead: function(l){ if (l) root.skyPickProc._path = l.trim() } }
        onExited: function(){
            var p = root.skyPickProc._path; root.skyPickProc._path = ""
            if (p !== "") root.applySkyPick(root.skyPickKind, p)
        }
    }
    function pickSky(kind) {
        skyPickKind = kind; skyPickProc._path = ""
        var imgFilter = Config.t("control.importImageFilter") + " | *.png *.jpg *.jpeg *.webp *.gif *.PNG *.JPG *.JPEG *.WEBP *.GIF"
        skyPickProc.command = ["sh","-c",
            "f=$(zenity --file-selection --title=" + root.shq(Config.t("control.importImageTitle")) + " " +
            "--file-filter=" + root.shq(imgFilter) + " 2>/dev/null); " +
            "[ -z \"$f\" ] && exit 0; echo \"$f\""]
        skyPickProc.running = true
    }
    // shared apply for every sky-pick path (zenity, gallery thumb, wallpaper chip):
    // set the override, then — if imagemagick is present — measure the image's mean
    // luminance and auto-suggest a darkening tint amount so a bright pick stays readable.
    property string skyLumaKind: ""
    property Process skyLumaProc: Process {
        property string _v: ""
        stdout: SplitParser { onRead: function(l){ if (l) root.skyLumaProc._v = l.trim() } }
        onExited: {
            var m = parseFloat(root.skyLumaProc._v); root.skyLumaProc._v = ""
            if (isNaN(m)) return
            var amt = Math.round(Math.max(0, Math.min(0.6, (m - 0.45) * 1.5)) * 20) / 20
            var key = root.skyLumaKind === "lock" ? "lockSkyTintAmount"
                    : root.skyLumaKind === "switcher" ? "switcherSkyTintAmount" : "discSkyTintAmount"
            if (Config[key] !== amt) { Config[key] = amt; Config.save() }
        }
    }
    function applySkyPick(kind, path) {
        Config.setSky(kind, path)
        if (path && Config.has("magick")) {
            skyLumaKind = kind
            skyLumaProc.command = ["sh","-c","magick " + root.shq(path) + "[0] -resize 64x64 -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null"]
            skyLumaProc.running = true
        }
    }
    // first static wallpaper currently applied (per-monitor map first, global fallback)
    function currentWallpaperPath() {
        var m = Config.wallpapersByScreen || ({})
        for (var k in m) { var v = m[k]; if (v && v.indexOf("we:") !== 0) return v }
        return Config.wallpaper ? root.wpDir + Config.wallpaper : ""
    }

    // ── colour palettes (import .gpl / base16 / from wallpaper) ────────────
    readonly property string paletteScript: Quickshell.shellPath("scripts/import-palette.py")
    // apply a saved/imported palette: accent always, full token map only in "theme" mode
    // palette apply/save/delete live on Config (shared with Vision's editor);
    // these wrappers keep the historical call sites below unchanged.
    function applyPalette(p)     { Config.applyPalette(p) }
    function resetPalette()      { Config.resetPalette() }
    function deletePalette(name) { Config.deletePaletteEntry(name) }
    function savePalette(p)      { Config.savePaletteEntry(p) }
    // run the importer; stdout is one line of normalized palette JSON
    property Process palImportProc: Process {
        property string _buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ root.palImportProc._buf += t } }
        onExited: function(code){
            var raw = root.palImportProc._buf; root.palImportProc._buf = ""
            if (code !== 0 || raw.trim() === "") { if (code !== 0 && code !== 1) root.toast = Config.t("control.toastImportCancelled"); return }
            try { root.savePalette(JSON.parse(raw.trim())); root.toast = Config.t("control.toastPaletteImported") }
            catch (e) { root.toast = Config.t("control.toastPaletteUnreadable") }
            toastTimer.restart()
        }
    }
    // kind: "gpl" | "base16" | "wallpaper". File kinds open a zenity picker first.
    function importPalette(kind) {
        palImportProc._buf = ""
        if (kind === "wallpaper") {
            var wp = root.wpFor(root.wpScreen) || (Config.wallpaper ? root.wpDir + Config.wallpaper : "")
            if (!wp) { root.toast = Config.t("control.toastNoWallpaper"); toastTimer.restart(); return }
            palImportProc.command = [root.paletteScript, "--wallpaper", wp]
        } else {
            var flag = kind === "base16" ? "--base16" : "--gpl"
            var filt = kind === "base16" ? (Config.t("control.filterBase16Label") + " | *.yaml *.yml *.json")
                                         : (Config.t("control.filterGimpLabel") + " | *.gpl")
            var allFilt = Config.t("control.filterAllLabel") + " | *"
            palImportProc.command = ["sh","-c",
                "f=$(zenity --file-selection --title=" + root.shq(Config.t("control.importPaletteTitle")) +
                " --file-filter=" + root.shq(filt) + " --file-filter=" + root.shq(allFilt) + " 2>/dev/null); " +
                "[ -z \"$f\" ] && exit 1; exec " + root.paletteScript + " " + flag + " \"$f\""]
        }
        palImportProc.running = true
    }

    // ── reusable controls ────────────────────────────────────────────────
    component SectionTitle: Text { font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(20); color: Theme.moonstone; bottomPadding: 4 }
    component Info: Text { color: Qt.rgba(0.8,0.83,0.92,0.78); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); wrapMode: Text.WordWrap; width: parent ? parent.width : 300 }
    component ToggleRow: Item {
        id: tr
        property string label: ""; property string hint: ""; property bool value: false
        property bool enabled: true        // false → greyed out + clicks ignored
        signal changed(bool v)
        implicitHeight: 44; width: parent ? parent.width : 360
        opacity: tr.enabled ? 1 : 0.4
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text { text: tr.label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
            Text { text: tr.hint; visible: tr.hint !== ""; color: Qt.rgba(0.75,0.79,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
        }
        // moon-phase toggle: off = a thin pale crescent, on = the full gold moon (the shadow
        // disc slides off the face — the moon waxes)
        Item {
            id: moonTog
            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
            width: 24; height: 24
            property real lit: tr.value ? 1 : 0
            Behavior on lit { enabled: Motion.on; NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
            Rectangle { anchors.centerIn: parent; width: 34; height: 34; radius: 17   // soft halo when full
                        color: Theme.gold; opacity: 0.16 * moonTog.lit }
            Rectangle {
                id: moonFace
                anchors.fill: parent; radius: width / 2; clip: true
                color: Qt.tint(Theme.tint(Theme.moonstone, 0.55), Theme.tint(Theme.gold, moonTog.lit))
                border.color: moonTog.lit > 0.5 || moonHover.containsMouse ? Theme.gold : Theme.tint(Theme.gold, 0.45); border.width: 1
                Rectangle {           // the shadow disc
                    width: parent.width; height: parent.height; radius: width / 2
                    x: 4 + moonTog.lit * (parent.width + 2); y: 0
                    color: Qt.rgba(0.031, 0.047, 0.13, 1)
                }
            }
            MouseArea { id: moonHover; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                        enabled: tr.enabled; cursorShape: Qt.PointingHandCursor; onClicked: tr.changed(!tr.value) }
        }
    }
    component SliderRow: Item {
        id: sr
        property string label: ""; property real value: 0.5; property real from: 0.0; property real to: 1.0; property string suffix: ""
        signal moved(real v)
        implicitHeight: 50; width: parent ? parent.width : 360
        Text { text: sr.label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
        Text { anchors.right: parent.right; text: (Math.round(sr.value*100)/100) + sr.suffix; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(13) }
        Rectangle {
            id: track
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 6 }
            // an engraved rail: gold up to the value, faint beyond; the value is a star bead
            height: 2; radius: 1; color: Qt.rgba(1, 1, 1, 0.13)
            readonly property real frac: (sr.value - sr.from) / (sr.to - sr.from)
            readonly property real fx: parent.width * Math.max(0, Math.min(1, track.frac))
            Rectangle { height: parent.height; radius: 1; width: track.fx
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Theme.tint(Theme.gold, 0.45) }
                            GradientStop { position: 1; color: Theme.gold } } }
            Rectangle { width: 22; height: 22; radius: 11; color: Theme.gold; opacity: 0.18
                        x: track.fx - width / 2; y: (parent.height - height) / 2 }
            Text { text: "✦"; color: Qt.tint(Theme.moonstone, Theme.tint(Theme.gold, 0.35)); font.pixelSize: 17
                   x: track.fx - width / 2; y: (parent.height - height) / 2 }
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor
                function setFromX(mx){ var f=Math.max(0,Math.min(1,mx/track.width)); sr.moved(sr.from+f*(sr.to-sr.from)) }
                onPressed: function(e){ setFromX(e.x) }
                onPositionChanged: function(e){ if(pressed) setFromX(e.x) } }
        }
    }
    component Segmented: Row {
        id: seg
        property var options: []; property string value: ""
        signal picked(string key)
        spacing: 8
        Repeater { model: seg.options
            delegate: Rectangle {
                required property var modelData
                // engraved tab: hairline gold frame; the chosen one is struck in gold
                radius: 3; height: 28; width: segLabel.implicitWidth + 22
                color: seg.value===modelData.key ? Theme.gold : Qt.rgba(0.031, 0.047, 0.13, 0.6)
                border.color: seg.value===modelData.key ? Theme.gold : Theme.tint(Theme.gold, 0.4); border.width: 1
                Text { id: segLabel; anchors.centerIn: parent; text: modelData.label; color: seg.value===modelData.key ? Qt.rgba(0.031, 0.047, 0.13, 1) : Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.weight: seg.value===modelData.key ? Font.Medium : Font.Normal }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(modelData.key) } } }
    }
    // wrap-aware Segmented for full-width rows with 4+ / long / dynamic options —
    // pills flow onto extra lines instead of cropping at the column edge. Same API.
    // (Segmented above stays a Row for the short pickers embedded in label Rows.)
    component SegmentedWrap: Flow {
        id: segw
        property var options: []; property string value: ""
        signal picked(string key)
        width: parent ? parent.width : 360
        spacing: 8
        Repeater { model: segw.options
            delegate: Rectangle {
                required property var modelData
                // engraved tab: hairline gold frame; the chosen one is struck in gold
                radius: 3; height: 28; width: segwLabel.implicitWidth + 22
                color: segw.value===modelData.key ? Theme.gold : Qt.rgba(0.031, 0.047, 0.13, 0.6)
                border.color: segw.value===modelData.key ? Theme.gold : Theme.tint(Theme.gold, 0.4); border.width: 1
                Text { id: segwLabel; anchors.centerIn: parent; text: modelData.label; color: segw.value===modelData.key ? Qt.rgba(0.031, 0.047, 0.13, 1) : Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.weight: segw.value===modelData.key ? Font.Medium : Font.Normal }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: segw.picked(modelData.key) } } }
    }
    // HH:MM time field — validates on commit, normalises to zero-padded "HH:MM"
    component TimeField: Rectangle {
        id: tf
        property string value: "00:00"
        signal committed(string v)
        width: 84; height: 30; radius: 8
        color: Theme.indigo; border.color: tfIn.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
        TextInput {
            id: tfIn
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            verticalAlignment: TextInput.AlignVCenter
            text: tf.value
            color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(12)
            selectByMouse: true
            selectionColor: Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.35)
            onEditingFinished: {
                var m = /^([0-9]{1,2}):([0-9]{2})$/.exec(text)
                if (m && parseInt(m[1]) < 24 && parseInt(m[2]) < 60) {
                    var v = ("0" + m[1]).slice(-2) + ":" + m[2]
                    if (v !== tf.value) tf.committed(v); else text = v
                } else text = tf.value
            }
        }
    }
    // colour picker row: theme-token wells + free hex field (cursor trail tints)
    component ColorPick: Column {
        id: cp
        property string label: ""
        property string value: ""
        signal picked(string c)
        width: parent ? parent.width : 360
        spacing: 6
        Text { text: cp.label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
        Row { spacing: 8
            Repeater {
                model: [Theme.gold.toString(), Theme.starlight.toString(), Theme.cyan.toString(), Theme.astral.toString(), Theme.rose.toString(), Theme.accent.toString()]
                delegate: Rectangle { required property var modelData
                    readonly property bool sel: (cp.value || "").toLowerCase() === modelData.toLowerCase()
                    width: 26; height: 26; radius: 13
                    color: modelData
                    border.width: sel ? 2 : 1
                    border.color: sel ? Theme.moonstone : Theme.panelBorder
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cp.picked(modelData) } } }
            Rectangle { width: 96; height: 26; radius: 8
                color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                anchors.verticalCenter: parent.verticalCenter
                TextInput { anchors.fill: parent; anchors.leftMargin: 10; verticalAlignment: TextInput.AlignVCenter
                    color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(12); selectByMouse: true
                    text: cp.value
                    onEditingFinished: {
                        if (/^#[0-9a-fA-F]{6}$/.test(text)) { if (text.toLowerCase() !== cp.value) cp.picked(text.toLowerCase()) }
                        else text = cp.value
                    } } }
        }
    }
    // keycap chain for the Raccourcis chapter
    component KeyCap: Rectangle {
        property string text: ""; property int kind: 0
        height: 18; radius: 4; width: Math.max(20, kc.implicitWidth + 12)
        color: kind===0 ? Theme.void_ : kind===2 ? Qt.rgba(0.08,0.11,0.27,0.6) : Theme.indigo
        border.width: 1
        border.color: kind===0 ? Theme.tint(Theme.gold, 0.78) : kind===2 ? Theme.tint(Theme.cyan, 0.51) : Theme.crystal
        Text { id: kc; anchors.centerIn: parent; text: parent.text; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Bold
               color: parent.kind===0 ? Theme.gold : parent.kind===2 ? Theme.tint(Theme.cyan, 0.78) : Theme.starlight }
    }
    component Combo: Row {
        property var mods: []; property string mainKey: ""
        spacing: 3
        Repeater { model: parent.mods
            delegate: Row { spacing: 3
                KeyCap { text: modelData; kind: 0 }
                Text { text:"+"; color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter } } }
        KeyCap { text: (parent.mods && parent.mods.length===0) ? "—" : parent.mainKey; kind: (parent.mods && parent.mods.length===0) ? 2 : 1 }
    }
    component DropTitle: Row {
        property string head: ""; property string rest: ""
        spacing: 1
        Text { text: head; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(34); color: Theme.gold }
        Text { text: rest; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(21); color: Theme.moonstone; anchors.bottom: parent.bottom; anchors.bottomMargin: 4 }
    }

    FocusScope {
        id: focusItem
        anchors.fill: parent
        Keys.onPressed: function(e) {
            if (root.editingLine < 0 && !root.addCapturing && (e.modifiers & Qt.ControlModifier) && (e.key === Qt.Key_Right || e.key === Qt.Key_Left)) { CarouselManager.navigate(e.key === Qt.Key_Right ? 1 : -1); e.accepted = true; return }
            if (root.editingLine >= 0) {                       // capturing a new combo (edit)
                if (e.key === Qt.Key_Escape) { root.cancelEdit(); e.accepted = true; return }
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.confirmEdit(); e.accepted = true; return }
                root.captureKey(e); e.accepted = true; return
            }
            if (root.addCapturing) {                           // capturing a combo for a new binding
                if (e.key === Qt.Key_Escape || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    root.addCapturing = false; root.exitCapture(); e.accepted = true; return
                }
                root.captureKey(e); e.accepted = true; return
            }
            if (e.key === Qt.Key_Slash && root.cat === 3) { scSearch.forceActiveFocus(); e.accepted = true; return }
            // walk the spine
            if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) { root.stepChapter(e.key === Qt.Key_Down ? 1 : -1); e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
        }

        MouseArea { anchors.fill: parent; onClicked: root.close() }

        // ── codex card ─────────────────────────────────────────────────
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: 1080; height: 690; radius: 12   // 690: absorbs the TOC search row; chapter list + footer keep clear air
            // summon: the codex settles in (0.96 → 1) and fades with the page clock
            scale: Theme.menuScale("settings") * (0.96 + 0.04 * root.prog); transformOrigin: Item.Center
            opacity: Math.min(1, root.prog * 1.8)
            color: Qt.rgba(0.031,0.047,0.13,0.95)
            border.color: Theme.gold; border.width: 2
            MouseArea { anchors.fill: parent }
            Rectangle { anchors.fill: parent; anchors.margins: 5; radius: 8; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.51); border.width: 1; visible: !Ornaments.engraved }   // the engraved frame draws its own inner rule
            PanelFrame { anchors.fill: parent; z: 5 }   // ornate nine-patch frame

            // (no card header: the spine names the codex, each page has its own title plate)

            // the spine's edge — an engraved gold rule; its diamond breathes (the codex's idle life)
            Rectangle { id: spineRule
                        anchors { top: parent.top; bottom: parent.bottom; topMargin: 30; bottomMargin: 20 }
                        x: leftPage.x + leftPage.width + 14
                        width: 1; color: Theme.tint(Theme.gold, 0.55) }
            Rectangle {
                anchors { horizontalCenter: spineRule.horizontalCenter; top: parent.top; topMargin: 30 }
                width: 8; height: 8; radius: 4; color: Theme.gold
                rotation: 45
                SequentialAnimation on scale {
                    running: root.visible && Motion.on; loops: Animation.Infinite
                    NumberAnimation { to: 1.35; duration: 2600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0;  duration: 2600; easing.type: Easing.InOutSine }
                }
            }

            // ── LEFT PAGE — table of contents ──
            Item {
                id: leftPage
                anchors { left: parent.left; leftMargin: 30; top: parent.top; topMargin: 32; bottom: parent.bottom; bottomMargin: 24 }
                width: 220
                opacity: root.pageL
                transform: Translate { y: 10 * (1 - root.pageL) }
                Text { id: lTitle; text: Config.t("control.dropTitleHead") + Config.t("control.dropTitleRest")
                       font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(20); color: Theme.gold; leftPadding: 8 }
                Column {
                    anchors { top: lTitle.bottom; topMargin: 14; left: parent.left; right: parent.right }
                    spacing: 2
                    // TOC search — filters chapters by name/subtitle/keywords
                    Rectangle {
                        width: parent.width; height: 30; radius: 8
                        color: Theme.tint(Theme.indigo, 0.55)
                        border.color: tocSearch.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                        Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                               text: "⌕"; color: Theme.tint(Theme.moonstone, 0.55); font.pixelSize: 14 }
                        TextInput {
                            id: tocSearch
                            anchors { fill: parent; leftMargin: 28; rightMargin: 10 }
                            verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                            onTextChanged: root.chapterQuery = text
                            Keys.onEscapePressed: function(e) {
                                if (text !== "") { text = ""; e.accepted = true }   // 1st Esc clears; 2nd closes
                                else e.accepted = false
                            }
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !tocSearch.text
                                   text: Config.t("control.tocSearch"); color: Theme.tint(Theme.moonstone, 0.4); font: tocSearch.font }
                        }
                    }
                    Item { width: 1; height: 6 }
                    Repeater {
                        model: root.chapterOrderFiltered
                        delegate: Rectangle {
                            required property var modelData
                            readonly property int ci: modelData          // chapter CONTENT index
                            readonly property var ch: root.chapters[ci]
                            width: parent.width; height: 31; radius: 2
                            readonly property bool sel: root.cat===ci
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: sel ? Theme.tint(Theme.gold, 0.16) : (spineHover.containsMouse ? Theme.tint(Theme.gold, 0.06) : "transparent") }
                                GradientStop { position: 1; color: "transparent" } }
                            Rectangle { width: 2; height: parent.height; color: Theme.gold; visible: parent.sel }
                            Text { id: tocSigil
                                   anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                   text: ch.sigil; font.pixelSize: 15; color: root.cat===ci ? Theme.gold : Theme.tint(Theme.gold, 0.55)
                                   // the active chapter's sigil breathes
                                   SequentialAnimation on scale {
                                       running: root.cat===ci && root.visible && Motion.on; loops: Animation.Infinite
                                       onRunningChanged: if (!running) tocSigil.scale = 1
                                       NumberAnimation { to: 1.22; duration: 2000; easing.type: Easing.InOutSine }
                                       NumberAnimation { to: 1.0;  duration: 2000; easing.type: Easing.InOutSine }
                                   } }
                            Text { anchors { left: parent.left; leftMargin: 38; right: parent.right; verticalCenter: parent.verticalCenter }
                                   text: ch.name; elide: Text.ElideRight
                                   color: parent.sel ? Theme.gold : (spineHover.containsMouse ? Theme.moonstone : Theme.tint(Theme.moonstone, 0.72))
                                   font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13); font.weight: parent.sel ? Font.Medium : Font.Normal }
                            MouseArea { id: spineHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.cat = ci }
                        }
                    }
                }
                Text { anchors { bottom: parent.bottom; bottomMargin: 4; left: parent.left; leftMargin: 10 }   // off the corner filigree curl
                       text: Config.t("control.leftFooter"); color: Qt.rgba(0.6,0.65,0.8,0.68); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
            }

            // ── RIGHT PAGE — chapter content ──
            Item {
                id: rightPage
                anchors { right: parent.right; rightMargin: 34; top: parent.top; topMargin: 32; bottom: parent.bottom; bottomMargin: 24; left: spineRule.right; leftMargin: 30 }
                opacity: root.pageR
                transform: Translate { y: 10 * (1 - root.pageR) }
                Item { id: rTitle
                    width: parent.width; height: plateText.height + rSub.height + 4
                    Text { id: plateText; anchors.horizontalCenter: parent.horizontalCenter
                           text: root.chapters[root.cat].name
                           font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(22); color: Theme.gold }
                    // gold rules flank the plate, fading outward
                    Rectangle { anchors { verticalCenter: plateText.verticalCenter; right: plateText.left; rightMargin: 14; left: parent.left }
                                height: 1
                                gradient: Gradient { orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: "transparent" }
                                    GradientStop { position: 1; color: Theme.tint(Theme.gold, 0.7) } } }
                    Rectangle { anchors { verticalCenter: plateText.verticalCenter; left: plateText.right; leftMargin: 14; right: parent.right }
                                height: 1
                                gradient: Gradient { orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: Theme.tint(Theme.gold, 0.7) }
                                    GradientStop { position: 1; color: "transparent" } } }
                    Text { id: rSub; anchors { top: plateText.bottom; topMargin: 2; horizontalCenter: parent.horizontalCenter }
                           text: root.subFor(root.cat) !== "" ? root.subFor(root.cat)
                                 : (root.cat===3 ? Config.t("control.rSubShortcuts") : Config.t("control.rSubDefault"))
                           color: Theme.tint(Theme.moonstone, 0.55); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                }

                Flickable {
                    id: rFlick
                    anchors { top: rTitle.bottom; topMargin: 16; left: parent.left; right: parent.right; bottom: parent.bottom }
                    contentHeight: pages.height; clip: true; boundsBehavior: Flickable.StopAtBounds
                    // wheel scrolling bypasses Flickable's sluggish default — distance per
                    // notch is user-tunable (Interface ▸ Souris)
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(ev) {
                            rFlick.cancelFlick()
                            rFlick.contentY = Math.max(0, Math.min(Math.max(0, rFlick.contentHeight - rFlick.height),
                                                                   rFlick.contentY - ev.angleDelta.y * Config.uiScrollSpeed))
                        }
                    }
                    // chapter switch: scroll home + the incoming page rises in (the
                    // outgoing one is gone the same frame — the entrance masks the flip)
                    Connections {
                        target: root
                        function onCatChanged() {
                            rFlick.contentY = 0
                            if (Motion.on) { pageFlip.stop(); pageFlip.restart(); titleFlip.restart() }
                        }
                    }
                    ParallelAnimation {
                        id: pageFlip
                        NumberAnimation { target: pages; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: pagesTr; property: "y"; from: 10; to: 0; duration: 240; easing.type: Easing.OutCubic }
                    }
                    SequentialAnimation {
                        id: titleFlip
                        NumberAnimation { target: rTitle; property: "opacity"; to: 0.3; duration: 70 }
                        NumberAnimation { target: rTitle; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    }
                    Column {
                        id: pages; width: parent.width; spacing: 6
                        transform: Translate { id: pagesTr }

                        // 0 Apparence
                        Column { visible: root.cat===0; width: parent.width; spacing: 12
                            Text { text: Config.t("control.accentColor"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
                            Flow { width: parent.width; spacing: 10
                                Repeater { model: root.accentSwatches
                                    delegate: Rectangle { required property var modelData
                                        width: 36; height: 36; radius: 18; color: modelData
                                        border.width: Qt.colorEqual(Config.accent, modelData) ? 3 : 1
                                        border.color: Qt.colorEqual(Config.accent, modelData) ? Theme.moonstone : Theme.panelBorder
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Config.accent = modelData; Config.save() } } } } }
                            // custom hex accent
                            Row { spacing: 8
                                Rectangle { width: 30; height: 30; radius: 15; anchors.verticalCenter: parent.verticalCenter
                                    color: root.hexValid(hexInput.text) ? hexInput.text : Theme.indigo
                                    border.color: root.hexValid(hexInput.text) ? Theme.moonstone : Theme.panelBorder; border.width: 1 }
                                Rectangle { width: 130; height: 30; radius: 8; anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.indigo; border.color: hexInput.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                                    TextInput { id: hexInput; anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: Config.accent; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(13)
                                        selectionColor: Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.35); maximumLength: 7
                                        onAccepted: { if (root.hexValid(text)) { Config.accent = text; Config.save() } } } }
                                Text { text: "↵"; color: root.hexValid(hexInput.text) ? Theme.accent : Qt.rgba(1,1,1,0.3); font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                            }

                            // ── Palettes ──────────────────────────────────────────────
                            Row { spacing: 8; topPadding: 6
                                Text { text: Config.t("control.palettesTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; anchors.verticalCenter: parent.verticalCenter }
                                Item { width: 4; height: 1 }
                                Repeater {
                                    model: [ {k:"gpl", t:Config.t("control.palImportGpl")}, {k:"base16", t:Config.t("control.palImportBase16")}, {k:"wallpaper", t:Config.t("control.palImportWallpaper")} ]
                                    delegate: Rectangle { required property var modelData
                                        width: impLbl.implicitWidth + 18; height: 24; radius: 8
                                        color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text { id: impLbl; anchors.centerIn: parent; text: modelData.t; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.importPalette(modelData.k) }
                                    }
                                }
                            }
                            // reset-to-default + saved palette cards
                            Row { spacing: 8
                                Rectangle {
                                    width: rstLbl.implicitWidth + 18; height: 22; radius: 8
                                    color: Config.activePalette === "" ? Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.18) : Theme.indigo
                                    border.color: Config.activePalette === "" ? Theme.accent : Theme.panelBorder; border.width: 1
                                    Text { id: rstLbl; anchors.centerIn: parent; text: Config.t("control.paletteDefault"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetPalette() }
                                }
                            }
                            Flow { width: parent.width; spacing: 8
                                Repeater { model: Config.palettes || []
                                    delegate: Rectangle { required property var modelData
                                        readonly property bool active: Config.activePalette === modelData.name
                                        width: 168; height: 50; radius: 8; clip: true
                                        color: Theme.indigo
                                        border.color: active ? Theme.accent : Theme.panelBorder; border.width: active ? 2 : 1
                                        // bottom layer: clicking the card body applies the palette.
                                        // Declared first so the swatch + delete MouseAreas (below) sit on top.
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyPalette(modelData) }
                                        Column {
                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                                            spacing: 5
                                            Row {
                                                width: parent.width; spacing: 5
                                                Text { width: parent.width - 52; elide: Text.ElideRight; text: modelData.name || Config.t("control.paletteFallbackName")
                                                       color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.Bold }
                                                Text { text: modelData.mode === "theme" ? Config.t("control.paletteModeTheme") : Config.t("control.paletteModeAccent"); color: Theme.tint(Theme.cyan, 0.75)
                                                       font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter }
                                            }
                                            // swatch strip — click a swatch to set the accent; whole card applies the palette
                                            Row { spacing: 3
                                                Repeater { model: (modelData.swatches || []).slice(0, 9)
                                                    delegate: Rectangle { required property var modelData
                                                        width: 16; height: 16; radius: 3; color: modelData
                                                        border.color: Qt.colorEqual(Config.accent, modelData) ? Theme.moonstone : Qt.rgba(0,0,0,0.25); border.width: 1
                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: { Config.accent = parent.color; Config.save() } } }
                                                }
                                            }
                                        }
                                        // delete ×
                                        Text { anchors { top: parent.top; right: parent.right; margins: 4 } text: "✕"; font.pixelSize: Theme.textSM
                                               color: delH.hovered ? Theme.rose : Theme.tint(Theme.gold, 0.4)
                                               HoverHandler { id: delH }
                                               MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: root.deletePalette(modelData.name) } }
                                    }
                                }
                            }
                            Info { text: Config.t("control.paletteInfo") }

                            // ── Ornements (decor packs) — live swatch cards ───────────
                            // thumbnail resolution mirrors Config.decorFiles precedence:
                            // user ~/.config/selene/decor/<pack>/ wins over the bundled assets
                            component DecorThumb: Image {
                                property string pack: ""
                                property string file: ""
                                property bool triedBundled: false
                                source: pack === "" ? "" : "file://" + Quickshell.env("HOME") + "/.config/selene/decor/" + pack + "/" + file
                                onStatusChanged: if (status === Image.Error && !triedBundled) {
                                    triedBundled = true
                                    source = "file://" + Quickshell.shellPath("assets/decor/" + pack + "/" + file)
                                }
                                fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
                            }
                            Text { text: Config.t("control.decorTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 6 }
                            Flow {
                                width: parent.width; spacing: 8
                                Repeater {
                                    model: [""].concat(root.decorPacks || [])
                                    delegate: Rectangle {
                                        id: decorCard
                                        required property string modelData
                                        property bool on: Config.decorPack === modelData
                                        width: 110; height: 84; radius: 10
                                        color: on ? Theme.tint(Theme.gold, 0.10) : Theme.tint(Theme.indigo, 0.5)
                                        border.color: on ? Theme.gold : Theme.tint(Theme.crystal, dch.hovered ? 0.7 : 0.3)
                                        border.width: on ? 1.5 : 1
                                        Behavior on border.color { ColorAnimation { duration: 120 } }
                                        Column {
                                            anchors.centerIn: parent; spacing: 5
                                            Row {
                                                anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                                                visible: decorCard.modelData !== ""
                                                DecorThumb { pack: decorCard.modelData; file: "corner-filigree.png"; width: 36; height: 36 }
                                                DecorThumb { pack: decorCard.modelData; file: "rune-ring.png"; width: 36; height: 36 }
                                            }
                                            Text { visible: decorCard.modelData === ""; text: "∅"; color: Theme.textSecondary
                                                   font.pixelSize: 24; anchors.horizontalCenter: parent.horizontalCenter }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: decorCard.modelData === "" ? Config.t("control.decorNone") : decorCard.modelData
                                                color: decorCard.on ? Theme.gold : Theme.moonstone
                                                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10)
                                            }
                                        }
                                        HoverHandler { id: dch }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: { Config.decorPack = decorCard.modelData; Config.save() } }
                                    }
                                }
                            }
                            Info { text: Config.t("control.decorInfo") }

                            ToggleRow { label: Config.t("control.lunaison"); hint: Config.t("control.lunaisonHint"); value: Config.lunaison; onChanged: function(v){ Config.lunaison=v; Config.save() } }

                            SliderRow { label: Config.t("control.textSize"); from: 0.85; to: 1.6; suffix: "×"; value: Config.fontScale
                                onMoved: function(v){ Config.fontScale = Math.round(v*100)/100; Config.save() } }
                            Info { text: Config.t("control.textSizeInfo") }

                            Text { text: Config.t("control.fontTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 6 }
                            Text { text: Config.t("control.fontSerifLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            Segmented { options: root.serifFonts; value: Config.fontSerif; onPicked: function(k){ Config.fontSerif = k; Config.save() } }
                            Text { text: Config.t("control.fontSansLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Segmented { options: root.sansFonts; value: Config.fontSans; onPicked: function(k){ Config.fontSans = k; Config.save() } }
                            Text { text: Config.t("control.fontMonoLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Segmented { options: root.monoFonts; value: Config.fontMono; onPicked: function(k){ Config.fontMono = k; Config.save() } }

                            Text { text: Config.t("control.language"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            SegmentedWrap { options: root.localeOpts; value: Config.uiLocale || "en"; onPicked: function(k){ Config.uiLocale = k; Config.save() } }
                            Info { text: Config.t("control.languageInfo") }

                            Text { text: Config.t("control.mouseTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            SliderRow { label: Config.t("control.uiScrollSpeed"); from: 0.5; to: 4; suffix: "×"; value: Config.uiScrollSpeed; onMoved: function(v){ Config.uiScrollSpeed = Math.round(v*10)/10; Config.save() } }

                            Row { spacing: 10
                                Text { text: Config.t("control.wallpaperTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10; anchors.verticalCenter: parent.verticalCenter }
                                // import button → zenity file picker → copy into gallery → apply to wpScreen
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: impT.implicitWidth + 22; height: 24; radius: 8
                                    color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                    Text { id: impT; anchors.centerIn: parent; text: Config.t("control.wallpaperImport"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.importWallpaper(root.wpScreen) }
                                }
                            }
                            // per-monitor target selector (only shown with >1 screen)
                            Row { visible: root.screenOpts.length > 1; spacing: 8
                                Text { text: Config.t("control.screenLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); anchors.verticalCenter: parent.verticalCenter }
                                Segmented { options: root.screenOpts; value: root.wpScreen; onPicked: function(k){ root.wpScreen = k } }
                            }
                            Flow { width: parent.width; spacing: 10
                                Repeater { model: root.wallpapers
                                    delegate: Rectangle { required property var modelData
                                        readonly property bool sel: root.wpFor(root.wpScreen) === root.wpDir + modelData
                                        width: 104; height: 60; radius: 8; clip: true
                                        color: Theme.indigo
                                        border.width: sel ? 3 : 1
                                        border.color: sel ? Theme.accent : Theme.panelBorder
                                        Image { anchors.fill: parent; anchors.margins: 2; source: "file://" + root.wpDir + modelData
                                                fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyWallpaper(modelData, root.wpScreen) } } } }
                            Info { visible: root.wallpapers.length === 0; text: Config.t("control.wallpaperEmpty") }
                            Info { visible: root.screenOpts.length > 1; text: Config.t("control.wallpaperMultiScreen") }

                            // ── live wallpapers (Wallpaper Engine) ──
                            Text { text: Config.t("control.liveWallpaperTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 12 }
                            // master switch — greyed when the renderer isn't installed
                            ToggleRow {
                                label: Config.t("control.liveWallpaperEnableLabel"); hint: Config.t("control.liveWallpaperEnableHint")
                                value: Config.liveWallpaperEnabled; enabled: root.lweInstalled
                                onChanged: function(v){
                                    Config.liveWallpaperEnabled = v; Config.save()
                                    if (!v) { Quickshell.execDetached(["pkill","-CONT","-f","--","linux-wallpaperengine"]); Quickshell.execDetached(["pkill","-f","--","linux-wallpaperengine"]) }
                                    // reconcile every output: off → static fallback, on → respawn live
                                    Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/apply-wallpapers.sh"])
                                }
                            }
                            Info { visible: !root.lweInstalled; text: Config.t("control.liveWallpaperNotInstalled") }
                            // gallery — greyed/inert when disabled or the renderer is missing
                            Flow { width: parent.width; spacing: 10
                                readonly property bool live: root.lweInstalled && Config.liveWallpaperEnabled
                                opacity: live ? 1 : 0.4; enabled: live
                                Repeater { model: root.liveWallpapers
                                    delegate: Rectangle { required property var modelData
                                        readonly property bool sel: root.wpFor(root.wpScreen) === "we:" + modelData.id
                                        width: 104; height: 60; radius: 8; clip: true
                                        color: Theme.indigo
                                        border.width: sel ? 3 : 1
                                        border.color: sel ? Theme.accent : Theme.panelBorder
                                        Image { anchors.fill: parent; anchors.margins: 2; source: modelData.preview ? "file://" + modelData.preview : ""
                                                fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true }
                                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                    anchors.margins: 2; height: tl.implicitHeight + 4; radius: 6
                                                    color: Qt.rgba(0, 0, 0, 0.55); visible: modelData.title !== ""
                                            Text { id: tl; anchors.centerIn: parent; width: parent.width - 8; text: modelData.title
                                                   color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(8)
                                                   elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter } }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyLiveWallpaper(modelData.id, root.wpScreen) } } } }
                            Info { visible: root.lweInstalled && Config.liveWallpaperEnabled && root.liveWallpapers.length === 0; text: Config.t("control.liveWallpaperEmpty") }
                            // live-wallpaper settings — per the selected screen; relaunch on change (brief reload)
                            Column { width: parent.width; spacing: 4
                                readonly property bool live: root.lweInstalled && Config.liveWallpaperEnabled
                                opacity: live ? 1 : 0.4; enabled: live
                                Info { visible: root.screenOpts.length > 1; text: Config.t("control.liveWallpaperPerScreen") }
                                SliderRow { label: Config.t("control.liveWallpaperFpsLabel"); from: 15; to: 60; suffix: " fps"; value: root.lwSetting(root.wpScreen, "fps")
                                            onMoved: function(v){ root.lwSet(root.wpScreen, "fps", Math.round(v)) } }
                                Text { text: Config.t("control.liveWallpaperScaleLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                                SegmentedWrap { options: [ {key:"default", label:Config.t("control.liveScaleDefault")}, {key:"fill", label:Config.t("control.liveScaleFill")}, {key:"fit", label:Config.t("control.liveScaleFit")}, {key:"stretch", label:Config.t("control.liveScaleStretch")} ]
                                            value: root.lwSetting(root.wpScreen, "scale"); onPicked: function(k){ root.lwSet(root.wpScreen, "scale", k) } }
                                ToggleRow { label: Config.t("control.liveWallpaperAudioLabel"); hint: Config.t("control.liveWallpaperAudioHint")
                                            value: root.lwSetting(root.wpScreen, "audio"); onChanged: function(v){ root.lwSet(root.wpScreen, "audio", v) } }
                                SliderRow { visible: root.lwSetting(root.wpScreen, "audio") === true
                                            label: Config.t("control.lweVolume"); from: 0; to: 100; suffix: " %"; value: root.lwSetting(root.wpScreen, "volume")
                                            onMoved: function(v){ root.lwSet(root.wpScreen, "volume", Math.round(v/5)*5) } }
                                ToggleRow { label: Config.t("control.lweMouse"); hint: Config.t("control.lweMouseHint")
                                            value: root.lwSetting(root.wpScreen, "mouse"); onChanged: function(v){ root.lwSet(root.wpScreen, "mouse", v) } }
                                ToggleRow { label: Config.t("control.lweParallax")
                                            value: root.lwSetting(root.wpScreen, "parallax"); onChanged: function(v){ root.lwSet(root.wpScreen, "parallax", v) } }
                                ToggleRow { label: Config.t("control.lweParticles")
                                            value: root.lwSetting(root.wpScreen, "particles"); onChanged: function(v){ root.lwSet(root.wpScreen, "particles", v) } }
                                Text { text: Config.t("control.lwePause"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                                SegmentedWrap { options: [ {key:"always", label:Config.t("control.lwePauseAlways")},
                                                       {key:"active", label:Config.t("control.lwePauseActive")},
                                                       {key:"never",  label:Config.t("control.lwePauseNever")} ]
                                            value: root.lwSetting(root.wpScreen, "pause"); onPicked: function(k){ root.lwSet(root.wpScreen, "pause", k) } }

                                // ── per-wallpaper properties (--list-properties / --set-property) ──
                                Rectangle {
                                    id: wePropsDrop
                                    property bool open: false
                                    visible: root.weActiveId(root.wpScreen) !== ""
                                    width: parent.width; height: 30; radius: 8
                                    color: open ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Theme.indigo
                                    border.color: open ? Theme.accent : Theme.panelBorder; border.width: 1
                                    Row { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } spacing: 8
                                        Text { text: wePropsDrop.open ? "⌄" : "›"; color: Theme.accent; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: Config.t("control.lweProps"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: { wePropsDrop.open = !wePropsDrop.open
                                                             if (wePropsDrop.open) root.loadWeProps(root.weActiveId(root.wpScreen)) } }
                                }
                                Column {
                                    width: parent.width; spacing: 4
                                    visible: wePropsDrop.open && root.weActiveId(root.wpScreen) !== ""
                                    Info { visible: root.wePropsLoading; text: Config.t("control.lwePropsLoading") }
                                    Info { visible: !root.wePropsLoading && root.weProps.length === 0; text: Config.t("control.lwePropsEmpty") }
                                    Repeater {
                                        model: root.weProps
                                        delegate: Loader {
                                            id: wePropRow
                                            required property var modelData
                                            width: parent.width
                                            sourceComponent: modelData.type === "boolean" ? wePropBool
                                                           : modelData.type === "slider" ? wePropSlider
                                                           : modelData.type === "color" ? wePropColor : null
                                            Component { id: wePropBool
                                                ToggleRow { label: wePropRow.modelData.label
                                                            value: wePropRow.modelData.value === "1" || wePropRow.modelData.value === "true"
                                                            onChanged: function(v){ root.setWeProp(wePropRow.modelData.name, v ? "1" : "0") } } }
                                            Component { id: wePropSlider
                                                SliderRow { label: wePropRow.modelData.label
                                                            from: wePropRow.modelData.min; to: wePropRow.modelData.max
                                                            value: parseFloat(wePropRow.modelData.value) || 0
                                                            onMoved: function(v){
                                                                var st = wePropRow.modelData.step > 0 ? wePropRow.modelData.step : 0.1
                                                                root.setWeProp(wePropRow.modelData.name, "" + (Math.round(v/st)*st).toFixed(2)) } } }
                                            Component { id: wePropColor
                                                ColorPick { label: wePropRow.modelData.label
                                                            value: root.weColorToHex(wePropRow.modelData.value)
                                                            onPicked: function(c){ root.setWeProp(wePropRow.modelData.name, root.hexToWeColor(c)) } } }
                                        }
                                    }
                                    Rectangle {
                                        visible: !root.wePropsLoading && root.weProps.length > 0
                                        width: wePropsResetT.implicitWidth + 22; height: 26; radius: 8
                                        color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                        Text { id: wePropsResetT; anchors.centerIn: parent; text: Config.t("control.lwePropsReset"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.resetWeProps(root.weActiveId(root.wpScreen)) }
                                    }
                                }
                            }

                            // ── settings profiles ──────────────────────────────
                            Text { text: Config.t("control.profilesTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 12 }
                            Info { text: Config.t("control.profilesInfo") }
                            Row {
                                width: parent.width; spacing: 8
                                Rectangle {
                                    width: parent.width - 176; height: 30; radius: 8
                                    color: Theme.tint(Theme.indigo, 0.5); border.color: Theme.panelBorder; border.width: 1
                                    TextInput { id: profName; anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                                        color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                                        onAccepted: { if (text.trim()) { Config.saveProfile(text); text = "" } }
                                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !profName.text
                                               text: Config.t("control.profilesNamePlaceholder"); color: Theme.tint(Theme.moonstone, 0.4); font: profName.font } }
                                }
                                Rectangle {
                                    width: 78; height: 30; radius: 8
                                    color: Theme.tint(Theme.gold, 0.14); border.color: Theme.gold; border.width: 1
                                    Text { anchors.centerIn: parent; text: Config.t("control.profilesSave"); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (profName.text.trim()) { Config.saveProfile(profName.text); profName.text = "" } } }
                                }
                                Rectangle {
                                    width: 78; height: 30; radius: 8
                                    color: Theme.tint(Theme.crystal, 0.12); border.color: Theme.tint(Theme.crystal, 0.6); border.width: 1
                                    Text { anchors.centerIn: parent; text: Config.t("control.profilesImport"); color: Theme.tint(Theme.crystal, 0.9); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.importProfiles() }
                                }
                            }
                            Repeater { model: Config.profileList
                                delegate: Row {
                                    required property string modelData
                                    width: parent.width; spacing: 6; topPadding: 2
                                    Text { text: modelData; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                                           width: parent.width - 210; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
                                    Rectangle { width: 60; height: 26; radius: 7; color: Theme.tint(Theme.gold, 0.12); border.color: Theme.gold; border.width: 1
                                        Text { anchors.centerIn: parent; text: Config.t("control.profilesLoad"); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.loadProfile(modelData) } }
                                    Rectangle { width: 66; height: 26; radius: 7; color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.5); border.width: 1
                                        Text { anchors.centerIn: parent; text: Config.t("control.profilesExport"); color: Theme.tint(Theme.crystal, 0.9); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.exportProfile(modelData) } }
                                    Rectangle { width: 26; height: 26; radius: 7; color: "transparent"; border.color: Theme.tint(Theme.rose, 0.6); border.width: 1
                                        Text { anchors.centerIn: parent; text: "✕"; color: Theme.rose; font.pixelSize: Theme.cfs(11) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.deleteProfile(modelData) } }
                                }
                            }
                        }
                        // 1 Mouvement
                        Column { visible: root.cat===1; width: parent.width; spacing: 4
                            ToggleRow { label: Config.t("control.motionAnimationsLabel"); hint: Config.t("control.motionAnimationsHint"); value: Config.animations; onChanged: function(v){ Config.animations=v; Config.save() } }
                            // ── window open/close shader effects (hyprimate compositor plugin) ──
                            // Dimmed + hint when the plugin isn't loaded — the pushes are
                            // silent no-ops without it (probe re-runs on every settings open)
                            Text { text: Config.t("control.hyprfxTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Column { width: parent.width; spacing: 6; opacity: Effects.windowFxActive ? 1 : 0.4
                                Text { text: Config.t("control.hyprfxOpen"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
                                SegmentedWrap { value: Config.fxOpenEffect
                                            options: [{key:"stardust",label:Config.t("control.hyprfxStardust")},{key:"comet",label:Config.t("control.hyprfxComet")},{key:"aurora",label:Config.t("control.hyprfxAurora")},{key:"moonrise",label:Config.t("control.hyprfxMoonrise")},{key:"dawn",label:Config.t("control.hyprfxDawn")},{key:"constellation",label:Config.t("control.hyprfxConstellation")},{key:"void",label:Config.t("control.hyprfxVoid")},{key:"liquid",label:Config.t("control.fxStyleLiquid")},{key:"paper",label:Config.t("control.fxStylePaper")},{key:"cloth",label:Config.t("control.fxStyleCloth")},{key:"swarm",label:Config.t("control.fxStyleSwarm")},{key:"bubble",label:Config.t("control.fxStyleBubble")},{key:"smoke",label:Config.t("control.fxStyleSmoke")},{key:"burn",label:Config.t("control.fxStyleBurn")},{key:"construction",label:Config.t("control.fxStyleConstruction")},{key:"none",label:Config.t("control.hyprfxNone")}]
                                            onPicked: function(k){ Config.fxOpenEffect=k; Config.save() } }
                                Text { text: Config.t("control.hyprfxClose"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); topPadding: 4 }
                                SegmentedWrap { value: Config.fxCloseEffect
                                            options: [{key:"stardust",label:Config.t("control.hyprfxStardust")},{key:"comet",label:Config.t("control.hyprfxComet")},{key:"aurora",label:Config.t("control.hyprfxAurora")},{key:"moonrise",label:Config.t("control.hyprfxMoonrise")},{key:"dawn",label:Config.t("control.hyprfxDawn")},{key:"constellation",label:Config.t("control.hyprfxConstellation")},{key:"void",label:Config.t("control.hyprfxVoid")},{key:"liquid",label:Config.t("control.fxStyleLiquid")},{key:"paper",label:Config.t("control.fxStylePaper")},{key:"cloth",label:Config.t("control.fxStyleCloth")},{key:"swarm",label:Config.t("control.fxStyleSwarm")},{key:"bubble",label:Config.t("control.fxStyleBubble")},{key:"smoke",label:Config.t("control.fxStyleSmoke")},{key:"burn",label:Config.t("control.fxStyleBurn")},{key:"construction",label:Config.t("control.fxStyleConstruction")},{key:"none",label:Config.t("control.hyprfxNone")}]
                                            onPicked: function(k){ Config.fxCloseEffect=k; Config.save() } }
                            }
                            Info { visible: !Effects.windowFxActive; text: Config.t("control.hyprfxMissing") }
                            SliderRow { visible: Config.fxOpenEffect!=="none"; opacity: Effects.windowFxActive ? 1 : 0.4; label: Config.t("control.hyprfxOpenDur"); from: 300; to: 2000; suffix: " ms"; value: Config.fxOpenMs; onMoved: function(v){ Config.fxOpenMs=Math.round(v/50)*50; Config.save() } }
                            SliderRow { visible: Config.fxCloseEffect!=="none"; opacity: Effects.windowFxActive ? 1 : 0.4; label: Config.t("control.hyprfxCloseDur"); from: 300; to: 2000; suffix: " ms"; value: Config.fxCloseMs; onMoved: function(v){ Config.fxCloseMs=Math.round(v/50)*50; Config.save() } }
                            ToggleRow { opacity: Effects.windowFxActive ? 1 : 0.4; label: Config.t("control.hyprfxThemeLabel"); hint: Config.t("control.hyprfxThemeHint"); value: Config.fxThemeColors; onChanged: function(v){ Config.fxThemeColors=v; Config.save() } }
                            // ── Hyprland 0.57 window looks (applied by re-parsing hyprland.lua) ──
                            Text { text: Config.t("control.windowLookTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Text { text: Config.t("control.blurStyleLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
                            SegmentedWrap { value: Config.blurStyle
                                            options: [{key:"kawase",label:Config.t("control.blurStyle_kawase")},{key:"frost",label:Config.t("control.blurStyle_frost")},{key:"acrylic",label:Config.t("control.blurStyle_acrylic")},{key:"prism",label:Config.t("control.blurStyle_prism")},{key:"water",label:Config.t("control.blurStyle_water")},{key:"aurora",label:Config.t("control.blurStyle_aurora")},{key:"haze",label:Config.t("control.blurStyle_haze")},{key:"drops",label:Config.t("control.blurStyle_drops")},{key:"ripple",label:Config.t("control.blurStyle_ripple")},{key:"heat_shimmer",label:Config.t("control.blurStyle_heat_shimmer")},{key:"fluid_jar",label:Config.t("control.blurStyle_fluid_jar")}]
                                            onPicked: function(k){ Config.blurStyle=k; Config.save() } }
                            ToggleRow { label: Config.t("control.windowGlowLabel"); hint: Config.t("control.windowGlowHint"); value: Config.windowGlow; onChanged: function(v){ Config.windowGlow=v; Config.save() } }
                            ToggleRow { label: Config.t("control.windowWobbleLabel"); hint: Config.t("control.windowWobbleHint"); value: Config.windowWobble; onChanged: function(v){ Config.windowWobble=v; Config.save() } }
                            SliderRow { label: Config.t("control.motionFeel"); from: 0; to: 1; suffix: ""; value: Config.motionFeel; onMoved: function(v){ Config.motionFeel=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.motionAnimSpeed"); from: 0.5; to: 2.0; suffix: "×"; value: Config.animSpeed; onMoved: function(v){ Config.animSpeed=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.motionAnimFps"); from: 24; to: 144; suffix: " fps"; value: Config.animFps; onMoved: function(v){ Config.animFps=Math.round(v/12)*12; Config.save() } }
                            SliderRow { label: Config.t("control.carouselDuration"); from: 250; to: 1200; suffix: " ms"; value: Config.carouselDuration; onMoved: function(v){ Config.carouselDuration=Math.round(v/50)*50; Config.save() } }
                            ToggleRow { label: Config.t("control.uiSoundsLabel"); hint: Config.t("control.uiSoundsHint"); value: Config.uiSounds
                                        onChanged: function(v){ Config.uiSounds=v; Config.save(); if (v) Sounds.play("summon") } }
                            SliderRow { label: Config.t("control.uiSoundVolume"); from: 0.05; to: 1.0; suffix: ""; value: Config.uiSoundVolume
                                        onMoved: function(v){ Config.uiSoundVolume=Math.round(v*20)/20; Config.save(); Sounds.play("toast") } }

                            // ── fullscreen-effects exclusions ──
                            // effects pause behind fullscreen windows (games); apps here are
                            // NOT games and keep the trail/halos/live wallpaper alive
                            Text { text: Config.t("control.fxExclTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Info { text: Config.t("control.fxExclHint") }
                            Flow {
                                width: parent.width; spacing: 8
                                visible: (Config.effectsExclusions || []).length > 0
                                Repeater {
                                    model: Config.effectsExclusions || []
                                    delegate: Rectangle {
                                        required property var modelData
                                        radius: 8; height: 28; width: exclT.implicitWidth + 40
                                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                        border.color: Theme.accent; border.width: 1
                                        Text { id: exclT; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                               text: parent.modelData; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11) }
                                        Text { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                               text: "✕"; color: Theme.tint(Theme.rose, 0.8); font.pixelSize: 11 }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.removeExclusion(parent.modelData) }
                                    }
                                }
                            }
                            Info { visible: root.runningApps.length > 0; text: Config.t("control.fxExclRunning") }
                            Flow {
                                width: parent.width; spacing: 8
                                Repeater {
                                    model: root.runningApps
                                    delegate: Rectangle {
                                        required property var modelData
                                        visible: (Config.effectsExclusions || []).indexOf(modelData) < 0
                                        radius: 8; height: 28; width: runT.implicitWidth + 40
                                        color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                        Text { id: runT; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                               text: parent.modelData; color: Theme.tint(Theme.moonstone, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11) }
                                        Text { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                               text: "+"; color: Theme.tint(Theme.aurora, 0.9); font.pixelSize: 13 }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.addExclusion(parent.modelData) }
                                    }
                                }
                            }
                            Rectangle {
                                width: 300; height: 30; radius: 8
                                color: Theme.tint(Theme.indigo, 0.5); border.color: exclInput.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                                TextInput { id: exclInput; anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                                    color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11)
                                    onAccepted: { if (text.trim()) { root.addExclusion(text.trim()); text = "" } }
                                    Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !exclInput.text
                                           text: Config.t("control.fxExclAdd"); color: Theme.tint(Theme.moonstone, 0.4); font: exclInput.font }
                                }
                            }
                        }
                        // 11 Curseur — trail braid, pose plugin, shake
                        Column { visible: root.cat===11; width: parent.width; spacing: 4
                            // ── pointer sprite colour ──
                            // overrides land in selene.json and the theme rebuild reads them,
                            // so they persist across palette changes ("" = follow the palette)
                            Text { text: Config.t("control.cursorColorTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8 }
                            ColorPick { label: Config.t("control.cursorBodyColor")
                                        value: Config.cursorBodyColor !== "" ? Config.cursorBodyColor
                                             : ((Config.paletteTokens && Config.paletteTokens.gold) ? Config.paletteTokens.gold : "#e2b96a")
                                        onPicked: function(c){ Config.cursorBodyColor = c; Config.save(); cursorThemeTimer.restart() } }
                            ColorPick { label: Config.t("control.cursorOutlineColor")
                                        value: Config.cursorOutlineColor !== "" ? Config.cursorOutlineColor
                                             : ((Config.paletteTokens && Config.paletteTokens.midnight) ? Config.paletteTokens.midnight : "#0c1230")
                                        onPicked: function(c){ Config.cursorOutlineColor = c; Config.save(); cursorThemeTimer.restart() } }
                            Rectangle {
                                visible: Config.cursorBodyColor !== "" || Config.cursorOutlineColor !== ""
                                width: cursorResetT.implicitWidth + 22; height: 26; radius: 8
                                color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                Text { id: cursorResetT; anchors.centerIn: parent; text: Config.t("control.cursorColorReset"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: { Config.cursorBodyColor = ""; Config.cursorOutlineColor = ""; Config.save(); cursorThemeTimer.restart() } }
                            }
                            Info { text: Config.t("control.cursorColorHint") }
                            SliderRow { label: Config.t("control.cursorSize"); from: 16; to: 48; suffix: " px"; value: Config.cursorSize
                                        onMoved: function(v){ Config.cursorSize = Math.round(v/2)*2; Config.save(); cursorSizeTimer.restart() } }
                            Info { text: Config.t("control.cursorSizeHint") }

                            // ── trail ──
                            Text { text: Config.t("control.cursorTrailTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            ToggleRow { label: Config.t("control.motionCursorTrailLabel"); hint: Config.t("control.motionCursorTrailHint"); value: Config.cursorTrail; onChanged: function(v){ Config.cursorTrail=v; Config.save() } }
                            // trail style: braid (weave, retracts) · comet (ribbons + dust) ·
                            // stars (constellation chart) · ink (calligraphy stroke) ·
                            // petals (sakura fall) · bolt (electric arc).
                            // Label above + a WRAPPING pill flow — six options overflow the
                            // column in a fixed Row (the crop the user hit)
                            Text { visible: Config.cursorTrail; text: Config.t("control.motionCursorStyleLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); topPadding: 4 }
                            SegmentedWrap {
                                visible: Config.cursorTrail
                                options: [ {key:"braid",  label: Config.t("control.motionCursorStyleBraid")},
                                           {key:"comet",  label: Config.t("control.motionCursorStyleComet")},
                                           {key:"stars",  label: Config.t("control.motionCursorStyleStars")},
                                           {key:"ink",    label: Config.t("control.motionCursorStyleInk")},
                                           {key:"petals", label: Config.t("control.motionCursorStylePetals")},
                                           {key:"bolt",   label: Config.t("control.motionCursorStyleBolt")} ]
                                value: Config.cursorTrailStyle
                                onPicked: function(k){ Config.cursorTrailStyle = k; Config.save() }
                            }
                            // braid tint: preset wells (theme tokens) + free hex field
                            ColorPick { label: Config.t("control.motionCursorColor"); value: Config.cursorTrailColor
                                        onPicked: function(c){ Config.cursorTrailColor = c; Config.save() } }
                            // optional gradient: trail slides head→tail into a second colour
                            ToggleRow { label: Config.t("control.motionCursorGradLabel"); hint: Config.t("control.motionCursorGradHint"); value: Config.cursorTrailColor2 !== ""
                                        onChanged: function(v){ Config.cursorTrailColor2 = v ? Theme.cyan.toString() : ""; Config.save() } }
                            ColorPick { visible: Config.cursorTrailColor2 !== ""; label: Config.t("control.motionCursorColor2"); value: Config.cursorTrailColor2
                                        onPicked: function(c){ Config.cursorTrailColor2 = c; Config.save() } }
                            SliderRow { label: Config.t("control.motionCursorSmoke"); from: 0; to: 1; suffix: ""; value: Config.cursorSmoke; onMoved: function(v){ Config.cursorSmoke=Math.round(v*20)/20; Config.save() } }
                            Row { spacing: 8
                                Text { text: Config.t("control.motionCursorStrands"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); anchors.verticalCenter: parent.verticalCenter }
                                Segmented { options: [{key:"3",label:"3"},{key:"4",label:"4"}]; value: "" + Config.cursorStrands
                                            onPicked: function(k){ Config.cursorStrands = parseInt(k); Config.save() } }
                            }
                            // ── pose & shake (dynamic-cursors compositor plugin) ──
                            // Dimmed + hint when the plugin isn't loaded — the pushes are
                            // silent no-ops without it (probe re-runs on every settings open)
                            Text { text: Config.t("control.cursorPoseTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Column { spacing: 6; opacity: Effects.dynCursorsActive ? 1 : 0.4
                                Text { text: Config.t("control.motionCursorDynMode"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
                                SegmentedWrap { value: Config.cursorDynMode
                                            options: [{key:"rotate",label:Config.t("control.motionCursorDynRotate")},{key:"tilt",label:Config.t("control.motionCursorDynTilt")},{key:"stretch",label:Config.t("control.motionCursorDynStretch")},{key:"none",label:Config.t("control.motionCursorDynNone")}]
                                            onPicked: function(k){ Config.cursorDynMode=k; Config.save() } }
                            }
                            Info { visible: !Effects.dynCursorsActive; text: Config.t("control.dynCursorsMissing") }
                            SliderRow { visible: Config.cursorDynMode==="rotate"; opacity: Effects.dynCursorsActive ? 1 : 0.4; label: Config.t("control.motionCursorDynRotateLen"); from: 10; to: 40; suffix: " px"; value: Config.cursorRotateLength; onMoved: function(v){ Config.cursorRotateLength=Math.round(v); Config.save() } }
                            SliderRow { visible: Config.cursorDynMode==="tilt"; opacity: Effects.dynCursorsActive ? 1 : 0.4; label: Config.t("control.motionCursorDynTiltFull"); from: 15; to: 85; suffix: "°"; value: Config.cursorTiltFull; onMoved: function(v){ Config.cursorTiltFull=Math.round(v); Config.save() } }
                            SliderRow { visible: Config.cursorDynMode==="tilt"; opacity: Effects.dynCursorsActive ? 1 : 0.4; label: Config.t("control.motionCursorDynTiltLimit"); from: 1000; to: 9000; suffix: " px/s"; value: Config.cursorTiltLimit; onMoved: function(v){ Config.cursorTiltLimit=Math.round(v/100)*100; Config.save() } }
                            SliderRow { visible: Config.cursorDynMode==="stretch"; opacity: Effects.dynCursorsActive ? 1 : 0.4; label: Config.t("control.motionCursorDynStretchLimit"); from: 1000; to: 9000; suffix: " px/s"; value: Config.cursorStretchLimit; onMoved: function(v){ Config.cursorStretchLimit=Math.round(v/100)*100; Config.save() } }
                            ToggleRow { opacity: Effects.dynCursorsActive ? 1 : 0.4; label: Config.t("control.motionCursorShakeLabel"); hint: Config.t("control.motionCursorShakeHint"); value: Config.cursorShake; onChanged: function(v){ Config.cursorShake=v; Config.save() } }
                        }
                        // 2 Surfaces
                        Column { visible: root.cat===2; width: parent.width; spacing: 4
                            Text { text: Config.t("control.cosmicTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8 }
                            ToggleRow { label: Config.t("control.cosmicNebulaLabel"); hint: Config.t("control.cosmicNebulaHint"); value: Config.cosmicBackdrop; onChanged: function(v){ Config.cosmicBackdrop=v; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicIntensity"); from: 0; to: 1; suffix: "×"; value: Config.cosmicIntensity; onMoved: function(v){ Config.cosmicIntensity=Math.round(v*100)/100; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicDrift"); from: 0; to: 2; suffix: "×"; value: Config.cosmicDrift; onMoved: function(v){ Config.cosmicDrift=Math.round(v*20)/20; Config.save() } }
                            ToggleRow { label: Config.t("control.cosmicStars"); value: Config.cosmicStars; onChanged: function(v){ Config.cosmicStars=v; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicStarDensity"); from: 0; to: 2; suffix: "×"; value: Config.cosmicStarDensity; onMoved: function(v){ Config.cosmicStarDensity=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicMeteors"); from: 0; to: 2; suffix: "×"; value: Config.cosmicMeteors; onMoved: function(v){ Config.cosmicMeteors=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicDetail"); from: 0.5; to: 2; suffix: "×"; value: Config.cosmicDetail; onMoved: function(v){ Config.cosmicDetail=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicHeart"); from: 0; to: 1; suffix: ""; value: Config.cosmicHeart; onMoved: function(v){ Config.cosmicHeart=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicAurora"); from: 0; to: 2; suffix: "×"; value: Config.cosmicAurora; onMoved: function(v){ Config.cosmicAurora=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicAuroraSpeed"); from: 0; to: 2; suffix: "×"; value: Config.cosmicAuroraSpeed; onMoved: function(v){ Config.cosmicAuroraSpeed=Math.round(v*20)/20; Config.save() } }
                            Text { text: Config.t("control.cosmicAuroraColor"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            SegmentedWrap { options: [ {key:"#7fdcb0", label:Config.t("control.hueAurora")}, {key:"#8fd0ff", label:Config.t("control.hueCyan")}, {key:"#9d5bd2", label:Config.t("control.hueMagenta")}, {key:"#d4899a", label:Config.t("control.hueRose")}, {key:"#e2b96a", label:Config.t("control.hueGold")} ]
                                        value: Config.cosmicAuroraColor; onPicked: function(k){ Config.cosmicAuroraColor=k; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicVibrance"); from: 0; to: 2; suffix: "×"; value: Config.cosmicVibrance; onMoved: function(v){ Config.cosmicVibrance=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicVignette"); from: 0; to: 1; suffix: ""; value: Config.cosmicVignette; onMoved: function(v){ Config.cosmicVignette=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicOverlayStrength"); from: 0; to: 2; suffix: "×"; value: Config.cosmicOverlayStrength; onMoved: function(v){ Config.cosmicOverlayStrength=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicMeteorBright"); from: 0; to: 2; suffix: "×"; value: Config.cosmicMeteorBright; onMoved: function(v){ Config.cosmicMeteorBright=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.cosmicMeteorTrail"); from: 0; to: 2; suffix: "×"; value: Config.cosmicMeteorTrail; onMoved: function(v){ Config.cosmicMeteorTrail=Math.round(v*20)/20; Config.save() } }

                            // ── sky backgrounds (user image overrides the generated sky) ──
                            Text { text: Config.t("control.skyTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            ToggleRow { label: Config.t("control.skyDrift"); hint: Config.t("control.skyDriftHint"); value: Config.skyDrift; onChanged: function(v){ Config.skyDrift=v; Config.save() } }
                            Repeater {
                                model: [ { kind: "disc",     label: Config.t("control.discSky"),     hint: Config.t("control.discSkyHint"),     tintKey: "discSkyTint",     amountKey: "discSkyTintAmount",     blurKey: "discSkyBlur" },
                                         { kind: "switcher", label: Config.t("control.switcherSky"), hint: Config.t("control.switcherSkyHint"), tintKey: "switcherSkyTint", amountKey: "switcherSkyTintAmount", blurKey: "switcherSkyBlur" },
                                         { kind: "lock",     label: Config.t("control.lockSky"),     hint: Config.t("control.lockSkyHint"),     tintKey: "lockSkyTint",     amountKey: "lockSkyTintAmount",     blurKey: "lockSkyBlur" } ]
                                delegate: Column {
                                    id: skyRow
                                    required property var modelData
                                    width: parent.width; spacing: 3; topPadding: 4
                                    readonly property string curPath: modelData.kind === "lock" ? Config.lockSky
                                                                    : modelData.kind === "switcher" ? Config.switcherSky : Config.discSky
                                    Text { text: modelData.label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                                    Text { text: modelData.hint; color: Theme.tint(Theme.moonstone, 0.45); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); wrapMode: Text.WordWrap; width: parent.width }
                                    Row {
                                        width: parent.width; spacing: 8; topPadding: 2
                                        // preview of the sky actually in effect (override or generated default)
                                        Image { width: 96; height: 34; fillMode: Image.PreserveAspectCrop; clip: true
                                                asynchronous: true; smooth: true; anchors.verticalCenter: parent.verticalCenter
                                                source: Config.skyImage(modelData.kind) }
                                        Rectangle {
                                            width: browseT.implicitWidth + 22; height: 30; radius: 8; anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                            Text { id: browseT; anchors.centerIn: parent; text: Config.t("control.skyBrowse"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pickSky(modelData.kind) }
                                        }
                                        Rectangle {
                                            width: parent.width - 96 - browseT.implicitWidth - 22 - 30 - 24; height: 30; radius: 8; anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.indigo; border.color: skyIn.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                                            TextInput { id: skyIn; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter
                                                clip: true; selectByMouse: true; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11)
                                                text: curPath
                                                onAccepted: Config.setSky(modelData.kind, text.trim())
                                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !skyIn.text
                                                       text: Config.t("control.skyDefault"); color: Theme.tint(Theme.moonstone, 0.4); font: skyIn.font } }
                                        }
                                        Rectangle { width: 30; height: 30; radius: 8; anchors.verticalCenter: parent.verticalCenter
                                            color: "transparent"; border.color: Theme.tint(Theme.rose, 0.6); border.width: 1; visible: curPath !== ""
                                            Text { anchors.centerIn: parent; text: "✕"; color: Theme.rose; font.pixelSize: Theme.cfs(12) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Config.setSky(modelData.kind, ""); skyIn.text = "" } }
                                        }
                                    }
                                    // tint layer — darken/recolour a bright background (0 = off)
                                    SliderRow { label: Config.t("control.skyTintAmount"); from: 0; to: 1; suffix: ""
                                                value: Config[modelData.amountKey]
                                                onMoved: function(v){ Config[modelData.amountKey] = Math.round(v*20)/20; Config.save() } }
                                    ColorPick { label: Config.t("control.skyTintColor")
                                                visible: Config[modelData.amountKey] > 0.005
                                                value: Config[modelData.tintKey]
                                                onPicked: function(c){ Config[modelData.tintKey] = c; Config.save() } }
                                    SliderRow { label: Config.t("control.skyBlur"); from: 0; to: 1; suffix: ""
                                                value: Config[modelData.blurKey]
                                                onMoved: function(v){ Config[modelData.blurKey] = Math.round(v*20)/20; Config.save() } }
                                    // quick sources: current wallpaper + the wallpaper gallery as thumbs
                                    Flow {
                                        width: parent.width; spacing: 6; topPadding: 2
                                        Rectangle {
                                            width: wpChipT.implicitWidth + 18; height: 42; radius: 8
                                            color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                            visible: root.currentWallpaperPath() !== ""
                                            Text { id: wpChipT; anchors.centerIn: parent; text: Config.t("control.skyUseWallpaper")
                                                   color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.applySkyPick(modelData.kind, root.currentWallpaperPath()) }
                                        }
                                        Repeater { model: root.wallpapers
                                            delegate: Rectangle { required property var modelData
                                                readonly property string full: root.wpDir + modelData
                                                width: 74; height: 42; radius: 6; clip: true
                                                color: Theme.indigo
                                                border.width: full === skyRow.curPath ? 2 : 1
                                                border.color: full === skyRow.curPath ? Theme.accent : Theme.panelBorder
                                                Image { anchors.fill: parent; anchors.margins: 1; source: "file://" + full
                                                        fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true
                                                        sourceSize.width: 148 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.applySkyPick(skyRow.modelData.kind, full) }
                                            } }
                                    }
                                }
                            }

                            // ── moon pendant ──────────────────────────────────
                            Text { text: Config.t("control.moonTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            SliderRow { label: Config.t("control.moonGlow"); from: 0; to: 1; suffix: ""; value: Config.moonGlow; onMoved: function(v){ Config.moonGlow=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.moonHaloSpeed"); from: 0.5; to: 2; suffix: "×"; value: Config.moonHaloSpeed; onMoved: function(v){ Config.moonHaloSpeed=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.moonPulse"); from: 0; to: 2; suffix: "×"; value: Config.moonPulse; onMoved: function(v){ Config.moonPulse=Math.round(v*20)/20; Config.save() } }
                            Repeater {
                                model: [ {k:"moonMaria", l:Config.t("control.moonMaria")}, {k:"moonEarthshine", l:Config.t("control.moonEarthshine")}, {k:"moonGlowColor", l:Config.t("control.moonGlowColor")} ]
                                delegate: Row {
                                    required property var modelData
                                    width: parent.width; spacing: 8; topPadding: 2
                                    Text { text: modelData.l; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); width: 150; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
                                    Rectangle { width: 22; height: 22; radius: 5; anchors.verticalCenter: parent.verticalCenter; color: Config[modelData.k]; border.color: Theme.panelBorder; border.width: 1 }
                                    Rectangle { width: 110; height: 28; radius: 8; anchors.verticalCenter: parent.verticalCenter
                                        color: Theme.indigo; border.color: mhx.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                                        TextInput { id: mhx; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter
                                            text: Config[modelData.k]; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(12); maximumLength: 7; selectByMouse: true
                                            onAccepted: { if (root.hexValid(text)) { Config[modelData.k] = text; Config.save() } } } }
                                }
                            }

                            Text { text: Config.t("control.barTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            ToggleRow { label: Config.t("control.barTray"); value: Config.barTray; onChanged: function(v){ Config.barTray=v; Config.save() } }
                            ToggleRow { label: Config.t("control.barEthernet"); value: Config.barEthernet; onChanged: function(v){ Config.barEthernet=v; Config.save() } }
                            ToggleRow { label: Config.t("control.barWeather"); value: Config.barWeather; onChanged: function(v){ Config.barWeather=v; Config.save() } }
                            ToggleRow { label: Config.t("control.barClockSeconds"); value: Config.barClockSeconds; onChanged: function(v){ Config.barClockSeconds=v; Config.save() } }
                            ToggleRow { label: Config.t("control.barNet"); hint: Config.t("control.barNetHint"); value: Config.barNet; onChanged: function(v){ Config.barNet=v; Config.save() } }
                            ToggleRow { label: Config.t("control.barSync"); hint: Config.t("control.barSyncHint"); value: Config.barSync; onChanged: function(v){ Config.barSync=v; Config.save() } }
                            ToggleRow { label: Config.t("control.barPulse"); hint: Config.t("control.barPulseHint"); value: Config.barPulse; onChanged: function(v){ Config.barPulse=v; Config.save() } }
                            SliderRow { label: Config.t("control.barSheen"); from: 0; to: 1; suffix: "×"; value: Config.barSheen; onMoved: function(v){ Config.barSheen=Math.round(v*20)/20; Config.save() } }
                            SliderRow { label: Config.t("control.barSheenSpeed"); from: 0; to: 2; suffix: "×"; value: Config.barSheenSpeed; onMoved: function(v){ Config.barSheenSpeed=Math.round(v*20)/20; Config.save() } }
                            ToggleRow { label: Config.t("control.barClock24Label"); hint: Config.t("control.barClock24Hint"); value: Config.barClock24; onChanged: function(v){ Config.barClock24=v; Config.save() } }
                            Text { text: Config.t("control.consoleNotifTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            ToggleRow { label: Config.t("control.consoleCavaLabel"); hint: Config.t("control.consoleCavaHint"); value: Config.consoleCava; onChanged: function(v){ Config.consoleCava=v; Config.save() } }
                            ToggleRow { label: Config.t("control.consoleAlbumArt"); value: Config.consoleAlbumArt; onChanged: function(v){ Config.consoleAlbumArt=v; Config.save() } }
                            ToggleRow { label: Config.t("control.consoleParticles"); value: Config.consoleParticles; onChanged: function(v){ Config.consoleParticles=v; Config.save() } }
                            ToggleRow { label: Config.t("control.weatherReactive"); hint: Config.t("control.weatherReactiveHint"); value: Config.weatherReactive; onChanged: function(v){ Config.weatherReactive=v; Config.save() } }
                        }
                        // 3 Raccourcis
                        Column { visible: root.cat===3; width: parent.width; spacing: 3
                            // search bar
                            Rectangle {
                                width: parent.width; height: 30; radius: 8
                                color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                       text: "⌕"; color: Theme.accent; font.pixelSize: 15 }
                                TextInput { id: scSearch
                                    anchors { left: parent.left; leftMargin: 32; right: scCount.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                                    clip: true; selectByMouse: true
                                    onTextChanged: root.scQuery = text
                                    Text { visible: scSearch.text===""; anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                           text: Config.t("control.shortcutSearchPlaceholder"); color: Qt.rgba(0.7,0.75,0.9,0.4)
                                           font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                                }
                                Text { id: scCount; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                       text: { BindingModel.bindings; root.scQuery; return root.scVisibleCount() + Config.t("control.bindingsCountSuffix") }
                                       color: Theme.cyan; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
                            }
                            Item { width: 1; height: 2 }
                            // action row: add / reset
                            Row { spacing: 8
                                Rectangle {
                                    width: addBtnT.implicitWidth + 22; height: 26; radius: 8
                                    color: root.adding ? Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.2) : Theme.indigo
                                    border.color: root.adding ? Theme.accent : Theme.panelBorder; border.width: 1
                                    Text { id: addBtnT; anchors.centerIn: parent; text: Config.t("control.shortcutAddNew"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.adding ? root.cancelAdd() : root.startAdd() }
                                }
                                Rectangle {
                                    width: resBtnT.implicitWidth + 22; height: 26; radius: 8
                                    color: Theme.indigo; border.color: root.confirmingReset ? Theme.rose : Theme.panelBorder; border.width: 1
                                    Text { id: resBtnT; anchors.centerIn: parent; text: Config.t("control.shortcutReset"); color: Qt.rgba(0.95,0.6,0.65,0.9); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.confirmingReset = !root.confirmingReset; if (root.adding) root.cancelAdd() } }
                                }
                            }
                            // reset confirmation
                            Rectangle {
                                visible: root.confirmingReset; width: parent.width; height: 34; radius: 8
                                color: Qt.rgba(0.95,0.4,0.45,0.12); border.color: Theme.rose; border.width: 1
                                Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                       text: Config.t("control.shortcutResetConfirm"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                Row { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } spacing: 6
                                    Rectangle { width: 64; height: 22; radius: 6; color: Qt.rgba(0.95,0.4,0.45,0.25); border.color: Theme.rose; border.width: 1
                                        Text { anchors.centerIn: parent; text: Config.t("control.confirm"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.doReset() } }
                                    Rectangle { width: 56; height: 22; radius: 6; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                        Text { anchors.centerIn: parent; text: Config.t("control.cancel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.confirmingReset = false } }
                                }
                            }
                            // add form
                            Rectangle {
                                visible: root.adding; width: parent.width; radius: 8
                                color: Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.08); border.color: Theme.accent; border.width: 1
                                implicitHeight: addCol.implicitHeight + 16
                                Column { id: addCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 } spacing: 6
                                    Text { text: Config.t("control.shortcutNewTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8 }
                                    Row { spacing: 8
                                        Rectangle { width: 140; height: 24; radius: 6; color: Theme.void_
                                            border.color: root.addCapturing ? Theme.accent : Theme.panelBorder; border.width: 1
                                            Text { visible: root.capKey===""; anchors.centerIn: parent; text: root.addCapturing ? Config.t("control.shortcutPressKey") : Config.t("control.shortcutCaptureKey"); color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                            Combo { visible: root.capKey!==""; anchors.centerIn: parent; mods: root.capMods; mainKey: root.capKey }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.startAddCapture() } }
                                        Rectangle { width: addCol.width - 148; height: 24; radius: 6; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                            TextInput { id: addCmd; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                                                color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10)
                                                Text { visible: addCmd.text===""; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: Config.t("control.shortcutCmdPlaceholder"); color: Qt.rgba(0.7,0.75,0.9,0.4); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) } } }
                                    }
                                    Row { spacing: 8
                                        Rectangle { width: addCol.width - 86; height: 24; radius: 6; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                            TextInput { id: addLbl; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                                                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10)
                                                Text { visible: addLbl.text===""; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: Config.t("control.shortcutDescPlaceholder"); color: Qt.rgba(0.7,0.75,0.9,0.4); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) } } }
                                        Rectangle { width: 70; height: 24; radius: 6
                                            readonly property bool ready: root.capKey!=="" && addCmd.text.trim()!==""
                                            color: ready ? Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.25) : Theme.indigo
                                            border.color: ready ? Theme.accent : Theme.panelBorder; border.width: 1
                                            Text { anchors.centerIn: parent; text: Config.t("control.shortcutAdd"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.confirmAdd() } }
                                    }
                                    Text { visible: root.capConflict!==""; text: Config.t("control.shortcutConflictPrefix") + root.capConflict; color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                }
                            }
                            Repeater {
                                model: BindingModel.categoryOrder
                                delegate: Column {
                                    required property var modelData
                                    readonly property var rows: { BindingModel.bindings; root.scQuery; return root.rowsFor(modelData) }
                                    visible: rows.length > 0
                                    width: parent ? parent.width : 300; spacing: 2
                                    Item { width: 1; height: 4 }
                                    Text { text: Config.t("shortcuts.cat-" + modelData); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8 }
                                    Rectangle { width: parent.width; height: 1; color: Theme.tint(Theme.gold, 0.3) }
                                    Repeater { model: parent.rows
                                        delegate: Item {
                                            id: brow
                                            required property var modelData
                                            width: parent ? parent.width : 300
                                            readonly property bool editingThis: root.editingLine === brow.modelData.line && brow.modelData.line >= 0
                                            readonly property bool deletingThis: root.deletingLine === brow.modelData.line && brow.modelData.line >= 0
                                            readonly property bool idle: !brow.editingThis && !brow.deletingThis
                                            height: editingThis ? 46 : deletingThis ? 28 : 24
                                            Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                            // edit-mode highlight
                                            Rectangle { visible: brow.editingThis; anchors.fill: parent; anchors.margins: -2; radius: 6
                                                color: Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.10); border.color: Theme.accent; border.width: 1 }
                                            // ── normal display ──
                                            Row { visible: brow.idle; spacing: 10
                                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                                Combo { mods: brow.modelData.mods; mainKey: brow.modelData.key; anchors.verticalCenter: parent.verticalCenter }
                                                Text { text: BindingModel.label(brow.modelData); color: Theme.tint(Theme.cyan, 0.86); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter }
                                            }
                                            Text { visible: brow.idle && brow.modelData.editable !== false
                                                   anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter }
                                                   text: "✎"; font.pixelSize: Theme.textMD
                                                   color: editArea.containsMouse ? Theme.accent : Theme.tint(Theme.gold, 0.45)
                                                   MouseArea { id: editArea; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                                       cursorShape: Qt.PointingHandCursor; onClicked: root.startEdit(brow.modelData.line) } }
                                            Text { visible: brow.idle && brow.modelData.editable !== false
                                                   anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                                                   text: "✕"; font.pixelSize: 12
                                                   color: delArea.containsMouse ? Theme.rose : Theme.tint(Theme.gold, 0.4)
                                                   MouseArea { id: delArea; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                                       cursorShape: Qt.PointingHandCursor; onClicked: root.startDelete(brow.modelData.line) } }
                                            // ── delete confirm ──
                                            Row { visible: brow.deletingThis; spacing: 8
                                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                                Text { text: Config.t("control.shortcutDeletePrefix") + BindingModel.label(brow.modelData) + Config.t("control.shortcutDeleteSuffix"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; width: Math.max(60, parent.width - 130) }
                                                Rectangle { width: 50; height: 20; radius: 5; color: Qt.rgba(0.95,0.4,0.45,0.25); border.color: Theme.rose; border.width: 1; anchors.verticalCenter: parent.verticalCenter
                                                    Text { anchors.centerIn: parent; text: Config.t("control.yes"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.confirmDelete() } }
                                                Rectangle { width: 50; height: 20; radius: 5; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1; anchors.verticalCenter: parent.verticalCenter
                                                    Text { anchors.centerIn: parent; text: Config.t("control.no"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cancelDelete() } }
                                            }
                                            // ── capture mode ──
                                            Column { visible: brow.editingThis; spacing: 3
                                                anchors { left: parent.left; leftMargin: 4; right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                                Row { spacing: 8
                                                    Text { text: BindingModel.label(brow.modelData); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter }
                                                    Text { text: "→"; color: Theme.panelBorder; font.pixelSize: Theme.textSM; anchors.verticalCenter: parent.verticalCenter }
                                                    Text { visible: root.capKey===""; text: Config.t("control.shortcutTypeCombo"); color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.italic: true; anchors.verticalCenter: parent.verticalCenter }
                                                    Combo { visible: root.capKey!==""; mods: root.capMods; mainKey: root.capKey; anchors.verticalCenter: parent.verticalCenter }
                                                }
                                                Text { visible: root.capConflict!==""; text: Config.t("control.shortcutConflictPrefix") + root.capConflict + Config.t("control.shortcutConflictReplace"); color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                                Text { visible: root.capConflict==="" && root.capKey!==""; text: Config.t("control.shortcutConfirmHint"); color: Qt.rgba(0.7,0.75,0.9,0.6); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                                Text { visible: root.capKey===""; text: Config.t("control.shortcutEscHint"); color: Qt.rgba(0.7,0.75,0.9,0.6); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                            }
                                        }
                                    }
                                }
                            }
                            Item { width: 1; height: 8 }
                            Info { text: Config.t("control.shortcutInfo") }
                        }
                        // 4 Météore
                        Column { id: meteoCol; visible: root.cat===4; width: parent.width; spacing: 10
                            ToggleRow { label: Config.t("control.meteoreAuroraLabel"); hint: Config.t("control.meteoreAuroraHint"); value: Config.meteoreAurora; onChanged: function(v){ Config.meteoreAurora=v; Config.save() } }
                            ToggleRow { label: Config.t("control.skychartFaintStarsLabel"); hint: Config.t("control.skychartFaintStarsHint"); value: Config.skychartFaintStars; onChanged: function(v){ Config.skychartFaintStars=v; Config.save() } }
                            ToggleRow { label: Config.t("control.skychartPrecessionLabel"); hint: Config.t("control.skychartPrecessionHint"); value: Config.skychartPrecession; onChanged: function(v){ Config.skychartPrecession=v; Config.save() } }
                            ToggleRow { label: Config.t("control.skychartStereographicLabel"); hint: Config.t("control.skychartStereographicHint"); value: Config.skychartStereographic; onChanged: function(v){ Config.skychartStereographic=v; Config.save() } }
                            SliderRow { label: Config.t("control.skychartBortleLabel"); from: 1; to: 9; suffix: ""; value: Config.skychartBortle; onMoved: function(v){ Config.skychartBortle=Math.round(v); Config.save() } }
                            Text { text: Config.t("control.weatherCurrentPlace"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
                            Row { spacing: 8
                                Text { text: Config.weatherPlace; color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13); anchors.verticalCenter: parent.verticalCenter }
                                Text { text: Config.weatherLat.toFixed(2) + ", " + Config.weatherLon.toFixed(2); color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { text: Config.t("control.weatherUnits"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); topPadding: 4 }
                            Segmented { options: [{key:"celsius",label:"°C"},{key:"fahrenheit",label:"°F"}]; value: Config.weatherUnit
                                onPicked: function(k){ Config.weatherUnit=k; Config.save() } }
                            Text { text: Config.t("control.weatherChangePlace"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); topPadding: 4 }
                            Row { spacing: 8
                                Rectangle { width: meteoCol.width - 106; height: 28; radius: 8; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                    Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } text: "⌕"; color: Theme.accent; font.pixelSize: Theme.textMD }
                                    TextInput { id: placeSearch; anchors { left: parent.left; leftMargin: 30; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); clip: true; selectByMouse: true
                                        onAccepted: root.searchPlace(text)
                                        Text { visible: placeSearch.text===""; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: Config.t("control.weatherPlacePlaceholder"); color: Qt.rgba(0.7,0.75,0.9,0.4); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) } }
                                }
                                Rectangle { width: 90; height: 28; radius: 8; color: Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.2); border.color: Theme.accent; border.width: 1
                                    Text { anchors.centerIn: parent; text: Config.t("control.weatherSearch"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.searchPlace(placeSearch.text) }
                                }
                            }
                            Column { width: parent.width; spacing: 3
                                Repeater { model: root.geoResults
                                    delegate: Rectangle { required property var modelData
                                        width: meteoCol.width; height: 30; radius: 6; color: gHov.containsMouse ? Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.14) : Theme.indigo
                                        border.color: gHov.containsMouse ? Theme.accent : Theme.panelBorder; border.width: 1
                                        Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                               text: modelData.name + (modelData.admin1 ? ", " + modelData.admin1 : "") + (modelData.country ? " · " + modelData.country : "")
                                               color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                        Text { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                               text: modelData.lat.toFixed(2) + ", " + modelData.lon.toFixed(2); color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
                                        MouseArea { id: gHov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.pickPlace(modelData); placeSearch.text = "" } }
                                    }
                                }
                            }
                            Info { text: Config.t("control.weatherInfo") }
                        }
                        // 5 Intégrations
                        Column { visible: root.cat===5; width: parent.width; spacing: 6
                            Text { text: Config.t("control.cmdPaletteTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8 }
                            Text { text: Config.t("control.cmdWebDefault"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            Segmented { options: root.webEngineOpts; value: Config.paletteWebDefault; onPicked: function(k){ Config.paletteWebDefault = k; Config.save() } }
                            Text { text: Config.t("control.cmdFileRoot"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 6 }
                            Segmented { options: root.fileRoots; value: Config.paletteFileRoot; onPicked: function(k){ Config.paletteFileRoot = k; Config.save() } }
                            Info { text: Config.t("control.cmdInfo") }

                            // system tool detection — gold pip: found, rose ring: missing
                            Text { text: Config.t("control.toolsTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Flow { width: parent.width; spacing: 6
                                Repeater { model: Config.toolList
                                    delegate: Row { required property string modelData; spacing: 4
                                        readonly property bool found: (Config.toolScan, Config.has(modelData))
                                        Text { text: found ? "●" : "○"; color: found ? Theme.gold : Theme.rose
                                               font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: modelData; color: found ? Theme.moonstone : Theme.tint(Theme.rose, 0.85)
                                               font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11); anchors.verticalCenter: parent.verticalCenter
                                               rightPadding: 8 }
                                    } } }
                            Info { text: Config.t("control.toolsHint") }
                        }
                        // 6 À propos
                        Column { visible: root.cat===6; width: parent.width; spacing: 6
                            Info { text: Config.t("control.aboutVersion") }
                            Info { text: Config.t("control.aboutFeatures") }
                            Text { text: Config.t("control.aboutSecSystem"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Info { text: Config.t("control.aboutHyprland") + " " + (root.sysHyprland || "…") }
                            Info { text: Config.t("control.aboutQuickshell") + " " + (root.sysQuickshell || "…") }
                            Info { text: Config.t("control.aboutTheme") }
                            Text { text: Config.t("control.aboutSecPaths"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Info { text: Config.t("control.aboutConfig") }
                            Text { text: Config.t("control.aboutSecLicense"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 10 }
                            Info { text: Config.t("control.aboutLicense") }
                        }
                        // 7 Astrolabe
                        Column { visible: root.cat===7; width: parent.width; spacing: 4
                            Info { text: Config.t("control.astroInfo") }

                            Text { text: Config.t("control.astroModules"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 6 }
                            Repeater { model: root.astroModules
                                delegate: ToggleRow { required property var modelData
                                    label: modelData.label
                                    value: (Config.astrolabeModules, root.astroModuleOn(modelData.key))
                                    onChanged: function(v){ root.setAstroModule(modelData.key, v) } } }

                            Text { text: Config.t("control.astroDisplay"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            Text { text: Config.t("control.astroTempUnit"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            Segmented { options: root.astroTempOpts; value: Config.astrolabeTempUnit; onPicked: function(k){ Config.astrolabeTempUnit=k; Config.save() } }
                            ToggleRow { label: Config.t("control.astroColorLoadLabel"); hint: Config.t("control.astroColorLoadHint"); value: Config.astrolabeColorLoad; onChanged: function(v){ Config.astrolabeColorLoad=v; Config.save() } }

                            Text { text: Config.t("control.astroData"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            Text { text: Config.t("control.astroRefreshLabel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            SegmentedWrap { options: root.astroRefreshOpts; value: String(Config.astrolabeRefresh); onPicked: function(k){ Config.astrolabeRefresh=parseFloat(k); Config.save() } }
                            Text { text: Config.t("control.astroProcShown"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Segmented { options: root.astroCountOpts; value: String(Config.astrolabeTopCount); onPicked: function(k){ Config.astrolabeTopCount=parseInt(k); Config.save() } }
                            Text { text: Config.t("control.astroProcSort"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Segmented { options: root.astroSortOpts; value: Config.astrolabeTopSort; onPicked: function(k){ Config.astrolabeTopSort=k; Config.save() } }

                            Text { text: Config.t("control.astroDecor"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            ToggleRow { label: Config.t("control.astroTickRingLabel"); hint: Config.t("control.astroTickRingHint"); value: Config.astrolabeTickRing; onChanged: function(v){ Config.astrolabeTickRing=v; Config.save() } }
                            ToggleRow { label: Config.t("control.astroActivityLabel"); hint: Config.t("control.astroActivityHint"); value: Config.astrolabeActivity; onChanged: function(v){ Config.astrolabeActivity=v; Config.save() } }
                            ToggleRow { label: Config.t("control.astroLinks"); value: Config.astrolabeLinks; onChanged: function(v){ Config.astrolabeLinks=v; Config.save() } }
                            ToggleRow { label: Config.t("control.astroHideBattery"); value: Config.astrolabeHideBattery; onChanged: function(v){ Config.astrolabeHideBattery=v; Config.save() } }
                            ToggleRow { label: Config.t("control.astroHistoryLabel"); hint: Config.t("control.astroHistoryHint"); value: Config.astrolabeHistory; onChanged: function(v){ Config.astrolabeHistory=v; Config.save() } }
                        }
                        // 8 Échelles — per-menu UI scale
                        Column { visible: root.cat===8; width: parent.width; spacing: 4
                            Info { text: Config.t("control.scalesInfo") }

                            Text { text: Config.t("control.scalesMenuSize"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 6 }
                            Repeater { model: root.menuList
                                delegate: SliderRow { required property var modelData
                                    label: modelData.label
                                    from: 0.5; to: 2.0; suffix: "×"
                                    value: (Config.menuScales, root.menuScaleOf(modelData.key))
                                    onMoved: function(v){ root.setMenuScale(modelData.key, v) } } }
                        }
                        // 9 Notifications
                        Column { visible: root.cat===9; width: parent.width; spacing: 4
                            ToggleRow { label: Config.t("control.dnd"); value: Config.dnd; onChanged: function(v){ Config.dnd=v; Config.save() } }
                            ToggleRow { label: Config.t("control.notifGroup"); hint: Config.t("control.notifGroupHint"); value: Config.notifGroup; onChanged: function(v){ Config.notifGroup=v; Config.save() } }
                            SliderRow { label: Config.t("control.notifScale"); from: 0.5; to: 2.0; suffix: "×"; value: Config.notifScale; onMoved: function(v){ Config.notifScale=Math.round(v*20)/20; Config.save() } }

                            Text { text: Config.t("control.dndScheduleTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            Text { text: Config.t("control.dndUntil"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            SegmentedWrap {
                                options: [ { key:"30", label: Config.t("control.dndUntil30") },
                                           { key:"60", label: Config.t("control.dndUntil1h") },
                                           { key:"morning", label: Config.t("control.dndUntilMorning") },
                                           { key:"clear", label: Config.t("control.dndUntilClear") } ]
                                value: ""
                                onPicked: function(k){
                                    if (k === "clear") { LunarConsoleState.dndClear(); return }
                                    if (k === "morning") {
                                        var now = new Date(); var m = new Date(now); m.setHours(7,0,0,0)
                                        if (m <= now) m.setDate(m.getDate()+1)
                                        LunarConsoleState.dndFor(Math.round((m - now)/60000)); return
                                    }
                                    LunarConsoleState.dndFor(parseInt(k))
                                }
                            }
                            Info { visible: LunarConsoleState.dndUntilActive
                                   text: Config.t("control.dndUntilActive").replace("%1", Qt.formatDateTime(new Date(Config.dndUntil), "HH:mm")) }
                            ToggleRow { label: Config.t("control.dndScheduleLabel"); hint: Config.t("control.dndScheduleHint"); value: Config.dndSchedule; onChanged: function(v){ Config.dndSchedule=v; Config.save() } }
                            Row { visible: Config.dndSchedule; spacing: 12
                                Column { spacing: 2
                                    Text { text: Config.t("control.windowStart"); color: Qt.rgba(0.75,0.79,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    TimeField { value: Config.dndStart; onCommitted: function(v){ Config.dndStart=v; Config.save() } }
                                }
                                Column { spacing: 2
                                    Text { text: Config.t("control.windowEnd"); color: Qt.rgba(0.75,0.79,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    TimeField { value: Config.dndEnd; onCommitted: function(v){ Config.dndEnd=v; Config.save() } }
                                }
                            }
                            Info { text: Config.t("control.notifInfo") }
                        }
                        // 10 Verrouillage & Veille
                        Column { visible: root.cat===10; width: parent.width; spacing: 4
                            Text { text: Config.t("control.idleTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8 }
                            ToggleRow { label: Config.t("control.screensaver"); value: Config.screensaver; onChanged: function(v){ Config.screensaver=v; Config.save() } }
                            SliderRow { label: Config.t("control.idleScreensaverDelay"); from: 1; to: 30; suffix: " min"; value: Config.idleScreensaverMin; onMoved: function(v){ Config.idleScreensaverMin=Math.round(v); root.scheduleIdleApply() } }
                            SliderRow { label: Config.t("control.idleLockDelay"); from: 1; to: 60; suffix: " min"; value: Config.idleLockMin; onMoved: function(v){ Config.idleLockMin=Math.round(v); root.scheduleIdleApply() } }
                            SliderRow { label: Config.t("control.idleDpmsDelay"); from: 1; to: 60; suffix: " min"; value: Config.idleDpmsMin; onMoved: function(v){ Config.idleDpmsMin=Math.round(v); root.scheduleIdleApply() } }
                            // test the screensaver without waiting for the idle timeout — close
                            // Settings first, then enter after a beat (any input exits the saver,
                            // so the click's own events must be long gone)
                            Rectangle {
                                width: idleTestT.implicitWidth + 22; height: 30; radius: 8
                                color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                opacity: Config.screensaver ? 1 : 0.4
                                Text { id: idleTestT; anchors.centerIn: parent; text: Config.t("control.idleTest"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: { if (!Config.screensaver) return; root.close(); idleTestTimer.restart() } }
                            }

                            // ── night light ──
                            Text { text: Config.t("control.nightTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            SegmentedWrap {
                                opacity: LunarConsoleState.nightAvailable ? 1 : 0.4
                                options: [ { key:"off", label: Config.t("control.nightModeOff") },
                                           { key:"manual", label: Config.t("control.nightModeManual") },
                                           { key:"auto", label: Config.t("control.nightModeAuto") },
                                           { key:"custom", label: Config.t("control.nightModeCustom") } ]
                                value: Config.nightMode
                                onPicked: function(k){ if (LunarConsoleState.nightAvailable) LunarConsoleState.setNightMode(k) }
                            }
                            Info { visible: !LunarConsoleState.nightAvailable; text: Config.t("control.nightUnavailable") }
                            SliderRow { label: Config.t("control.nightTemp"); from: 2500; to: 6000; suffix: " K"; value: Config.nightTemp; onMoved: function(v){ Config.nightTemp=Math.round(v/100)*100; Config.save() } }
                            Row { visible: Config.nightMode==="custom"; spacing: 12
                                Column { spacing: 2
                                    Text { text: Config.t("control.windowStart"); color: Qt.rgba(0.75,0.79,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    TimeField { value: Config.nightStart; onCommitted: function(v){ Config.nightStart=v; Config.save() } }
                                }
                                Column { spacing: 2
                                    Text { text: Config.t("control.windowEnd"); color: Qt.rgba(0.75,0.79,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                    TimeField { value: Config.nightEnd; onCommitted: function(v){ Config.nightEnd=v; Config.save() } }
                                }
                            }
                            Info { text: Config.t("control.nightInfo") }

                            // ── capture & énergie ──
                            Text { text: Config.t("control.captureTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            ToggleRow { label: Config.t("control.keepAwakeLabel"); hint: Config.t("control.keepAwakeHint"); value: LunarConsoleState.keepAwake; onChanged: function(v){ LunarConsoleState.keepAwake = v } }
                            Text { text: Config.t("control.recordTarget"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Segmented {
                                options: [ { key:"focused", label: Config.t("control.recordTargetFocused") },
                                           { key:"all", label: Config.t("control.recordTargetAll") },
                                           { key:"region", label: Config.t("control.recordTargetRegion") } ]
                                value: Config.recordTarget; onPicked: function(k){ Config.recordTarget=k; Config.save() }
                            }
                            Text { text: Config.t("control.recordFps"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Segmented {
                                options: [ { key:"30", label:"30" }, { key:"60", label:"60" }, { key:"120", label:"120" } ]
                                value: String(Config.recordFps); onPicked: function(k){ Config.recordFps=parseInt(k); Config.save() }
                            }
                            ToggleRow { label: Config.t("control.recordAudioLabel"); value: Config.recordAudio; onChanged: function(v){ Config.recordAudio=v; Config.save() } }
                            Info { text: Config.t("control.recordInfo") }

                            Text { text: Config.t("control.lockTitle"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1.8; topPadding: 8 }
                            SliderRow { label: Config.t("control.lockBright"); from: 0.4; to: 1.6; suffix: "×"; value: Config.lockBackdropBright; onMoved: function(v){ Config.lockBackdropBright=Math.round(v*20)/20; Config.save() } }
                            Text { text: Config.t("control.lockChibi"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); topPadding: 4 }
                            Row { spacing: 8
                                Rectangle {
                                    width: 320; height: 30; radius: 8
                                    color: Theme.indigo; border.color: chibiInput.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                                    TextInput {
                                        id: chibiInput
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: Config.lockChibi
                                        color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11)
                                        selectionColor: Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.35)
                                        onAccepted: { Config.lockChibi = text.trim(); Config.save() }
                                    }
                                }
                                Rectangle {
                                    width: clrT.implicitWidth + 16; height: 30; radius: 8
                                    color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                    visible: Config.lockChibi !== ""
                                    Text { id: clrT; anchors.centerIn: parent; text: "✕"; color: Theme.rose; font.pixelSize: Theme.textMD }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Config.lockChibi = ""; chibiInput.text = ""; Config.save() } }
                                }
                            }
                            Info { text: Config.t("control.lockChibiHint") }
                            // safe lock-screen preview (LockPreview overlay — no PAM, Escape
                            // closes). Self-IPC: LockPreview's requestOpen auto-closes Settings.
                            Rectangle {
                                width: lockTestT.implicitWidth + 22; height: 30; radius: 8
                                color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                                Text { id: lockTestT; anchors.centerIn: parent; text: Config.t("control.lockTest"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["qs","ipc","-c","selene","call","lockpreview","toggle"]) }
                            }
                            Info { text: Config.t("control.previewHint") }
                        }
                    }
                }

                // ── scroll affordance — long chapters (Surfaces…) continue below the
                // fold; the gutter bar + bottom fade make that visible. Sits in the
                // 30 px right margin so it never overlaps the flush-right toggles.
                Item {
                    id: scrollRail
                    anchors { top: rFlick.top; bottom: rFlick.bottom; right: rFlick.right; rightMargin: -12 }
                    width: 3
                    visible: rFlick.contentHeight > rFlick.height
                    opacity: rFlick.moving || railDrag.pressed ? 0.95 : 0.4
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                    Rectangle { anchors.fill: parent; radius: 1.5; color: Theme.tint(Theme.gold, 0.25) }
                    Rectangle {
                        id: railThumb
                        width: parent.width; radius: 1.5
                        color: Theme.tint(Theme.gold, 0.8)
                        height: Math.max(30, scrollRail.height * rFlick.height / Math.max(1, rFlick.contentHeight))
                        y: (scrollRail.height - height)
                           * (rFlick.contentY / Math.max(1, rFlick.contentHeight - rFlick.height))
                    }
                    MouseArea {
                        id: railDrag
                        anchors.fill: parent; anchors.margins: -6     // fat hit zone around the thin rail
                        cursorShape: Qt.PointingHandCursor
                        function steer(my) {
                            var f = Math.max(0, Math.min(1, (my - 6 - railThumb.height / 2) / Math.max(1, scrollRail.height - railThumb.height)))
                            rFlick.contentY = f * (rFlick.contentHeight - rFlick.height)
                        }
                        onPressed: function(e) { steer(e.y) }
                        onPositionChanged: function(e) { if (pressed) steer(e.y) }
                    }
                }
                Rectangle {
                    anchors { left: rFlick.left; right: rFlick.right; bottom: rFlick.bottom }
                    height: 28
                    enabled: false
                    visible: rFlick.contentHeight > rFlick.height
                    opacity: rFlick.atYEnd ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: Qt.rgba(0.031,0.047,0.13,0.95) }
                    }
                }
            }
        }

        // toast (e.g. "Raccourci mis à jour")
        Rectangle {
            visible: root.toast !== ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 44 }
            width: toastText.implicitWidth + 34; height: 34; radius: 17
            color: Qt.rgba(0.031,0.047,0.13,0.97); border.color: Theme.accent; border.width: 1
            Text { id: toastText; anchors.centerIn: parent; text: root.toast; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
        }

        // footer keybind hints
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
            spacing: 18
            Text { text: root.cat===3 ? Config.t("control.footerShortcuts")
                                      : Config.t("control.footerDefault")
                   color: Qt.rgba(0.7,0.75,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
        }
    }
}
