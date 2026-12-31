import "."
import ".."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "../paint-logic.js" as Paint

// Vision (Super+G): choose the colours of the whole shell, change them, make new ones. Every set of
// colours is one whole night (VisionNight.qml).
// While colours are being changed the draft goes UNSAVED into Config.accent/paletteTokens, so the whole shell follows live;
// saving writes it (Config.savePaletteEntry, which also runs apply-palette.sh), cancelling puts back what was there.
// Only taking or saving a palette changes anything for good: looking through them does not.
PanelWindow {
    id: root
    visible: shown
    property bool shown: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1  // over the bar too: else the veil cuts the bar's moon in half
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown && !leaving ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Region { id: nowhere }
    mask: leaving ? nowhere : null            // while the light goes back into the moon the desktop can be used again
    WlrLayershell.namespace: "selene:vision"

    IpcHandler {
        target: "vision"
        function toggle(): void { root.shown && !root.leaving ? root.close() : root.openVision() }
        function open(): void { root.openVision() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "vision" && root.shown) { root.gave = true; root.close() }
        }
    }
    PointerSense { id: ptr }
    readonly property alias pointer: ptr
    property bool gave: false                // made room for another window: the scene goes back faster
    function openVision() {
        if (shown && !leaving) return focusKeys()      // it is there already, perhaps with colours half changed
        ptr.reset(); gave = false; leaving = false; taken = false; flareAnim.stop(); flare = 0
        ModalState.requestOpen("vision"); view = 0; delArm = -1; sel = inUse; shown = true
        patience.restart(); setOut()
        focusItem.forceActiveFocus()
    }
    function close() {
        if (!shown || leaving) return
        if (view === 1) cancelDraft(); ModalState.released("vision")
        leaving = true; goTo(0, gave ? 420 : 1300)
    }
    function focusKeys() { focusItem.forceActiveFocus() }

    // ── the scene spreads out from the moon and goes back into it ──
    property bool leaving: false
    readonly property bool lakeReady: !!(lakeBox.item && lakeBox.item.ready)
    onLakeReadyChanged: setOut()
    function setOut() { if (shown && !leaving && (lakeReady || !patience.running)) goTo(1, 1500) }
    Timer { id: patience; interval: 1500; onTriggered: root.setOut() }      // whatever happens to its pictures, it opens
    NumberAnimation { id: sail; target: root; property: "prog"; easing.type: Easing.InOutSine; onFinished: if (root.leaving) { root.leaving = false; root.shown = false } }
    function goTo(goal, ms) { sail.stop(); sail.to = goal; sail.duration = Motion.on ? Math.max(1, Math.round(ms * Math.abs(goal - prog))) : 1; sail.start() }
    Binding { target: Painted; property: "over"; value: root.shown && root.prog >= 1 && root.screen ? root.screen.name : "" }
    Pause { id: keep; interval: 90000 }      // its pictures stay a while for the next look
    onShownChanged: if (shown) { keep.stop(); keep.on = true } else keep.begin()

    // ── taking the night that is looked at: its light flares up, then the window goes ──
    property bool taken: false
    property real flare: 0
    SequentialAnimation {
        id: flareAnim
        NumberAnimation { target: root; property: "flare"; to: 1; duration: Motion.pace(260); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "flare"; to: 0; duration: Motion.pace(520); easing.type: Easing.InOutSine }
    }
    Timer { id: done; interval: Motion.on ? 520 : 1; onTriggered: if (root.taken) root.close() }
    function take() { if (taken || leaving || parting || !pals[sel]) return; taken = true; delArm = -1; Sounds.play("saved"); if (Motion.on) flareAnim.restart(); applyPalette(pals[sel]); done.restart() }
    function step(d) { if (taken || parting || !pals.length) return; delArm = -1; sel = sel < 0 ? (d > 0 ? 0 : pals.length - 1) : (sel + d + pals.length) % pals.length }
    // deleting asks once; then its name and the lights on the water go, and the others come back without it
    property bool parting: false
    property real stir: 0
    function askDelete() { if (taken || parting || !pals[sel]) return; if (delArm !== sel) { delArm = sel; return } parting = true; forget.start() }
    function dropped() { var p = pals[sel]; delArm = -1; if (p) Config.deletePaletteEntry(p.name); parting = false }
    SequentialAnimation {
        id: forget
        NumberAnimation { target: root; property: "stir"; to: 1; duration: Motion.on ? 280 : 1; easing.type: Easing.InOutSine }
        ScriptAction { script: root.dropped() }
        NumberAnimation { target: root; property: "stir"; to: 0; duration: Motion.on ? 520 : 1; easing.type: Easing.InOutSine }
    }

    property real prog: 0             // how far the scene has spread: 0 gone, 1 all there

    property int sel: 0
    property int delArm: -1                  // palette armed for delete (a second Delete confirms)
    readonly property var pals: (Config.palettes || []).filter(function(p) { return !!p && !!p.name })
    onPalsChanged: if (sel >= pals.length) sel = pals.length - 1
    // the palette in use: by its name, else the one with the very same colours; -1: they are in no palette
    readonly property int inUse: {
        for (var i = 0; i < pals.length; i++) if (pals[i].name === Config.activePalette) return i
        for (var j = 0; j < pals.length; j++) if (Paint.same(pals[j].tokens, Config.paletteTokens)) return j
        return -1
    }
    function applyPalette(p) { Config.applyPalette(p) }

    // ── editor state ────────────────────────────────────────────────────────
    property int view: 0                     // 0 = looking through them · 1 = editor
    property var draft: null                 // { name, mode:"theme", accent, tokens }
    property var _snapshot: null             // pre-edit Config state for cancel-restore
    property string editToken: "accent"
    function hexValid(s) { return /^#[0-9a-fA-F]{6}$/.test(s) }

    property string _old: ""                 // the name of the palette being changed; "" a new one
    signal draftOpened(bool fresh)
    function _enterEditor(d) {
        _snapshot = ({ accent: "" + Config.accent, tokens: Config.paletteTokens, active: Config.activePalette })
        draft = d; editToken = "accent"; view = 1
        syncHsv(); previewDraft(); draftOpened(!d.name)
    }
    // a new one begins with the colours one is looking at
    function startNew() {
        if (taken || parting) return
        var p = pals[sel] ? pals[sel] : { accent: "" + Config.accent, tokens: Config.paletteTokens }
        _old = ""; _enterEditor({ name: "", mode: "theme", accent: p.accent || ("" + Config.accent), tokens: Paint.full(p.tokens) })
    }
    function startEdit(p) { if (!p || taken || parting) return; _old = p.name || ""; _enterEditor({ name: p.name || "", mode: "theme", accent: p.accent || ("" + Config.accent), tokens: Paint.full(p.tokens) }) }

    property var _seen: null                 // the last draft: its colours stay on the stars while they go
    onDraftChanged: if (draft) _seen = draft
    function draftColor(k) { var d = draft || _seen; return !d ? "#000000" : (k === "accent" ? d.accent : (d.tokens[k] || "#888888")) }
    function setDraftColor(k, col) {
        if (!draft) return
        var d = ({ name: draft.name, mode: "theme", accent: draft.accent, tokens: Object.assign({}, draft.tokens) })
        if (k === "accent") d.accent = col; else d.tokens[k] = col
        draft = d
        previewDraft()
    }
    function previewDraft() { if (!draft) return; Config.accent = draft.accent; Config.paletteTokens = draft.tokens }   // NO save → live crossfade only
    function commitDraft() {
        if (!draft) return
        var t = draft.tokens
        var name = Paint.free((draft.name || "").trim() || Config.t("vision.unnamed"), Config.palettes, _old)      // never takes the name of another one
        var p = ({ name: name, mode: "theme", accent: draft.accent, tokens: t,
                   swatches: [draft.accent, t.gold, t.crystal, t.cyan, t.magenta, t.rose, t.teal, t.aurora, t.starlight] })
        Sounds.play("saved")
        Config.savePaletteEntry(p, _old)
        draft = null; _snapshot = null; view = 0; focusKeys()
        for (var i = 0; i < pals.length; i++) if (pals[i].name === name) sel = i
    }
    function cancelDraft() {
        if (_snapshot && Config.activePalette !== _snapshot.active) {      // a wallpaper brought its own palette meanwhile: that one stays
            var p = (Config.palettes || []).find(function(x) { return x && x.name === Config.activePalette })
            if (p) Config.applyPalette(p); else Config.resetPalette()
        } else if (_snapshot) { Config.accent = _snapshot.accent; Config.paletteTokens = _snapshot.tokens; Config.save() }      // saved: something else may have written down the colours that were only tried
        draft = null; _snapshot = null; view = 0; focusKeys()
    }

    // HSV state for the selected well (0..1 each; hue also 0..1 — Qt.hsva takes 0..1)
    property real eh: 0
    property real es: 0
    property real ev: 0
    function syncHsv() {
        var c = Qt.color(draftColor(editToken))
        eh = Math.max(0, c.hsvHue); es = c.hsvSaturation; ev = c.hsvValue
    }
    function setHsv() { setDraftColor(editToken, "" + Qt.hsva(eh, es, ev, 1)) }

    Loader { id: lakeBox; anchors.fill: parent; active: root.shown || keep.on; sourceComponent: Component { VisionNight { host: root } } }

    Item {
        id: focusItem
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(e) {
            if (root.leaving) return
            if (root.view === 1) {           // editor: Esc cancels, Enter (outside fields) saves
                if (lakeBox.item && lakeBox.item.key(e)) { e.accepted = true; return }
                if (e.key === Qt.Key_Escape) { root.cancelDraft(); e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.commitDraft(); e.accepted = true }
                return
            }
            var on = true
            if (e.key === Qt.Key_Escape) { if (root.delArm >= 0) root.delArm = -1; else root.close() }
            else if (e.key === Qt.Key_N) root.startNew()
            else if (e.key === Qt.Key_Right) root.step(1)
            else if (e.key === Qt.Key_Left) root.step(-1)
            else if (e.key === Qt.Key_E) root.startEdit(root.pals[root.sel])
            else if (e.key === Qt.Key_Delete) root.askDelete()
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.take()
            else on = false
            if (on) e.accepted = true
        }
    }
}
