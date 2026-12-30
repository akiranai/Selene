import "."
import "settings"
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "../search-logic.js" as Search
import "../settings-index.js" as SettingsIndex

// Selene Control — Settings. Two pages of a codex: the chapters (or what a search found) on the left, the
// chosen chapter on the right. A chapter is settings/<name>Page.qml, made of the rows of settings/SetRow.qml,
// which read and write Config (selene.json), an option of Hyprland (HyprOptions) or a state of the shell.
// This file has what they share: the way through chapters and rows by mouse, keys and search, the questions
// at the foot, the shortcut editor, wallpapers, palettes. `settings toggle` IPC / SUPER+, / Esc.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    Component.onDestruction: OrbitState.farewell()
    WlrLayershell.namespace: "selene:settings"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
        // the n-th chapter of the list (0 = first), opening Settings if needed
        function chapter(n: int): void { if (n < 0 || n >= root.ids.length) return; root.cat = n; if (!root.visible) root.open() }
        // open on one setting, by its text key ("control.dnd") — the launcher uses this
        function find(key: string): void { root.goTo(key) }
    }

    // ── the chapters, in the order of the list ──────────────────────────────
    // <name>Page.qml; the words are control.chap<name>Name, …Sub (under the title) and …Keys (other words for the search)
    readonly property var ids: ["Look", "Wall", "Menus", "Bar", "Motion", "Notif", "Screens", "Windows", "Input", "Lock", "Weather", "Astrolabe", "Shortcuts", "Orbit", "About"]
    readonly property var sigils: ["✦", "❀", "◯", "☰", "☾", "❖", "▭", "▣", "➤", "☽", "☁", "✶", "⌨", "☌", "ⓘ"]
    readonly property var chapters: ids.map(function(n, i) { return { sigil: root.sigils[i], name: Config.t("control.chap" + n + "Name"), sub: Config.t("control.chap" + n + "Sub"), keys: Config.t("control.chap" + n + "Keys") } })
    function subFor(i) { return ids[i] === "Shortcuts" ? BindingModel.bindings.length + Config.t("control.bindingsCountSuffix") : root.chapters[i].sub }
    property int cat: 0                          // the chosen chapter …
    property int shown: 0                        // … and the one on the page, once the old one has gone
    property int way: 1                          // where the new one comes from: 1 below, -1 above
    onCatChanged: {
        setMark(null); question = null; stopCatching(); foundAnim.stop()
        way = cat > shown ? 1 : -1
        if (!visible || !Motion.on || prog < 0.05) { turn.stop(); turned(); leaf.opacity = 1; leafAt.y = 0; foundGlow.opacity = 0 }
        else if (cat === shown) { turn.stop(); settle.restart() }        // back before the old one had gone
        else { settle.stop(); turn.restart() }
    }
    function turned() { shown = cat; rollAnim.stop(); rFlick.contentY = 0; enter() }
    // what a page wants to know freshly when it is shown
    function enter() { var n = ids[shown]; if (n === "Screens") LunarConsoleState.listScreens(); if (n === "Motion") loadRunningApps(); if (n === "Orbit") OrbitState.scan() }
    onVisibleChanged: if (visible) { rest.focus = true; inPage = false; setMark(null); HyprOptions.refresh(); enter() } else { question = null; tocSearch.text = ""; toast = "" }
    function stepChapter(d) { cat = Math.max(0, Math.min(ids.length - 1, cat + d)) }

    // ── the search: every row and chapter (settings-index.js, written by scripts/settings-index.py) and shortcut, best first ──
    readonly property var without: Laptop.present ? [] : SettingsIndex.laptop      // what this machine does not have
    readonly property var everything: SettingsIndex.rows.filter(function(r) { return without.indexOf(r[0]) < 0 }).map(function(r) { var under = r[3][0] ? Config.t(r[3][0]) : ""; return { key: r[0], name: Config.t(r[0]), under: under, more: [r[1] ? Config.t(r[1]) : "", under].concat(r[3].slice(1).map(function(k) { return Config.t(k) })), cat: r[2] } })
        .concat(chapters.map(function(c, i) { return { key: "", name: c.name, more: [c.sub, c.keys], cat: i } }))
        .concat(BindingModel.bindings.map(function(b) { var c = (b.mods || []).concat([b.key]).join(" + "); return { key: BindingModel.label(b), combo: true, name: BindingModel.label(b), under: c, more: [c], cat: root.ids.indexOf("Shortcuts") } }))
    property string query: ""
    readonly property bool searching: query.trim() !== ""
    // chapters before titles before rows that fit as well; shortcuts only behind the settings
    readonly property var hits: {
        if (!searching) return []
        var l = Search.rank(query, everything, function(x) { return [x.name, x.more, !x.key ? 2 : x.under ? 0 : 1] })
        return l.filter(function(x) { return !x.combo }).concat(l.filter(function(x) { return x.combo }).slice(0, 4)).slice(0, 12)
    }
    property int hitAt: 0
    onHitsChanged: hitAt = 0
    function showHit(i, keys) { var h = hits[i]; if (!h) return; hitAt = i; if (h.combo && sheet()) sheet().searchField.text = ""; goTo(h.key || "control.chap" + ids[h.cat] + "Name", h.cat, keys) }

    // to one setting, by the key of its words; `keys`: the keyboard goes there too
    function goTo(key, chapter, keys) {
        var c = chapter === undefined ? -1 : chapter
        if (c < 0) SettingsIndex.rows.forEach(function(r) { if (r[0] === key) c = r[2] })
        if (c < 0) c = ids.findIndex(function(n) { return "control.chap" + n + "Name" === key })
        if (c < 0) return
        if (!root.visible || closeAnim.running) root.open()
        locate.key = key; locate.keys = keys === true; locate.wait = 60
        root.cat = c; locate.restart()
    }
    // the rows of a page in their order, also those folded away or hidden: [{ it, label }]
    function rowsOf(item) {
        var out = []
        function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.label && (c.undo || c.press)) out.push(c); walk(c) } }
        walk(item); return out
    }
    function findText(item, text) {
        if (!item || !item.visible) return null
        if (item.text === text) return item
        for (var i = 0; i < item.children.length; i++) { var f = findText(item.children[i], text); if (f) return f }
        return null
    }
    Timer {
        id: locate
        property string key: ""
        property bool keys: false
        property int wait: 60                    // a new page is laid out when it is first drawn
        interval: wait
        onTriggered: {
            var page = leaves.itemAt(root.cat); page = page ? page.item : null
            if (root.shown !== root.cat || !page) { restart(); return }
            var l = root.rowsOf(page), i = l.findIndex(function(r) { return r.label === Config.t(key) }), it = l[i]
            for (var p = it ? it.parent : null, folded = false; p && p !== page; p = p.parent) if (p.open === false) { p.open = true; folded = true }
            if (folded) { wait = Theme.durMed + 60; restart(); return }
            while (it && !it.visible) it = l[--i]                                    // hidden now: the row before it that decides
            if (!it) { it = root.findText(page, Config.t(key)); while (it && it.parent && it.parent !== page && it.parent.height <= 64) it = it.parent }
            if (!it) { var r = SettingsIndex.rows.find(function(x) { return x[0] === key }); if (r && r[3][0]) it = root.findText(page, Config.t(r[3][0])) }      // a row this machine does not have: its group
            if (keys) {                                                              // a greyed row: the one before it that decides; a title: the first row under it
                var s = root.stops(), y = it ? root.seat(it).y : 0, n = it && it.undo && !it.stop ? root.it_y.filter(function(v) { return v <= y }).length - 1 : s.indexOf(it)
                if (n < 0) n = root.it_y.findIndex(function(v) { return v >= y })
                root.inPage = true; root.setMark(s[Math.max(0, n)] || null)
            }
            if (!it) return                                                          // a chapter
            foundGlow.it = it; foundAnim.restart(); foundGlow.follow(true)
        }
    }

    // ── by keys: from row to row ─────────────────────────────────────────────
    // A `stop` is anything with stop: true (settings/SetRow.qml says what else it can have) or a button or switch.
    property bool inPage: false                  // the keys walk in the page, not in the list of chapters
    property bool byKeys: false                  // … and were used last: the frame is seen until the mouse moves
    property Item mark: null
    onByKeysChanged: if (mark && mark.marked !== undefined) mark.marked = byKeys
    function stops() {
        var out = []
        function walk(it) {
            if (!it.visible || it.opacity < 0.05) return
            if (it.stop === false && !it.holds) return
            if (it.stop === true && !it.holds || it.live === true && (it.act || it.toggled)) {
                var at = seat(it); out.push(it); it_x.push(at.x); it_y.push(at.y); return
            }
            for (var i = 0; i < it.children.length; i++) walk(it.children[i])
        }
        it_x = []; it_y = []
        walk(leaf); return out
    }
    property var it_x: []; property var it_y: []       // where stops() found them
    // where a row rests: on a page that is still gliding in, the place it will come to
    function seat(it) {
        var at = it.mapToItem(pages, 0, 0)
        for (var p = it; p; p = p.parent) if (p === leaf) { at.y -= leafAt.y; break }
        return at
    }
    // a frame has as much air above the words as below the row: most rows begin with their words, a switch has air of its own
    function airOver(it) { return it.words && it.words.y === 0 ? 5 : 2 }
    function setMark(it) {
        if (mark && mark !== it && mark.marked !== undefined) mark.marked = false
        mark = it
        if (!it) return
        byKeys = true
        if (it.marked !== undefined) it.marked = true
        if (typing) rest.forceActiveFocus()
        here.follow(true)
        var y = here.goalY; if (y - 14 < rollGoal) roll(y - 14); else if (y + here.goalH + 14 > rollGoal + rFlick.height) roll(y + here.goalH + 14 - rFlick.height)
    }
    // the next line, there the stop nearest to the left edge of this one
    function goLine(d) {
        var l = stops(), i = l.indexOf(mark); if (!l.length) return
        if (i < 0) { setMark(d > 0 ? l[0] : l[l.length - 1]); return }
        var best = -1, cost = 1e9, top = it_y[i], end = top + l[i].height
        l.forEach(function(o, k) {
            var gap = d > 0 ? it_y[k] - end : top - it_y[k] - o.height; if (k === i || gap < -6) return
            var c = gap * 10 + Math.abs(it_x[k] - it_x[i]); if (c < cost) { cost = c; best = k }
        })
        if (best >= 0) setMark(l[best]); else roll(d > 0 ? 1e9 : 0)
    }
    function goSide(d) {
        var l = stops(), i = l.indexOf(mark), best = -1, cost = 1e9; if (i < 0) return false
        l.forEach(function(o, k) { var dx = (it_x[k] - it_x[i]) * d; if (k !== i && dx > 1 && dx < cost && it_y[k] < it_y[i] + l[i].height - 2 && it_y[k] + o.height > it_y[i] + 2) { cost = dx; best = k } })
        if (best >= 0) setMark(l[best])
        return best >= 0
    }
    function intoPage() { inPage = true; var l = stops(); setMark(mark && l.indexOf(mark) >= 0 ? mark : l[0] || null); if (!mark) inPage = false }
    function toList() { inPage = false; setMark(null); if (searching) tocSearch.forceActiveFocus(); else rest.forceActiveFocus() }
    // letters go straight into the search, as in the launcher
    function typeOn(e) {
        e.accepted = e.text.length === 1 && e.text > " " && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
        if (e.accepted) { tocSearch.forceActiveFocus(); tocSearch.text = e.text }
    }
    // the page glides to where the wheel or the keys lead
    readonly property real rollGoal: rollAnim.running ? rollAnim.to : rFlick.contentY
    function within(y) { return Math.max(0, Math.min(Math.max(0, rFlick.contentHeight - rFlick.height), y)) }
    function roll(y) { y = within(y); if (!Motion.on) { rollAnim.stop(); rFlick.contentY = y } else if (y !== rollGoal) { rollAnim.stop(); rollAnim.to = y; rollAnim.start() } }
    // back as it came: the marked row, or the one it stands in
    function undoMark() { for (var p = mark; p && p !== leaf; p = p.parent) if (p.undo) { if (p.own && p.live) p.undo(); return } }
    function pressMark() { if (mark.press) mark.press(); else if (mark.act) mark.act(); else if (mark.toggled) mark.toggled(!mark.value) }

    // something is being tried and goes back by itself: a setting of Hyprland, or how the screens stand
    readonly property var screens: { var l = leaves.count > 6 ? leaves.itemAt(ids.indexOf("Screens")) : null; return l ? l.item : null }
    readonly property bool onTrial: HyprOptions.trying || !!screens && screens.trying && ids[shown] === "Screens"
    // ── a question at the foot of the page: Enter is yes, Esc is no ──
    property var question: null                  // { text, yes, no }
    function ask(text, yes) { question = { text: text, yes: yes }; rest.forceActiveFocus() }
    function answer(ok) { var q = question; question = null; if (ok && q) q.yes() }
    // everything on this page back as it came (not what one has made or collected: palettes, favourites, rules, commands)
    function resetPage() {
        var l = rowsOf(leaves.itemAt(shown).item).filter(function(r) { return r.own }); if (!l.length) { showToast(Config.t("control.pageResetNone")); return }
        ask(Config.t(l.length === 1 ? "control.pageResetOne" : "control.pageResetAsk").replace("%1", l.length), function() {
            var keys = []; l.forEach(function(r) { if (r.keys.length) keys = keys.concat(r.keys); else r.undo() }); if (keys.length) Config.putBack(keys) })
    }

    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "settings" && root.visible) root.close()
        }
        function onCall(name) { if (name === "settings") root.open() }
    }
    function open()   {
        closeAnim.stop()   // (no eclipseGlow here — settings has no rim-flash channel)
        ModalState.requestOpen("settings"); loadWallpapers(); loadLiveWallpapers(); refreshLwe(); loadLocales(); loadDecorPacks(); Effects.probeDynCursors(); loadSysVersions()
        visible = true
        if (CarouselManager.styled && prog < 0.02) late.restart(); else { late.stop(); up = true }
        focusItem.forceActiveFocus()
    }
    function close()  {
        if (closeAnim.running) return
        root.letGo()
        ModalState.released("settings"); Config.save()
        late.stop()
        if (Motion.on || ModalState.active !== "") closeAnim.restart()
        else { up = false; visible = false }
    }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    // the window itself (Sheet) comes and goes as every other. From another menu it comes when that one's things have gone
    // (its clock fades meanwhile, Settings has none)
    property bool up: false
    readonly property real prog: card.p
    Timer { id: late; interval: CarouselManager.styleDur * 0.34; onTriggered: root.up = true }
    SequentialAnimation {
        id: closeAnim
        ScriptAction { script: if (Motion.on) root.up = false }        // without animations it stays until the next menu is there
        PauseAnimation { duration: Motion.shutDur + Motion.tail }
        ScriptAction { script: { root.up = false; root.visible = false } }
    }

    // ── what needs more than the value itself, however it was changed (a row, its way back, a profile) ──
    Connections {
        target: Config; enabled: root.visible
        function onAccentChanged() { Config.spreadColours() }
        // the moon gives the accent back, unless one is being chosen
        function onLunaisonChanged() { if (Config.lunaison || root.byHand) return; if (!(Config.palettes || []).some(function(p) { return p.name === Config.activePalette })) Config.activePalette = ""; Config.put("accent", Config.paletteAccent) }
        function onScreensaverChanged() { idleApply.restart() }
        function onIdleScreensaverMinChanged() { idleApply.restart() }
        function onIdleLockMinChanged() { idleApply.restart() }
        function onIdleDpmsMinChanged() { idleApply.restart() }
        function onIdleSuspendMinChanged() { idleApply.restart() }
        function onNightModeChanged() { LunarConsoleState.reconcileTimer.restart() }
        function onCursorSizeChanged() { pointerTimer.restart() }
        function onCursorLightColorChanged() { pointerTimer.restart() }
        function onCursorLightColor2Changed() { pointerTimer.restart() }
        function onCursorBodyColorChanged() { pointerTimer.restart() }
        function onCursorOutlineColorChanged() { pointerTimer.restart() }
        function onCursorLookChanged() { pointerTimer.restart() }
        function onLiveWallpaperEnabledChanged() { if (!Config.liveWallpaperEnabled) Quickshell.execDetached(["sh", "-c", "pkill -CONT -f -- linux-wallpaperengine; pkill -f -- linux-wallpaperengine"]); liveSoon.restart() }
        function onProfileSaid(words) { root.showToast(words) }
    }
    Timer { id: liveSoon; interval: 300; onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/apply-wallpapers.sh"]) }      // live wallpapers start again with what was changed
    Timer { id: idleApply; interval: 700; onTriggered: Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/apply-idle.sh"]) }
    // the pointer is drawn again (half a second), after the settings have been written; older programs follow at the next login (hyprland.lua)
    Timer { id: pointerTimer; interval: 400; onTriggered: Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/build-cursor-theme.sh"), "--if-changed"]) }
    // the screen saver, to look at it: comes when Settings has gone, a moving mouse does not end it
    Timer { id: idleTestTimer; interval: 600; onTriggered: IdleState.enterPreview() }
    function testIdleSoon() { idleTestTimer.restart() }
    // an accent chosen by hand: the moon no longer changes it, and a palette that was only this colour is not in use any more
    property bool byHand: false
    function ownAccent() {
        byHand = true; if (Config.lunaison) Config.put("lunaison", false); byHand = false
        var p = (Config.palettes || []).find(function(x) { return x.name === Config.activePalette }); if (!p || p.mode !== "theme") Config.put("activePalette", "")
    }

    // ── the shortcut editor: in-place key capture + Lua write-back via scripts/rebind.py ──
    // The panel holds exclusive keyboard focus while open, so we capture the combo straight
    // from Keys (the global-shortcut dispatch path is dead on this build). Editing only ever
    // rewrites the combo of one hl.bind() line; the dispatcher/action is left verbatim.
    property int editingLine: -1
    property var capMods: []
    property string capKey: ""
    property string capConflict: ""
    property string toast: ""
    property string scQuery: ""
    property bool addCapturing: false
    property bool adding: false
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
    property bool capPlain: false             // a letter, an arrow … alone was pressed: as a shortcut it could no longer be typed
    onCapKeyChanged: capPlain = false
    onAddCapturingChanged: capPlain = false
    onEditingLineChanged: capPlain = false
    function captureKey(e) {
        var key = root.keyNameFromEvent(e), mods = root.modsFromEvent(e)
        if (key === "") return
        if (!/^(F[0-9]+|Print)$/.test(key) && !mods.some(function(m) { return m !== "SHIFT" })) {
            root.capMods = []; root.capKey = ""; root.capConflict = ""; root.capPlain = true; return
        }
        root.capMods = mods
        root.capKey = key
        root.capConflict = root.findConflict(mods, key)
    }
    function comboStr() { return root.capMods.concat([root.capKey]).join(" + ") }
    // Enter an empty submap (defined in hyprland.lua) so EVERY key reaches this surface during
    // capture — exclusive focus alone doesn't stop Hyprland from firing already-bound combos.
    function enterCapture() { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"selene-capture\")"]) }
    function exitCapture()  { Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"]) }
    function startEdit(line) {
        if (line < 0) return
        root.cancelAdd()
        root.editingLine = line; root.capMods = []; root.capKey = ""; root.capConflict = ""
        root.enterCapture()
        rest.forceActiveFocus()
    }
    // a field of text or another chapter wants the keys: Tab or an arrow there must not become the shortcut
    function stopCatching() { if (root.editingLine >= 0) root.cancelEdit(); if (root.addCapturing) { root.addCapturing = false; root.exitCapture() } }
    onTypingChanged: if (typing) stopCatching()
    // the form for a new one goes: the keys do not stay in its fields
    onAddingChanged: { var s = sheet(); if (!adding && s && (s.commandField.activeFocus || s.labelField.activeFocus)) rest.forceActiveFocus() }
    // on closing: the keys belong to the desktop again
    function letGo() { if (root.editingLine >= 0) root.cancelEdit(); if (root.adding) root.cancelAdd() }
    function cancelEdit() { root.editingLine = -1; root.capMods = []; root.capKey = ""; root.capConflict = ""; root.exitCapture() }
    function runRebind(args, msg) {
        var cmd = ["python3", Quickshell.shellPath("scripts/rebind.py")].concat(args)
        if (rebindProc.running && "" + cmd === "" + rebindProc.command) return        // pressed twice: it is being written already
        root.pendingMsg = msg; rebindProc.command = cmd
        rebindProc.buf = ""; rebindProc.running = true
    }
    function confirmEdit() {
        if (root.capKey === "" || root.editingLine < 0) return
        root.exitCapture()
        root.runRebind(["--line", String(root.editingLine), "--combo", root.comboStr()], Config.t("control.toastRebindUpdated"))
    }
    function deleteLine(line) { root.letGo(); root.runRebind(["--line", String(line), "--delete"], Config.t("control.toastRebindDeleted")) }
    // add a new exec binding
    readonly property int keysPage: ids.indexOf("Shortcuts")
    function sheet() { var l = leaves.itemAt(keysPage); return l ? l.item : null }
    function startAdd()        { root.letGo(); root.adding = true; root.capMods = []; root.capKey = ""; root.capConflict = ""; sheet().commandField.text = ""; sheet().labelField.text = "" }
    function cancelAdd()       { if (!root.adding) return; root.adding = false; root.addCapturing = false; root.exitCapture(); root.capMods = []; root.capKey = "" }
    function startAddCapture() { root.addCapturing = true; root.capMods = []; root.capKey = ""; root.capConflict = ""; root.enterCapture(); rest.forceActiveFocus() }
    function confirmAdd() {
        var c = sheet().commandField.text.trim(); if (root.capKey === "" || c === "") return
        root.exitCapture()
        root.runRebind(["--add", "--combo", root.comboStr(), "--exec", c, "--label", sheet().labelField.text.trim()], Config.t("control.toastRebindAdded"))
    }
    // undo what this editor changed, and nothing else
    function doReset() { root.letGo(); root.runRebind(["--reset"], Config.t("control.toastRebindReset")) }
    function showToast(t) { root.toast = t; toastTimer.restart() }
    readonly property bool typing: { var i = focusItem.Window.activeFocusItem; return !!i && i.cursorPosition !== undefined }

    // the search field of the page of shortcuts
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
            root.editingLine = -1; root.addCapturing = false; root.adding = false
            root.capMods = []; root.capKey = ""; root.capConflict = ""
            root.exitCapture(); rebindProc.buf = ""
        }
    }
    Timer { id: toastTimer; interval: 2200; onTriggered: root.toast = "" }

    // ── the place of the weather, by its name (Open-Meteo) ──
    property var geoResults: []
    property string geoNote: ""                  // "looking…", or why there is nothing to choose
    Process { id: geoProc
        stdout: StdioCollector { id: placesOut }      // whole: a letter cut in two between pieces came out broken
        onExited: function(code) {
            var l = null; try { l = JSON.parse(placesOut.text).results || [] } catch (e) {}
            root.geoResults = (l || []).map(function(x) { return { name: x.name, country: x.country || "", admin1: x.admin1 || "", lat: x.latitude, lon: x.longitude } })
            root.geoNote = !l ? Config.t("control.weatherOffline") : l.length ? "" : Config.t("control.weatherNothing")
        }
    }
    function searchPlace(q) {
        if (!q || q.trim() === "") return
        geoProc.command = ["curl", "-sf", "--max-time", "8", "https://geocoding-api.open-meteo.com/v1/search?name="
                           + encodeURIComponent(q.trim()) + "&count=6&language=" + encodeURIComponent(Config.uiLocale || "en")]
        root.geoResults = []; root.geoNote = Config.t("control.weatherLooking")
        geoProc.running = true
    }
    function pickPlace(r) {
        Config.weatherPlace = r.name; Config.weatherLat = r.lat; Config.weatherLon = r.lon; Config.save()
        root.geoResults = []
    }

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
        // one line "id <tab> title <tab> picture" for each wallpaper, all of them in one go: there can be hundreds
        command: ["sh", "-c", '[ -d "$2" ] && exec python3 -I -c "$1" "$2"', "_", `import glob, json, re, sys
sys.stdout.reconfigure(errors="replace")
for p in sorted(glob.glob(glob.escape(sys.argv[1]) + "/*/project.json")):
    d, t = p[:-13], ""
    try: t = re.sub(r"[\\t\\r\\n]+", " ", str(json.load(open(p, encoding="utf-8-sig")).get("title") or ""))
    except (OSError, ValueError, AttributeError): pass
    print(d.split("/")[-1], t, (sorted(glob.glob(glob.escape(d) + "/preview.*")) or [""])[0], sep="\\t")`, root.weWorkshopDir]
        stdout: SplitParser { onRead: function(l){ if (!l) return; var a = l.split("\t"); root.weListProc._l.push({ id: a[0]||"", title: a[1]||"", preview: a[2]||"" }) } }
        onExited: function(){ root.liveWallpapers = root.weListProc._l.slice(); root.weListProc._l = [] }
    }
    function loadLiveWallpapers() { weListProc.running = true }
    // expand a target to concrete output names ("*" = every screen, the "All screens" chip)
    function screensFor(screen) {
        if (screen === "*") { var a = []; for (var i = 0; i < Quickshell.screens.length; i++) a.push(Quickshell.screens[i].name); return a }
        return screen ? [screen] : []
    }
    // a live wallpaper: what one screen has of its own, else what is common (Config.liveWallpaperFps, …Audio, …Volume and so on)
    function lwCommon(key) { return Config["liveWallpaper" + key[0].toUpperCase() + key.slice(1)] }
    function lwSetting(screen, key) {
        var o = (Config.liveWallpaperByScreen || ({}))[screensFor(screen)[0]]          // "*" shows the first screen's value
        return o && o[key] !== undefined ? o[key] : lwCommon(key)
    }
    function lwSet(screen, key, val) {                // without a value: back to the common one
        var m = Object.assign({}, Config.liveWallpaperByScreen || ({}))
        screensFor(screen).forEach(function(s) { var o = Object.assign({}, m[s] || ({})); if (val === undefined) delete o[key]; else o[key] = val; m[s] = o })
        Config.liveWallpaperByScreen = m; Config.save(); liveSoon.restart()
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
    function loadRunningApps() { runAppsProc.running = true }
    property Process runAppsProc: Process {
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector { id: appsOut }      // whole: a letter cut in two between pieces came out broken
        onExited: {
            var out = []
            try {
                var cs = JSON.parse(appsOut.text)
                for (var i = 0; i < cs.length; i++) {
                    var c = (cs[i].class || cs[i].initialClass || "").toLowerCase()
                    if (c && out.indexOf(c) < 0) out.push(c)
                }
            } catch(e) {}
            out.sort(); root.runningApps = out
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
        wePropsProc.command = ["timeout", "25", "linux-wallpaperengine", "--list-properties", id]
        wePropsProc.running = true
    }
    property Process wePropsProc: Process {
        stdout: StdioCollector { id: propsOut }      // whole: a letter cut in two between pieces came out broken
        onExited: { root.weProps = root.parseWeProps(propsOut.text); root.wePropsLoading = false }
    }
    function parseWeProps(text) {
        var out = []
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
            out.push(p)
        }
        return out
    }
    function weOwn(name) { return ((Config.liveWallpaperProps || ({}))[wePropsId] || ({}))[name] }
    function weProp(p) { var v = weOwn(p.name); return v !== undefined ? "" + v : p.value }      // chosen, else what it brings
    function setWeProp(name, val) {
        if (!wePropsId) return
        var all = Object.assign({}, Config.liveWallpaperProps || ({}))
        var cur = Object.assign({}, all[wePropsId] || ({}))
        if (val === undefined) delete cur[name]; else cur[name] = val
        all[wePropsId] = cur
        Config.liveWallpaperProps = all
        Config.save(); liveSoon.restart()
    }
    function resetWeProps(id) {
        if (!id) return
        var all = Object.assign({}, Config.liveWallpaperProps || ({}))
        delete all[id]
        Config.liveWallpaperProps = all
        Config.save(); liveSoon.restart()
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
    // DP-1 is no name for a person: its model stands before it
    function screenName(n) { var s = Quickshell.screens.find(function(x) { return x.name === n }); return n === "panel" ? Config.t("screens.panel") : s && s.model ? s.model + " · " + n : /^\d+$/.test(n) ? Config.t("control.screenLabel") + " " + n : n }
    readonly property var screenOpts: {
        var a = []
        for (var i = 0; i < Quickshell.screens.length; i++) a.push({ key: Quickshell.screens[i].name, label: root.screenName(Quickshell.screens[i].name) })
        if (a.length > 1) a.unshift({ key: "*", label: Config.t("control.screenAll") })   // broadcast to every screen
        return a
    }
    property string wpScreen: Quickshell.screens.length ? Quickshell.screens[0].name : ""
    // the wallpaper shown on a given output. For "*" (all screens) the one they all have, else "" (none of them marked)
    function wpFor(screen) {
        if (screen !== "*") return WallpaperState.current(screen)
        var all = root.screensFor("*").map(function(x) { return WallpaperState.current(x) })
        return all.length && all.every(function(p) { return p === all[0] }) ? all[0] : ""
    }

    // A file window is an ordinary window: under a menu nobody sees it. So the settings go while it is open and come back to the same place
    property bool away: false
    function fileWindow(proc) {
        if (!Config.has("zenity")) { showToast(Config.t("control.zenityMissing")); Config.toolScanProc.running = true; return }      // look again: it may be installed by now
        away = visible && !closeAnim.running; if (away) close(); proc.running = true
    }
    function comeBack() {
        if (wpImportProc.running || skyPickProc.running || palImportProc.running) return      // another file window is still up: not over it
        var b = away; away = false; if (b && ModalState.active === "") open()
    }

    // import an arbitrary image: pick via zenity, copy into the Selene gallery, apply to wpScreen
    property string wpImportTarget: ""
    property Process wpImportProc: Process {
        property string _name: ""
        stdout: SplitParser { onRead: function(l){ if (l) root.wpImportProc._name = l.trim() } }
        onExited: function(){
            root.comeBack()
            var n = root.wpImportProc._name; root.wpImportProc._name = ""
            if (n !== "") { root.loadWallpapers(); WallpaperState.apply(root.wpDir + n, root.wpImportTarget) }
        }
    }
    // POSIX single-quote a string for safe interpolation into an `sh -c …` command (so a
    // localized dialog title/filter containing an apostrophe can't break out of the quoting).
    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function importWallpaper(screen) {
        if (wpImportProc.running) return                 // its file window is open
        wpImportTarget = screen || root.wpScreen
        wpImportProc._name = ""
        var imgFilter = Config.t("control.importImageFilter") + " | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP"
        wpImportProc.command = ["sh","-c",
            "f=$(zenity --file-selection --title=" + root.shq(Config.t("control.importImageTitle")) + " " +
            "--file-filter=" + root.shq(imgFilter) + " 2>/dev/null); " +
            "[ -z \"$f\" ] && exit 0; b=$(basename \"$f\"); " +
            "mkdir -p \"$HOME/Pictures/Wallpapers/Selene\"; cd \"$HOME/Pictures/Wallpapers/Selene\" || exit 1; n=1; s=\"$b\"; while [ -e \"$b\" ] && ! cmp -s \"$f\" \"$b\"; do n=$((n+1)); b=\"${s%.*}-$n.${s##*.}\"; done; cp -f \"$f\" \"$b\" && echo \"$b\""]
        fileWindow(wpImportProc)
    }
    // pick a sky background via zenity → store its ABSOLUTE path as an override (no copy;
    // Config.skyImage() makes it win over the generated sky). kind: "disc" | "switcher" | "lock" | "lockPicture" | "lockChibi".
    property string skyPickKind: ""
    property Process skyPickProc: Process {
        property string _path: ""
        stdout: SplitParser { onRead: function(l){ if (l) root.skyPickProc._path = l.trim() } }
        onExited: function(){
            root.comeBack()
            var p = root.skyPickProc._path; root.skyPickProc._path = ""
            if (p !== "") root.applySkyPick(root.skyPickKind, p)
        }
    }
    function pickSky(kind) {
        if (skyPickProc.running) return
        skyPickKind = kind; skyPickProc._path = ""
        var imgFilter = Config.t("control.importImageFilter") + " | *.png *.jpg *.jpeg *.webp *.gif *.PNG *.JPG *.JPEG *.WEBP *.GIF"
        skyPickProc.command = ["sh","-c",
            "f=$(zenity --file-selection --title=" + root.shq(Config.t("control.importImageTitle")) + " " +
            "--file-filter=" + root.shq(imgFilter) + " 2>/dev/null); " +
            "[ -z \"$f\" ] && exit 0; echo \"$f\""]
        fileWindow(skyPickProc)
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
        if (kind === "lockPicture" || kind === "lockChibi") { Config.put(kind, path); return }      // the lock screen's own pictures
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
        for (var k in m) { var v = m[k]; if (WallpaperState.painted(v)) return WallpaperState.preview(v).slice(7); if (v && !WallpaperState.live(v)) return v }
        var w = WallpaperState.current(""); return WallpaperState.painted(w) ? WallpaperState.preview(w).slice(7) : w
    }

    // ── colour palettes (import .gpl / base16 / from wallpaper) ────────────
    readonly property string paletteScript: Quickshell.shellPath("scripts/import-palette.py")
    // run the importer; stdout is one line of normalized palette JSON
    property Process palImportProc: Process {
        stdout: StdioCollector { id: paletteOut }      // whole: a letter cut in two between pieces came out broken
        onExited: function(code){
            root.comeBack()
            var raw = paletteOut.text
            if (code === 9) return                       // nothing chosen
            try { Config.savePaletteEntry(JSON.parse(raw.trim())); root.showToast(Config.t("control.toastPaletteImported")) }
            catch (e) { root.showToast(Config.t("control.toastPaletteUnreadable")) }
        }
    }
    // kind: "gpl" | "base16" | "wallpaper". File kinds open a zenity picker first.
    function importPalette(kind) {
        if (palImportProc.running) return
        if (kind === "wallpaper") {
            var wp = root.wpFor(root.wpScreen) || WallpaperState.current("")
            if (wp.indexOf("we:") === 0) {       // a live one: its picture in the Workshop folder
                var lw = root.liveWallpapers.find(function(x) { return "we:" + x.id === wp }); wp = lw ? lw.preview : ""
            }
            if (WallpaperState.painted(wp)) wp = WallpaperState.preview(wp).slice(7)
            if (!wp) { root.showToast(Config.t("control.toastNoWallpaper")); return }
            palImportProc.command = [root.paletteScript, "--wallpaper", wp]
        } else {
            var flag = kind === "base16" ? "--base16" : "--gpl"
            var filt = kind === "base16" ? (Config.t("control.filterBase16Label") + " | *.yaml *.yml *.json")
                                         : (Config.t("control.filterGimpLabel") + " | *.gpl")
            var allFilt = Config.t("control.filterAllLabel") + " | *"
            palImportProc.command = ["sh","-c",
                "f=$(zenity --file-selection --title=" + root.shq(Config.t("control.importPaletteTitle")) +
                " --file-filter=" + root.shq(filt) + " --file-filter=" + root.shq(allFilt) + " 2>/dev/null); " +
                "[ -z \"$f\" ] && exit 9; exec " + root.paletteScript + " " + flag + " \"$f\""]
        }
        if (kind === "wallpaper") palImportProc.running = true; else fileWindow(palImportProc)
    }

    // the pages; each is made when it is first shown
    readonly property list<Component> sheets: [
        Component { LookPage { ctl: root } }, Component { WallPage { ctl: root } }, Component { MenusPage { ctl: root } }, Component { BarPage { ctl: root } }, Component { MotionPage { ctl: root } },
        Component { NotifPage { ctl: root } }, Component { ScreensPage { ctl: root } }, Component { WindowsPage { ctl: root } }, Component { InputPage { ctl: root } }, Component { LockPage { ctl: root } },
        Component { WeatherPage { ctl: root } }, Component { AstrolabePage { ctl: root } }, Component { ShortcutsPage { ctl: root } }, Component { OrbitPage { ctl: root } }, Component { AboutPage { ctl: root } }
    ]

    FocusScope {
        id: focusItem
        anchors.fill: parent
        readonly property real fit: Theme.menuScale("settings") * Math.min(1, (height - 72) / 690, (width - 250) / 1080)      // on a small screen the card shrinks with it
        readonly property real cardEnd: height / 2 + card.height * fit / 2
        Keys.onPressed: function(e) {
            var enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter, esc = e.key === Qt.Key_Escape, down = e.key === Qt.Key_Down, up = e.key === Qt.Key_Up
            var side = e.key === Qt.Key_Right ? 1 : e.key === Qt.Key_Left ? -1 : 0, tab = e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab
            e.accepted = true
            if (root.editingLine >= 0) {                       // a new combination for a shortcut: every key belongs to it
                if (esc) root.cancelEdit(); else if (enter) root.confirmEdit(); else root.captureKey(e)
                return
            }
            if (root.addCapturing) { if (esc || enter) { root.addCapturing = false; root.exitCapture() } else root.captureKey(e); return }
            if (side && (e.modifiers & Qt.ControlModifier)) { CarouselManager.navigate(side); return }
            if (root.question) { if (enter || esc) root.answer(enter); return }
            if (root.onTrial && !root.typing && (enter || esc)) { if (HyprOptions.trying) { if (enter) HyprOptions.keep(); else HyprOptions.back() } else root.screens.answer(enter); return }
            if (esc) { root.close(); return }
            if (tocSearch.activeFocus) {
                if (down || up) { if (root.searching) root.showHit(Math.max(0, Math.min(root.hits.length - 1, root.hitAt + (down ? 1 : -1)))); else root.stepChapter(down ? 1 : -1) }
                else if (enter && root.searching) root.showHit(root.hitAt, true)
                else if (tab || enter) root.intoPage()
                else e.accepted = false
                return
            }
            if (root.typing) {
                if (!down && !up && !tab) { e.accepted = false; return }
                var field = focusItem.Window.activeFocusItem.parent; root.inPage = true
                if (field.stop) root.setMark(field)          // from the field that has the keys, also when the mouse went there
                root.goLine(up || e.key === Qt.Key_Backtab ? -1 : 1)
                if (tab && root.mark && root.mark.input) root.mark.press()          // Tab: from field to field, as in every form
                return
            }
            if (e.key === Qt.Key_Slash && root.shown === root.keysPage) { root.sheet().searchField.forceActiveFocus(); return }
            if (e.key === Qt.Key_PageDown || e.key === Qt.Key_PageUp) { root.roll(root.rollGoal + (e.key === Qt.Key_PageDown ? 1 : -1) * (rFlick.height - 60)); return }
            if (!root.inPage) {
                if (down || up) root.stepChapter(down ? 1 : -1)
                else if (e.key === Qt.Key_Home || e.key === Qt.Key_End) root.cat = e.key === Qt.Key_Home ? 0 : root.ids.length - 1
                else if (enter || tab || side > 0) root.intoPage()
                else root.typeOn(e)
                return
            }
            if (!root.byKeys && root.mark && (down || up || side || enter)) { root.setMark(root.mark); if (!side && !enter) return }       // shown again where it was
            if (down || up) root.goLine(down ? 1 : -1)
            else if (e.key === Qt.Key_Home || e.key === Qt.Key_End) { root.setMark(null); root.goLine(e.key === Qt.Key_Home ? 1 : -1) }
            else if (tab) root.toList()
            else if (!root.mark) { if (side < 0) root.toList(); else root.typeOn(e) }
            else if (side && root.mark.nudge) root.mark.nudge(side)
            else if (side) { if (!root.goSide(side) && side < 0) root.toList() }
            else if (enter || e.key === Qt.Key_Space) root.pressMark()
            else if (e.key === Qt.Key_Backspace) root.undoMark()
            else if (e.key === Qt.Key_Delete) { if (root.mark.erase) root.mark.erase() }
            else root.typeOn(e)
        }
        Item { id: rest; focus: true }           // has the keys while no field wants them: a FocusScope hands them back to the field that had them
        // the frame of the keys goes when the hand is back on the mouse
        HoverHandler { property point last; onPointChanged: { var p = point.scenePosition; if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) < 3) return; last = p; root.byKeys = false } }

        MouseArea { anchors.fill: parent; onClicked: root.close() }

        // ── the window ─────────────────────────────────────────────────
        Sheet {
            id: card
            shown: root.up
            anchors.centerIn: parent
            width: 1080; height: 690; radius: 12   // 690: absorbs the TOC search row; chapter list + footer keep clear air
            scale: focusItem.fit; zoom: focusItem.fit
            openMs: CarouselManager.styled ? CarouselManager.styleDur * 0.64 : Math.round(Motion.summonDur * 1.6)
            closeMs: CarouselManager.styled ? CarouselManager.styleDur * 0.32 : Math.round(Motion.eclipseDur * 1.6)
            plate: Theme.tint(Theme.ink, 0.95)
            Rectangle { anchors.fill: parent; anchors.margins: 5; radius: 8; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.51); border.width: 1; visible: !Ornaments.engraved && Config.menuScene === "nebula" }   // the engraved frame draws its own inner rule

            // (no card header: the spine names the codex, each page has its own title plate)

            // the spine's edge — an engraved gold rule; its diamond breathes (the codex's idle life)
            Rectangle { id: spineRule
                        anchors { top: parent.top; bottom: parent.bottom; topMargin: 30; bottomMargin: 20 }
                        x: leftPage.x + leftPage.width + 14
                        width: 1; color: Theme.tint(Theme.gold, 0.55) }
            Rectangle {
                anchors { horizontalCenter: spineRule.horizontalCenter; top: parent.top; topMargin: 30 }
                width: 8; height: 8; radius: 4; color: Theme.gold
                rotation: 45; scale: 1 + 0.35 * breath.wave
                SlowPhase { id: breath; period: 5200; running: root.visible }
            }

            // ── LEFT PAGE — the chapters, or what was found ──
            Item {
                id: leftPage
                anchors { left: parent.left; leftMargin: 30; top: parent.top; topMargin: 32; bottom: parent.bottom; bottomMargin: 24 }
                width: Math.max(220, Math.min(268, Theme.cfs(178)))
                Text { id: lTitle; text: Config.t("control.headerTitle")
                       font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(20); color: Theme.gold; leftPadding: 8
                       width: parent.width; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14 }
                Rectangle { id: seek
                    anchors { top: lTitle.bottom; topMargin: 14; left: parent.left; right: parent.right }
                    height: 30; radius: Theme.radiusSm; color: Theme.tint(Theme.indigo, 0.55); border.color: tocSearch.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                    Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } text: "⌕"; color: Theme.tint(Theme.moonstone, 0.55); font.pixelSize: 14 }
                    TextInput {
                        id: tocSearch
                        anchors { fill: parent; leftMargin: 28; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 80
                        color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                        onTextChanged: root.query = text
                        onActiveFocusChanged: if (activeFocus) { root.inPage = false; root.setMark(null) }
                        Keys.onRightPressed: function(e) { e.accepted = text === ""; if (e.accepted) root.intoPage() }
                        Keys.onEscapePressed: function(e) { e.accepted = text !== ""; text = ""; if (e.accepted) rest.forceActiveFocus() }   // the first Esc ends the search, the next one closes
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !tocSearch.text
                               text: Config.t("control.tocSearch"); elide: Text.ElideRight; color: Theme.tint(Theme.moonstone, 0.4); font: tocSearch.font }
                    }
                }
                Flickable {
                    id: tocView
                    anchors { top: seek.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom }
                    contentHeight: root.searching ? found.height : toc.height; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: contentHeight > height
                    // the chapters go before what was found comes, and the other way round
                    Item {
                        id: toc
                        width: tocView.width; height: root.ids.length * 33 - 2; opacity: root.searching ? 0 : 1; visible: opacity > 0.01
                        Behavior on opacity { enabled: Motion.on; SequentialAnimation { PauseAnimation { duration: root.searching ? 0 : Theme.durFast * 0.6 } NumberAnimation { duration: Theme.durFast * 0.8 } } }
                        Rectangle { y: root.cat * 33; width: parent.width; height: 31; radius: 2
                            Behavior on y { enabled: Motion.on && root.visible; NumberAnimation { duration: Theme.durFast * 1.2; easing.type: Easing.OutCubic } }
                            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.tint(Theme.gold, root.inPage && root.byKeys ? 0.08 : 0.16) } GradientStop { position: 1; color: "transparent" } }
                            Rectangle { width: 2; height: parent.height; color: Theme.gold } }
                        Repeater {
                            model: root.ids.length
                            Rectangle { id: chap
                                required property int index
                                readonly property bool sel: root.cat === index
                                y: index * 33; width: toc.width; height: 31; radius: 2
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.tint(Theme.gold, over.containsMouse && !chap.sel ? 0.06 : 0) } GradientStop { position: 1; color: "transparent" } }
                                Text { textFormat: Text.PlainText; id: sigil
                                       x: 12; width: 18; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter
                                       text: root.sigils[chap.index]; font.pixelSize: 15; color: chap.sel ? Theme.gold : Theme.tint(Theme.gold, 0.55)
                                       // the active chapter's sigil breathes with it
                                       property real lively: chap.sel ? 1 : 0
                                       Behavior on lively { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
                                       scale: 1 + 0.22 * breath.wave * lively }
                                Text { textFormat: Text.PlainText; anchors { left: parent.left; leftMargin: 40; right: parent.right; verticalCenter: parent.verticalCenter }
                                       text: root.chapters[chap.index].name; elide: Text.ElideRight
                                       color: chap.sel ? Theme.gold : over.containsMouse ? Theme.moonstone : Theme.tint(Theme.moonstone, 0.72)
                                       font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13); font.weight: chap.sel ? Font.Medium : Font.Normal }
                                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.toList(); root.cat = chap.index } }
                            }
                        }
                    }
                    Column {
                        id: found
                        width: tocView.width; opacity: root.searching ? 1 : 0; visible: opacity > 0.01
                        Behavior on opacity { enabled: Motion.on; SequentialAnimation { PauseAnimation { duration: root.searching ? Theme.durFast * 0.6 : 0 } NumberAnimation { duration: Theme.durFast * 0.8 } } }
                        Repeater {
                            model: root.hits
                            Rectangle {
                                id: hit
                                required property var modelData
                                required property int index
                                readonly property bool sel: root.hitAt === index
                                width: found.width; height: said.height + 10; radius: 2
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.tint(Theme.gold, hit.sel ? 0.16 : near.containsMouse ? 0.06 : 0) } GradientStop { position: 1; color: "transparent" } }
                                Rectangle { width: 2; height: parent.height; color: Theme.gold; visible: hit.sel }
                                Column { id: said
                                    anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                    Text { textFormat: Text.PlainText; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: hit.modelData.name
                                           color: hit.sel ? Theme.gold : Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                                    Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: root.sigils[hit.modelData.cat] + "  " + (hit.modelData.key ? root.chapters[hit.modelData.cat].name + (hit.modelData.under ? " · " + hit.modelData.under : "") : Config.t("control.wholeChapter"))
                                           color: Theme.tint(Theme.gold, 0.6); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                                }
                                MouseArea { id: near; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.showHit(hit.index) }
                            }
                        }
                        Text { visible: root.searching && root.hits.length === 0; leftPadding: 12; topPadding: 4; width: parent.width; wrapMode: Text.WordWrap; text: Config.t("misc.noMatch")
                               color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                    }
                }
            }

            // ── RIGHT PAGE — chapter content ──
            Item {
                id: rightPage
                anchors { right: parent.right; rightMargin: 34; top: parent.top; topMargin: 32; bottom: parent.bottom; bottomMargin: 24; left: spineRule.right; leftMargin: 30 }
                // the page turns: the old one goes, the new one comes from the side one went to
                SequentialAnimation { id: turn
                    ParallelAnimation {
                        NumberAnimation { target: leaf; property: "opacity"; to: 0; duration: Theme.durFast * 0.65; easing.type: Easing.InOutSine }
                        NumberAnimation { target: foundGlow; property: "opacity"; to: 0; duration: Theme.durFast * 0.65; easing.type: Easing.InOutSine }
                    }
                    ScriptAction { script: { root.turned(); leafAt.y = 14 * root.way } }
                    ParallelAnimation {
                        NumberAnimation { target: leaf; property: "opacity"; to: 1; duration: Theme.durFast * 1.3; easing.type: Easing.OutCubic }
                        NumberAnimation { target: leafAt; property: "y"; to: 0; duration: Theme.durFast * 1.3; easing.type: Easing.OutCubic }
                    }
                }
                ParallelAnimation { id: settle
                    NumberAnimation { target: leaf; property: "opacity"; to: 1; duration: Theme.durFast; easing.type: Easing.OutCubic }
                    NumberAnimation { target: leafAt; property: "y"; to: 0; duration: Theme.durFast; easing.type: Easing.OutCubic }
                    NumberAnimation { target: foundGlow; property: "opacity"; to: 0; duration: Theme.durFast }
                }
                Item { id: rTitle
                    width: parent.width; height: plateText.height + rSub.height + 4; opacity: leaf.opacity
                    Text { textFormat: Text.PlainText; id: plateText; anchors.horizontalCenter: parent.horizontalCenter
                           text: root.chapters[root.shown].name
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
                    Text { textFormat: Text.PlainText; id: rSub; anchors { top: plateText.bottom; topMargin: 2; horizontalCenter: parent.horizontalCenter }
                           text: root.subFor(root.shown); color: Theme.tint(Theme.moonstone, 0.55); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                }

                Flickable {
                    id: rFlick
                    anchors { top: rTitle.bottom; topMargin: 16; left: parent.left; leftMargin: -8; right: parent.right; rightMargin: -8; bottom: parent.bottom }      // 8 px of air on both sides of the page
                    contentHeight: pages.height; clip: true; boundsBehavior: Flickable.StopAtBounds
                    onMovementStarted: rollAnim.stop()
                    // the wheel glides to where it leads, a touchpad is followed as it moves (distance: Mouse and keyboard)
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(ev) {
                            var d = ev.angleDelta.y * Config.uiScrollSpeed; rFlick.cancelFlick()
                            if (Math.abs(ev.angleDelta.y) >= 60) root.roll(root.rollGoal - d); else { rollAnim.stop(); rFlick.contentY = root.within(rFlick.contentY - d) }
                        }
                    }
                    NumberAnimation { id: rollAnim; target: rFlick; property: "contentY"; duration: Theme.durFast; easing.type: Easing.OutCubic }
                    Item {
                        id: pages; x: 8; width: parent.width - 16; height: leaf.height + (back.visible ? back.height + 22 : 0) + 8
                        onHeightChanged: { foundGlow.follow(false); here.follow(false); if (!rollAnim.running && rFlick.contentY > root.within(rFlick.contentY)) rFlick.contentY = root.within(rFlick.contentY) }
                        // marks the setting a search led to, then fades
                        Rectangle {
                            id: foundGlow
                            property Item it: null
                            property real goal: 0
                            property bool glide: false
                            // also when rows come in above it a moment later (the screens and their brightness)
                            function follow(first) {
                                if (!it || !foundAnim.running) return
                                var was = goal, up = root.airOver(it)
                                glide = first && opacity > 0.5; goal = root.seat(it).y - up; y = goal; height = it.height + up + 2
                                if (first) root.roll(goal - rFlick.height * 0.3); else if (goal !== was) root.roll(root.rollGoal + goal - was)
                            }
                            x: -7; width: parent.width + 14; radius: Theme.radiusSm; opacity: 0; visible: opacity > 0.01
                            transform: Translate { y: leafAt.y }
                            Behavior on y { enabled: Motion.on && foundGlow.glide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                            Behavior on height { enabled: Motion.on && foundGlow.glide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                            color: Theme.tint(Theme.gold, 0.14); border.color: Theme.tint(Theme.gold, 0.55); border.width: 1
                            SequentialAnimation {
                                id: foundAnim
                                NumberAnimation { target: foundGlow; property: "opacity"; to: 1; duration: Motion.on ? Theme.durFast : 0; easing.type: Easing.OutCubic }
                                PauseAnimation { duration: 1400 }
                                NumberAnimation { target: foundGlow; property: "opacity"; to: 0; duration: Motion.pace(700); easing.type: Easing.InOutSine }
                            }
                        }
                        // the frame of the keys: glides from stop to stop
                        Rectangle {
                            id: here
                            property real goalY: 0
                            property real goalH: 0
                            property bool glide: false
                            readonly property bool on: root.inPage && root.byKeys && !!root.mark && root.mark.visible
                            function follow(gliding) {
                                var m = root.mark; if (!m) return
                                var at = root.seat(m), wide = m.width > pages.width * 0.9, a = wide ? 7 : 4, up = wide ? root.airOver(m) : a
                                glide = gliding && opacity > 0.5; goalY = at.y; goalH = m.height; x = at.x - a; y = at.y - up; width = m.width + 2 * a; height = m.height + up + (wide ? 2 : a)
                            }
                            transform: Translate { y: leafAt.y }
                            radius: Theme.radiusSm; color: Theme.tint(Theme.gold, 0.06); border.color: Theme.tint(Theme.gold, 0.75); border.width: 1; opacity: on ? 1 : 0; visible: opacity > 0.01
                            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                            Behavior on x { enabled: Motion.on && here.glide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                            Behavior on y { enabled: Motion.on && here.glide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                            Behavior on width { enabled: Motion.on && here.glide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                            Behavior on height { enabled: Motion.on && here.glide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                        }
                        Item {
                            id: leaf
                            width: parent.width; height: { var l = leaves.count > root.shown ? leaves.itemAt(root.shown) : null; return l ? l.height : 0 }
                            transform: Translate { id: leafAt }
                            Repeater {
                                id: leaves
                                model: root.ids.length
                                Loader {
                                    required property int index
                                    readonly property bool now: index === root.shown
                                    readonly property bool wanted: now && root.visible
                                    property bool used: false
                                    onWantedChanged: if (wanted) used = true
                                    active: used; visible: now; width: leaf.width; sourceComponent: root.sheets[index]
                                }
                            }
                            SelButton { id: back; y: leaf.height + 22; quiet: true; tint: Theme.rose; label: Config.t("control.pageReset"); onAct: root.resetPage()
                                        visible: ["Shortcuts", "Orbit", "About"].indexOf(root.ids[root.shown]) < 0 }
                        }
                    }
                }

                // ── a question, or a Hyprland setting that is being tried: it goes back by itself unless kept ──
                Rectangle {
                    id: foot
                    anchors { horizontalCenter: rFlick.horizontalCenter; bottom: rFlick.bottom; bottomMargin: 6 }
                    readonly property bool trying: !root.question && HyprOptions.trying
                    readonly property bool up: root.question !== null || HyprOptions.trying || HyprOptions.note !== ""
                    visible: opacity > 0.01; opacity: up ? 1 : 0; z: 5
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                    width: does.width + 28; height: does.height + 16; radius: Theme.radiusCard; color: Theme.panelFill; border.color: Theme.tint(root.question ? Theme.rose : Theme.gold, 0.6); border.width: 1
                    MouseArea { anchors.fill: parent }
                    property string words: ""                    // kept while it fades
                    readonly property string now: root.question ? root.question.text : HyprOptions.trying ? Config.t("control.trying") : HyprOptions.note
                    onNowChanged: if (now) words = now
                    Row { id: does; anchors.centerIn: parent; spacing: 10
                        Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, rFlick.width - yes.width - no.width - 80); wrapMode: Text.WordWrap; text: foot.words
                               color: root.question || HyprOptions.trying || HyprOptions.saved ? Theme.moonstone : Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                        SelButton { id: yes; visible: root.question !== null || HyprOptions.trying; anchors.verticalCenter: parent.verticalCenter; on: true; size: 28; tint: root.question ? Theme.rose : Theme.gold
                                    label: root.question ? Config.t("control.yes") : Config.t("screens.keep").replace("%1", HyprOptions.secs); onAct: if (root.question) root.answer(true); else HyprOptions.keep() }
                        SelButton { id: no; visible: yes.visible; anchors.verticalCenter: parent.verticalCenter; size: 28; label: root.question ? Config.t("control.cancel") : Config.t("screens.back"); onAct: if (root.question) root.answer(false); else HyprOptions.back() }
                    }
                    Timer { interval: 3500; running: !HyprOptions.trying && HyprOptions.note !== ""; onTriggered: HyprOptions.note = "" }
                }

                // ── scroll affordance — long chapters (Surfaces…) continue below the
                // fold; the gutter bar + bottom fade make that visible. Sits in the
                // 30 px right margin so it never overlaps the flush-right toggles.
                Item {
                    id: scrollRail
                    anchors { top: rFlick.top; bottom: rFlick.bottom; right: rFlick.right; rightMargin: -4 }
                    width: 3
                    visible: rFlick.contentHeight > rFlick.height
                    opacity: rFlick.moving || rollAnim.running || railDrag.pressed ? 0.95 : 0.4
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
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
                            rollAnim.stop(); rFlick.contentY = f * (rFlick.contentHeight - rFlick.height)
                        }
                        onPressed: function(e) { steer(e.y) }
                        onPositionChanged: function(e) { if (pressed) steer(e.y) }
                    }
                }
                Rectangle {
                    anchors { left: rFlick.left; right: rFlick.right; top: rFlick.top }
                    height: 22
                    enabled: false
                    opacity: rFlick.contentY > 2 ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.tint(Theme.ink, 0.95) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
                Rectangle {
                    anchors { left: rFlick.left; right: rFlick.right; bottom: rFlick.bottom }
                    height: 28
                    enabled: false
                    visible: rFlick.contentHeight > rFlick.height
                    opacity: rFlick.atYEnd ? 0 : 1
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: Theme.tint(Theme.ink, 0.95) }
                    }
                }
            }
        }

        // toast (e.g. "Shortcut updated")
        Rectangle {
            property string words: ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: focusItem.cardEnd - height - 16
            opacity: root.toast ? 1 : 0; visible: opacity > 0.01
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
            width: toastText.implicitWidth + 34; height: Math.max(34, toastText.height + 14); radius: height / 2
            color: Theme.tint(Theme.ink, 0.97); border.color: Theme.accent; border.width: 1
            Text { textFormat: Text.PlainText; id: toastText; anchors.centerIn: parent; property string kept: ""; text: root.toast || kept; onTextChanged: if (root.toast) kept = root.toast; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
        }

        // the keys that count now
        HintLine {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.min(parent.height - height - 8, focusItem.cardEnd + 16)
            opacity: Math.max(0, root.prog * 2.5 - 1.5)            // it stands on the lake: last to come, first to go
            text: Config.t(root.editingLine >= 0 || root.addCapturing ? "control.footerCapture" : root.question ? "control.footerQuestion" : root.onTrial && !root.typing ? "control.footerTrying"
                         : tocSearch.activeFocus && root.searching ? "control.footerSearch" : root.typing && !tocSearch.activeFocus ? "control.footerTyping"
                         : root.inPage ? (root.shown === root.keysPage ? "control.footerShortcuts" : "control.footerPage") : "control.footerDefault")
        }
    }
}
