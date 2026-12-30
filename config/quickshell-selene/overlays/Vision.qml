import "."
import ".."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "../paint-logic.js" as Paint

// Vision (Super+G): choose the colours of the whole shell, change them, make new ones. On the painted lake every set of
// colours is one whole night (VisionNight.qml); with the earlier scene it is the row of gem cards below.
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
    property bool gave: false                // made room for another window: its cards go at once
    readonly property bool painted: Config.menuScene !== "nebula"
    function openVision() {
        if (shown && !leaving && (painted || view === 1)) return focusKeys()      // it is there already, perhaps with colours half changed
        closeAnim.stop(); ptr.reset(); gave = false; leaving = false; taken = false; flareAnim.stop(); flare = 0; eclipseGlow = 0
        ModalState.requestOpen("vision"); view = 0; delArm = -1; sel = activeIdx(); shown = true
        if (painted) { patience.restart(); setOut() } else { sail.stop(); openAnim.restart() }
        focusItem.forceActiveFocus()
    }
    function close() {
        if (!shown || leaving || closeAnim.running) return
        openAnim.stop(); if (view === 1) cancelDraft(); ModalState.released("vision")
        if (painted) { leaving = true; goTo(0, gave ? 420 : 1300) } else closeAnim.restart()
    }
    function focusKeys() { focusItem.forceActiveFocus() }

    // ── on the lake: the scene spreads out from the moon and goes back into it ──
    property bool leaving: false
    readonly property bool lakeReady: !!(lakeBox.item && lakeBox.item.ready)
    onLakeReadyChanged: setOut()
    function setOut() { if (painted && shown && !leaving && (lakeReady || !patience.running)) goTo(1, 1500) }
    Timer { id: patience; interval: 1500; onTriggered: root.setOut() }      // whatever happens to its pictures, it opens
    NumberAnimation { id: sail; target: root; property: "prog"; easing.type: Easing.InOutSine; onFinished: if (root.leaving) { root.leaving = false; root.shown = false } }
    function goTo(goal, ms) { sail.stop(); sail.to = goal; sail.duration = Motion.on ? Math.max(1, Math.round(ms * Math.abs(goal - prog))) : 1; sail.start() }
    Binding { target: Painted; property: "over"; value: root.painted && root.shown && root.prog >= 1 && root.screen ? root.screen.name : "" }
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

    // grid↔editor flip clock (directional slide+fade on both containers)
    property real viewFlipP: 1
    onViewChanged: if (Motion.on && shown) viewFlip.restart()
    NumberAnimation { id: viewFlip; target: root; property: "viewFlipP"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }

    // disc-family choreography: summon settle on open, eclipse collapse + gold
    // ring flash on close (replaces the old plain scale-fade)
    property real prog: 0
    property real eclipseGlow: 0
    NumberAnimation { id: openAnim; target: root; property: "prog"; from: 0; to: 1; duration: Motion.summonDur; easing.type: Easing.OutCubic }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        ScriptAction { script: root.shown = false }
    }

    property int sel: 0
    property int delArm: -1                  // card index armed for delete (second ✕ confirms)
    readonly property var pals: (Config.palettes || []).filter(function(p) { return !!p && !!p.name })
    onPalsChanged: if (sel >= pals.length) sel = pals.length - 1
    // the palette in use: by its name, else the one with the very same colours; -1: they are in no palette
    readonly property int inUse: {
        for (var i = 0; i < pals.length; i++) if (pals[i].name === Config.activePalette) return i
        for (var j = 0; j < pals.length; j++) if (Paint.same(pals[j].tokens, Config.paletteTokens)) return j
        return -1
    }
    function activeIdx() { return painted ? inUse : Math.max(0, inUse) }
    function applyPalette(p) { Config.applyPalette(p) }

    // ── editor state ────────────────────────────────────────────────────────
    property int view: 0                     // 0 = gem grid · 1 = editor
    property var draft: null                 // { name, mode:"theme", accent, tokens }
    property var _snapshot: null             // pre-edit Config state for cancel-restore
    property string editToken: "accent"
    readonly property var tokenKeys: ["void","midnight","indigo","nebula","astral","magenta","crystal",
        "cyan","starlight","gold","deepgold","moonstone","rose","teal","aurora"]
    function hexValid(s) { return /^#[0-9a-fA-F]{6}$/.test(s) }

    property string _old: ""                 // the name of the palette being changed; "" a new one
    signal draftOpened(bool fresh)
    function _enterEditor(d) {
        _snapshot = ({ accent: "" + Config.accent, tokens: Config.paletteTokens, active: Config.activePalette })
        draft = d; editToken = "accent"; view = 1
        nameInput.text = d.name || ""
        syncHsv(); previewDraft(); draftOpened(!d.name)
    }
    // a new one begins with the colours one is looking at (with the gem cards: those in use)
    function startNew() {
        if (taken || parting) return
        var p = painted && pals[sel] ? pals[sel] : { accent: "" + Config.accent, tokens: Config.paletteTokens }
        _old = ""; _enterEditor({ name: "", mode: "theme", accent: p.accent || ("" + Config.accent), tokens: Paint.full(p.tokens) })
    }
    function startEdit(p) { if (!p || taken || parting) return; _old = p.name || ""; _enterEditor({ name: p.name || "", mode: "theme", accent: p.accent || ("" + Config.accent), tokens: Paint.full(p.tokens) }) }
    function startDuplicate(p) { if (!p) return; startEdit(p); _old = ""; var d = draft; d.name = (p.name || "") + Config.t("vision.copySuffix"); draft = d; nameInput.text = d.name }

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
        if (painted) Sounds.play("saved")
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

    Loader { id: lakeBox; anchors.fill: parent; active: root.painted && (root.shown || keep.on); sourceComponent: Component { VisionNight { host: root } } }

    // ── the row of gem cards (earlier scene) ──
    // scrim — click away to close
    Rectangle {
        anchors.fill: parent; visible: !root.painted
        color: Theme.tint(Theme.void_, 0.5)
        opacity: root.prog
        MouseArea { anchors.fill: parent; onClicked: if (root.view === 0) root.close() }      // a click beside a slider must not throw the new palette away
    }

    Item {
        id: focusItem
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(e) {
            if (root.leaving) return
            if (root.view === 1) {           // editor: Esc cancels, Enter (outside fields) saves
                if (root.painted && lakeBox.item && lakeBox.item.key(e)) { e.accepted = true; return }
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
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (root.painted) root.take(); else if (root.pals[root.sel]) root.applyPalette(root.pals[root.sel]) }
            else on = false
            if (on) e.accepted = true
        }

        // eclipse flash — gold ring riding the collapse (close only)
        EclipseFlash {
            anchors.centerIn: parent; visible: !root.painted
            width: 720; height: 720; rim: 700
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
        }
        Column {
            visible: !root.gave && !root.painted
            anchors.centerIn: parent
            spacing: 20
            scale: (0.94 + 0.06 * root.prog) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
            opacity: root.prog

            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.view === 1 ? ((root.draft && root.draft.name) ? root.draft.name : Config.t("vision.new")) : Config.t("vision.title")
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight
            }

            // ════════ gem grid (view 0) ════════
            Row {
                visible: root.view === 0
                // directional flip: the grid returns from the left, the editor
                // arrives from the right (deeper into the codex)
                opacity: root.viewFlipP
                transform: Translate { x: -14 * (1 - root.viewFlipP) }
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 16
                Repeater {
                    model: root.pals
                    delegate: Rectangle {
                        id: card
                        readonly property var pal: modelData
                        readonly property bool active: Config.activePalette === pal.name
                        readonly property bool focused: root.sel === index
                        width: 136; height: 176 + Theme.cfs(10); radius: Theme.radius
                        color: Theme.tint(Theme.midnight, 0.62)
                        border.color: focused ? Theme.accent : (active ? Theme.gold : Theme.panelBorder)
                        border.width: focused ? 2 : 1
                        // breathing bloom on the focused card (was a flat border only)
                        GlowBloom { anchors.fill: parent; active: card.focused && Motion.on; tint: Theme.accent; pad: 9; z: -1 }
                        // gem spin-in: each palette card tumbles upright on its beat
                        Cascade { id: vCas; index: index; progress: root.prog; beat: 0.08 }
                        opacity: vCas.p
                        rotation: (1 - vCas.p) * (index % 2 ? 14 : -14)
                        scale: (focused ? 1.06 : 1.0) * (0.8 + 0.2 * vCas.p)
                        Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            function chosen(x, y) { if (!ptr.moved(this, x, y)) return; root.sel = index; if (root.delArm !== index) root.delArm = -1 }
                            onEntered: chosen(mouseX, mouseY)
                            onPositionChanged: function(e) { chosen(e.x, e.y) }
                            onClicked: root.applyPalette(card.pal)
                        }

                        // hover toolbar — edit ✎ · duplicate ⧉ · delete ✕ (two clicks)
                        Row {
                            anchors { top: parent.top; right: parent.right; topMargin: 6; rightMargin: 8 }
                            spacing: 7
                            visible: card.focused
                            z: 5
                            component ToolGlyph: Text { textFormat: Text.PlainText
                                property color tint: Theme.starlight
                                signal triggered()
                                font.pixelSize: Theme.textMD
                                color: tgh.hovered ? Theme.moonstone : tint
                                HoverHandler { id: tgh }
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: parent.triggered() }
                            }
                            ToolGlyph { text: "✎"; onTriggered: root.startEdit(card.pal) }
                            ToolGlyph { text: "⧉"; onTriggered: root.startDuplicate(card.pal) }
                            ToolGlyph {
                                text: root.delArm === index ? Config.t("vision.deleteConfirm") : "✕"
                                tint: root.delArm === index ? Theme.rose : Theme.starlight
                                font.weight: root.delArm === index ? Font.Bold : Font.Normal
                                onTriggered: { if (root.delArm === index) { Config.deletePaletteEntry(card.pal.name); root.delArm = -1 } else root.delArm = index }
                            }
                        }

                        Column {
                            anchors.centerIn: parent; spacing: 9
                            // vision gem — baked faceted moon-crystal; the palette's
                            // accent stays procedural (halo behind + core glow on top)
                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 88; height: 88
                                property color ac: card.pal.accent
                                Rectangle {
                                    anchors.centerIn: parent; width: 82; height: 82; radius: 41
                                    color: Qt.rgba(parent.ac.r, parent.ac.g, parent.ac.b, 0.26)
                                }
                                Rectangle {
                                    anchors.centerIn: parent; width: 60; height: 60; radius: 30
                                    color: Qt.rgba(parent.ac.r, parent.ac.g, parent.ac.b, 0.14)
                                }
                                Image {
                                    anchors.fill: parent
                                    source: Config.assetUrl("ui/vision-gem.png")
                                    sourceSize: Qt.size(width, height)
                                    smooth: true; asynchronous: true
                                }
                                Rectangle {   // accent heart glowing through the table
                                    anchors.centerIn: parent; width: 20; height: 20; radius: 10
                                    color: Qt.rgba(parent.ac.r, parent.ac.g, parent.ac.b, 0.38)
                                }
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                                Repeater {
                                    model: (card.pal.swatches || []).slice(0, 5)
                                    delegate: Rectangle { width: 13; height: 13; radius: 6.5; color: modelData; border.color: Qt.rgba(1,1,1,0.12); border.width: 1 }
                                }
                            }
                            Text { textFormat: Text.PlainText
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: card.pal.name
                                color: card.active ? Theme.gold : Theme.moonstone
                                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); font.weight: card.active ? Font.Bold : Font.Medium
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                opacity: card.active ? 1 : 0     // keeps its line, so every gem sits at one height
                                text: Config.t("vision.active")
                                color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 1
                            }
                        }
                    }
                }

                // "+" card — start a new palette from the current theme
                Rectangle {
                    width: 136; height: 176 + Theme.cfs(10); radius: Theme.radius
                    color: "transparent"
                    border.color: plusH.hovered ? Theme.accent : Theme.panelBorder; border.width: 1
                    HoverHandler { id: plusH }
                    Column {
                        anchors.centerIn: parent; spacing: 10
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "+"; color: plusH.hovered ? Theme.accent : Theme.starlight; font.pixelSize: 44; font.weight: Font.Light }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("vision.new"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.startNew() }
                }
            }

            // ════════ editor (view 1) ════════
            Column {
                visible: root.view === 1
                opacity: root.viewFlipP
                transform: Translate { x: 14 * (1 - root.viewFlipP) }
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14

                // name field
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    Text { text: Config.t("vision.nameLabel"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        width: 220; height: 30; radius: Theme.radiusSm
                        color: Theme.indigo; border.color: nameInput.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                        TextInput {
                            id: nameInput
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13)
                            selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                            onTextChanged: if (root.draft) root.draft.name = text
                        }
                    }
                }

                // wells — accent + the 15 theme tokens; click a well, then tune it below
                Flow {
                    width: 520
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Repeater {
                        model: ["accent"].concat(root.tokenKeys)
                        delegate: Column {
                            spacing: 2
                            Rectangle {
                                width: 56; height: 40; radius: Theme.radiusSm
                                color: root.draftColor(modelData)
                                border.color: root.editToken === modelData ? Theme.moonstone : Qt.rgba(1, 1, 1, 0.2)
                                border.width: root.editToken === modelData ? 2 : 1
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.editToken = modelData; root.syncHsv() } }
                            }
                            Text { textFormat: Text.PlainText
                                width: 56; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: root.editToken === modelData ? Theme.moonstone : Theme.textSecondary
                                font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                            }
                        }
                    }
                }

                // selected-well tuning: hex + HSV sliders (live preview on every change)
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 7

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10
                        Rectangle {
                            width: 30; height: 30; radius: 8; anchors.verticalCenter: parent.verticalCenter
                            color: root.draftColor(root.editToken)
                            border.color: Theme.moonstone; border.width: 1
                        }
                        Rectangle {
                            width: 130; height: 30; radius: 8; anchors.verticalCenter: parent.verticalCenter
                            color: Theme.indigo; border.color: hexEdit.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
                            TextInput {
                                id: hexEdit
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: TextInput.AlignVCenter
                                text: root.draftColor(root.editToken)
                                color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(13)
                                selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35); maximumLength: 7
                                onAccepted: if (root.hexValid(text)) { root.setDraftColor(root.editToken, text); root.syncHsv() }
                            }
                        }
                        Text { text: "↵"; color: root.hexValid(hexEdit.text) ? Theme.accent : Qt.rgba(1,1,1,0.3); font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                    }

                    component HsvSlider: Item {
                        id: hs
                        property string label: ""
                        property real value: 0
                        signal moved(real v)
                        width: 340; height: 24
                        Text { textFormat: Text.PlainText; text: hs.label; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter }
                        // a well-pick glides the star over; direct drags stay 1:1
                        StarSlider { anchors { left: parent.left; leftMargin: 92; right: parent.right; verticalCenter: parent.verticalCenter }
                                     tint: Theme.accent; glide: true; value: hs.value; onMoved: function(v) { hs.moved(v) } }
                    }
                    HsvSlider { label: Config.t("vision.hue"); value: root.eh; onMoved: function(v) { root.eh = v; root.setHsv() } }
                    HsvSlider { label: Config.t("vision.sat"); value: root.es; onMoved: function(v) { root.es = v; root.setHsv() } }
                    HsvSlider { label: Config.t("vision.val"); value: root.ev; onMoved: function(v) { root.ev = v; root.setHsv() } }
                }

                // save / cancel
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    SelButton { size: 26; on: true; label: Config.t("vision.save"); onAct: root.commitDraft() }
                    SelButton { size: 26; label: Config.t("vision.cancel"); onAct: root.cancelDraft() }
                }
            }

            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.view === 1 ? Config.t("vision.editorHint") : Config.t("vision.hint")
                color: Theme.tint(Theme.moonstone, 0.62); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 1
            }
        }
    }
}
