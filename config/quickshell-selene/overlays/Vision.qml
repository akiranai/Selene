import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Vision — palette picker + editor. A cosmic gem-grid of the registered palettes
// (Config.palettes); click, or ←/→ + ↵, to re-theme the WHOLE shell instantly.
// The editor view (✎ / ⧉ on a card, the dashed "+" card, or N/E) edits a draft
// with live preview: every well/slider change writes UNSAVED values into
// Config.accent/paletteTokens, so Theme's colour Behaviors crossfade the whole
// shell in real time. Enregistrer commits via Config.savePaletteEntry (which
// also cascades apply-palette.sh); Annuler restores the pre-edit snapshot.
// Toggled via the `vision` IPC. Esc closes (or cancels the editor first).
PanelWindow {
    id: root
    visible: shown
    property bool shown: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:vision"

    IpcHandler {
        target: "vision"
        function toggle(): void { root.shown ? root.close() : root.openVision() }
        function open(): void { root.openVision() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "vision" && root.shown) root.close()
        }
    }
    function openVision() { closeAnim.stop(); eclipseGlow = 0; ModalState.requestOpen("vision"); root.view = 0; root.delArm = -1; root.sel = root.activeIdx(); root.shown = true; openAnim.restart(); focusItem.forceActiveFocus() }
    function close()      { if (!shown || closeAnim.running) return; openAnim.stop(); if (view === 1) cancelDraft(); ModalState.released("vision"); closeAnim.restart() }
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
    function activeIdx() { var ps = Config.palettes || []; for (var i = 0; i < ps.length; i++) if (ps[i].name === Config.activePalette) return i; return 0 }
    function applyPalette(p) { Config.applyPalette(p) }

    // ── editor state ────────────────────────────────────────────────────────
    property int view: 0                     // 0 = gem grid · 1 = editor
    property var draft: null                 // { name, mode:"theme", accent, tokens }
    property var _snapshot: null             // pre-edit Config state for cancel-restore
    property string editToken: "accent"
    readonly property var tokenKeys: ["void","midnight","indigo","nebula","astral","magenta","crystal",
        "cyan","starlight","gold","deepgold","moonstone","rose","teal","aurora"]
    function hexValid(s) { return /^#[0-9a-fA-F]{6}$/.test(s) }

    function currentTokens() {               // snapshot the LIVE theme as a token map
        return ({ "void": "" + Theme.void_, midnight: "" + Theme.midnight, indigo: "" + Theme.indigo,
                  nebula: "" + Theme.nebula, astral: "" + Theme.astral, magenta: "" + Theme.magenta,
                  crystal: "" + Theme.crystal, cyan: "" + Theme.cyan, starlight: "" + Theme.starlight,
                  gold: "" + Theme.gold, deepgold: "" + Theme.deepgold, moonstone: "" + Theme.moonstone,
                  rose: "" + Theme.rose, teal: "" + Theme.teal, aurora: "" + Theme.aurora })
    }
    function _enterEditor(d) {
        _snapshot = ({ accent: "" + Config.accent, tokens: Config.paletteTokens, active: Config.activePalette })
        draft = d; editToken = "accent"; view = 1
        nameInput.text = d.name || ""
        syncHsv(); previewDraft()
    }
    function startNew()       { _enterEditor({ name: "", mode: "theme", accent: "" + Config.accent, tokens: currentTokens() }) }
    function startEdit(p) {
        if (!p) return
        var base = currentTokens()
        var t = (p.mode === "theme" && p.tokens) ? p.tokens : ({})
        for (var k in t) base[k] = t[k]      // fill accent-mode palettes from live theme
        _enterEditor({ name: p.name || "", mode: "theme", accent: p.accent || ("" + Config.accent), tokens: base })
    }
    function startDuplicate(p) { if (!p) return; startEdit(p); var d = draft; d.name = (p.name || "") + Config.t("vision.copySuffix"); draft = d; nameInput.text = d.name }

    function draftColor(k) { return !draft ? "#000000" : (k === "accent" ? draft.accent : (draft.tokens[k] || "#888888")) }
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
        var p = ({ name: (draft.name || "").trim() || Config.t("vision.unnamed"), mode: "theme", accent: draft.accent, tokens: t,
                   swatches: [draft.accent, t.gold, t.crystal, t.cyan, t.magenta, t.rose, t.teal, t.aurora, t.starlight] })
        Config.savePaletteEntry(p)
        draft = null; _snapshot = null; view = 0
    }
    function cancelDraft() {
        if (_snapshot) { Config.accent = _snapshot.accent; Config.paletteTokens = _snapshot.tokens }
        draft = null; _snapshot = null; view = 0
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

    // scrim — click away to close
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.024, 0.031, 0.094, 0.5)
        opacity: root.prog
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Item {
        id: focusItem
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(e) {
            if (root.view === 1) {           // editor: Esc cancels, Enter (outside fields) saves
                if (e.key === Qt.Key_Escape) { root.cancelDraft(); e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.commitDraft(); e.accepted = true }
                return
            }
            var ps = Config.palettes || []
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true; return }
            if (e.key === Qt.Key_N) { root.startNew(); e.accepted = true; return }
            if (ps.length === 0) return
            if (e.key === Qt.Key_Right) { root.sel = (root.sel + 1) % ps.length; root.delArm = -1; e.accepted = true }
            else if (e.key === Qt.Key_Left)  { root.sel = (root.sel - 1 + ps.length) % ps.length; root.delArm = -1; e.accepted = true }
            else if (e.key === Qt.Key_E)     { root.startEdit(ps[root.sel]); e.accepted = true }
            else if (e.key === Qt.Key_Delete) { if (root.delArm === root.sel) { Config.deletePaletteEntry(ps[root.sel].name); root.delArm = -1 } else root.delArm = root.sel; e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { root.applyPalette(ps[root.sel]); e.accepted = true }
        }

        // eclipse flash — gold ring riding the collapse (close only)
        EclipseFlash {
            anchors.centerIn: parent
            width: 720; height: 720; rim: 700
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
        }
        Column {
            anchors.centerIn: parent
            spacing: 20
            scale: (0.94 + 0.06 * root.prog) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
            opacity: root.prog

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.view === 1 ? ((root.draft && root.draft.name) ? root.draft.name : Config.t("vision.new")) : Config.t("vision.title")
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(28); font.weight: Theme.serifTitleWeight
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
                    model: Config.palettes
                    delegate: Rectangle {
                        id: card
                        readonly property var pal: modelData
                        readonly property bool active: Config.activePalette === pal.name
                        readonly property bool focused: root.sel === index
                        width: 136; height: 176; radius: 18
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
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onEntered: { root.sel = index; if (root.delArm !== index) root.delArm = -1 }
                            onClicked: root.applyPalette(card.pal)
                        }

                        // hover toolbar — edit ✎ · duplicate ⧉ · delete ✕ (two clicks)
                        Row {
                            anchors { top: parent.top; right: parent.right; topMargin: 6; rightMargin: 8 }
                            spacing: 7
                            visible: card.focused
                            z: 5
                            component ToolGlyph: Text {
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
                            anchors.centerIn: parent; spacing: 13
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
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: card.pal.name
                                color: card.active ? Theme.gold : Theme.moonstone
                                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); font.weight: card.active ? Font.Bold : Font.Medium
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: card.active
                                text: Config.t("vision.active")
                                color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 1
                            }
                        }
                    }
                }

                // "+" card — start a new palette from the current theme
                Rectangle {
                    width: 136; height: 176; radius: 18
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
                        width: 220; height: 30; radius: 8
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
                                width: 56; height: 40; radius: 8
                                color: root.draftColor(modelData)
                                border.color: root.editToken === modelData ? Theme.moonstone : Qt.rgba(1, 1, 1, 0.2)
                                border.width: root.editToken === modelData ? 2 : 1
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.editToken = modelData; root.syncHsv() } }
                            }
                            Text {
                                width: 56; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: root.editToken === modelData ? Theme.moonstone : Theme.textSecondary
                                font.family: Theme.fontMono; font.pixelSize: Theme.cfs(Theme.textXS)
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
                        Text { text: hs.label; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS); anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter }
                        // shown value trails the real one so a well-pick glides the
                        // fill/knob over instead of teleporting; direct drags stay 1:1
                        property real shown: value
                        Behavior on shown { enabled: Motion.on && !hsMa.pressed; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Rectangle {
                            id: htrack
                            anchors { left: parent.left; leftMargin: 92; right: parent.right; verticalCenter: parent.verticalCenter }
                            height: 5; radius: 2.5; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                            Rectangle { height: parent.height; radius: 2.5; width: parent.width * Math.max(0, Math.min(1, hs.shown)); color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.9) }
                            Rectangle { width: 13; height: 13; radius: 6.5; color: Theme.moonstone; border.color: Theme.accent; border.width: 2; y: (parent.height - height) / 2; x: parent.width * Math.max(0, Math.min(1, hs.shown)) - width / 2 }
                            MouseArea {
                                id: hsMa
                                anchors.fill: parent; anchors.margins: -8
                                function setFromX(mx) { hs.moved(Math.max(0, Math.min(1, mx / htrack.width))) }
                                onPressed: function(e) { setFromX(e.x) }
                                onPositionChanged: function(e) { if (pressed) setFromX(e.x) }
                            }
                        }
                    }
                    HsvSlider { label: Config.t("vision.hue"); value: root.eh; onMoved: function(v) { root.eh = v; root.setHsv() } }
                    HsvSlider { label: Config.t("vision.sat"); value: root.es; onMoved: function(v) { root.es = v; root.setHsv() } }
                    HsvSlider { label: Config.t("vision.val"); value: root.ev; onMoved: function(v) { root.ev = v; root.setHsv() } }
                }

                // save / cancel
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    Rectangle {
                        width: saveT.implicitWidth + 28; height: 32; radius: 10
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                        border.color: Theme.accent; border.width: 1
                        Text { id: saveT; anchors.centerIn: parent; text: Config.t("vision.save"); color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.commitDraft() }
                    }
                    Rectangle {
                        width: cancT.implicitWidth + 28; height: 32; radius: 10
                        color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                        Text { id: cancT; anchors.centerIn: parent; text: Config.t("vision.cancel"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cancelDraft() }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.view === 1 ? Config.t("vision.editorHint") : Config.t("vision.hint")
                color: Theme.tint(Theme.moonstone, 0.62); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 1
            }
        }
    }
}
