import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Clipboard history — "Presse-papiers". Cosmic replacement for the wofi cliphist picker.
// Lists `cliphist list` entries, live-filter by typing, ↑/↓ navigate, ↵ copies (cliphist
// decode <id> | wl-copy), Esc closes. Toggled via the `clipboard` IPC (SUPER+SHIFT+V).
PanelWindow {
    id: root
    visible: shown
    property bool shown: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:clipboard"

    property var entries: []        // [{id, text}] from cliphist
    property string query: ""
    // quick row-cascade replay when the filter changes (rp = min(prog, listReveal))
    property real listReveal: 1
    onQueryChanged: if (Motion.on && shown) listRevealAnim.restart()
    NumberAnimation { id: listRevealAnim; target: root; property: "listReveal"; from: 0.3; to: 1; duration: 240; easing.type: Easing.OutCubic }
    property int sel: 0
    property string previewPath: ""   // file:// of the decoded image for the selected entry

    // pinned entries (text, persisted in Config) first, then cliphist history (de-duped vs pins)
    readonly property var filtered: {
        var q = query.toLowerCase()
        var pins = Config.clipboardPins || [], pinset = ({}), out = []
        for (var p = 0; p < pins.length; p++) {
            pinset[pins[p]] = true
            if (q === "" || pins[p].toLowerCase().indexOf(q) >= 0) out.push({ id: "", text: pins[p], pinned: true })
        }
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i]
            if (pinset[e.text]) continue
            // hide sub-3-char junk ("t", "}", "as"…) — still in cliphist, and still
            // findable: an explicit search shows everything that matches
            if (q === "" && e.text.trim().length < 3 && !isImg(e.text)) continue
            if (q === "" || e.text.toLowerCase().indexOf(q) >= 0) out.push({ id: e.id, text: e.text, pinned: false })
        }
        return out
    }
    onSelChanged: updatePreview()

    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.shown ? root.close() : root.openClip() }
        function open(): void { root.openClip() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "clipboard" && root.shown) root.close()
        }
    }
    function openClip() {
        closeAnim.stop(); eclipseGlow = 0
        ModalState.requestOpen("clipboard")
        query = ""; sel = 0; entries = []
        listProc.acc = []; if (Config.has("cliphist")) listProc.running = true
        shown = true; openAnim.restart(); searchField.forceActiveFocus()
    }
    function close() { if (!shown || closeAnim.running) return; openAnim.stop(); ModalState.released("clipboard"); closeAnim.restart() }

    // disc-family choreography: summon settle / eclipse collapse + gold flash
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
    function copySel() {
        var e = filtered[sel]
        if (!e) return
        if (e.pinned) Quickshell.execDetached(["wl-copy", e.text])        // pinned text → copy directly
        else Quickshell.execDetached(["bash", "-c", "cliphist decode " + e.id + " | wl-copy"])
        close()
    }
    function isImg(t) { return /^\[\[ binary data /.test(t) }
    // delete an entry: unpin if pinned, else remove from cliphist (feed its exact list line to
    // `cliphist delete` via env to avoid shell-quoting issues), then refresh the list.
    function deleteEntry(e) {
        if (!e) return
        if (e.pinned) { Config.togglePin(e.text); return }
        delProc.line = e.id + "\t" + e.text; delProc.running = true
    }
    // decode the selected image entry to a temp file for the preview pane (only images, not pins)
    function updatePreview() {
        var e = filtered[sel]
        if (e && !e.pinned && isImg(e.text)) { previewProc.clipId = e.id; previewProc.running = true }
        else previewPath = ""
    }
    property int restoreSel: -1   // keep the cursor near the deleted row across the relist
    property Process delProc: Process {
        property string line: ""
        command: ["bash", "-c", "printf '%s' \"$SELENE_CLIP_LINE\" | cliphist delete"]
        environment: ({ "SELENE_CLIP_LINE": delProc.line })
        onExited: { root.restoreSel = root.sel; root.entries = []; listProc.acc = []; listProc.running = true }
    }
    // wipe the whole cliphist history — pinned entries live in Config and survive
    function clearUnpinned() { wipeProc.running = true }
    property Process wipeProc: Process {
        command: ["cliphist", "wipe"]
        onExited: { root.entries = []; listProc.acc = []; listProc.running = true }
    }
    // previews live in XDG_RUNTIME_DIR (user-private, tmpfs) — /tmp is world-writable
    readonly property string previewDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    property Process previewProc: Process {
        property string clipId: ""
        command: ["bash", "-c", "cliphist decode " + clipId + " > '" + root.previewDir + "/selene-clip-" + clipId + ".png'"]
        onExited: root.previewPath = "file://" + root.previewDir + "/selene-clip-" + previewProc.clipId + ".png"
    }

    property Process listProc: Process {
        command: ["cliphist", "list"]
        property var acc: []
        stdout: SplitParser {
            onRead: function(line) {
                var t = line.indexOf("\t")
                if (t > 0) listProc.acc.push({ id: line.substring(0, t), text: line.substring(t + 1) })
            }
        }
        onExited: {
            root.entries = listProc.acc.slice()
            root.sel = root.restoreSel >= 0 ? Math.max(0, Math.min(root.restoreSel, root.filtered.length - 1)) : 0
            root.restoreSel = -1
            root.updatePreview()
        }
    }

    // scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.024, 0.031, 0.094, 0.5)
        opacity: root.prog
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: 560; height: 600; radius: 18
        color: Theme.tint(Theme.midnight, 0.92)
        border.color: Theme.panelBorder; border.width: 1
        scale: (0.96 + 0.04 * root.prog) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
        opacity: root.prog
        PanelFrame { anchors.fill: parent; z: 5; radius: 18 }   // ornate nine-patch frame
        EclipseFlash {
            anchors.centerIn: parent
            width: 680; height: 680; rim: 660
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
            z: 6
        }

        Column {
            anchors.fill: parent; anchors.margins: 18; spacing: 12

            Row {      // engraved set: a star glint leads the title (classic keeps the ✦ glyph)
                spacing: 8
                Glint { visible: Ornaments.engraved; size: 8; seed: 61; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: (Ornaments.engraved ? "" : "✦ ") + Config.t("clipboard.title")
                    color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(20); font.weight: Theme.serifTitleWeight
                }
            }

            // search
            Rectangle {
                width: parent.width; height: 38; radius: 10
                color: Qt.rgba(0.024, 0.031, 0.094, 0.6); border.color: Theme.accent; border.width: 1
                TextInput {
                    id: searchField
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13)
                    clip: true
                    onTextChanged: { root.query = text; root.sel = 0 }
                    Keys.onPressed: function(e) {
                        if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
                        else if (e.key === Qt.Key_Down) { root.sel = Math.min(root.sel + 1, root.filtered.length - 1); e.accepted = true }
                        else if (e.key === Qt.Key_Up)   { root.sel = Math.max(root.sel - 1, 0); e.accepted = true }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.copySel(); e.accepted = true }
                    }
                }
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    text: Config.t("clipboard.searchPlaceholder"); color: Theme.tint(Theme.moonstone, 0.4); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13)
                    visible: searchField.text === ""
                }
            }

            // list
            ListView {
                id: list
                width: parent.width; height: parent.height - 38 - 20 - 12 - 12 - 36
                clip: true; spacing: 4
                // empty state — distinguishes "cliphist not installed" from a bare history
                Text {
                    anchors.centerIn: parent
                    visible: root.filtered.length === 0
                    text: Config.t(Config.has("cliphist") ? "clipboard.empty" : "clipboard.noCliphist")
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                }
                model: root.filtered
                currentIndex: root.sel
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Rectangle {
                    width: list.width; height: 44; radius: 8
                    readonly property bool active: index === root.sel
                    // cascade: rows rise on their beat as the panel summons; a query
                    // change replays a quick version so the new set lands as one motion
                    property real rp: { var p = Math.min(root.prog, root.listReveal); var t = Math.max(0, Math.min(1, (p - Math.min(index, 8) * 0.05) / 0.45)); return 1 - Math.pow(1 - t, 3) }
                    opacity: rp
                    transform: Translate { y: 14 * (1 - rp) }
                    color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : "transparent"
                    // pinned rows keep a faint gold edge even when not selected
                    border.color: active ? Theme.accent : (modelData.pinned ? Theme.tint(Theme.gold, 0.4) : "transparent")
                    border.width: 1
                    MouseArea {
                        id: rowMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: root.sel = index
                        onClicked: { root.sel = index; root.copySel() }
                    }
                    Row {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.isImg(modelData.text) ? "" : ""   // image vs content glyph
                            font.family: "Material Symbols Rounded"; font.pixelSize: Theme.cfs(18)
                            color: root.isImg(modelData.text) ? Theme.cyan : Theme.tint(Theme.moonstone, 0.55)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 32 - 52   // leave room for the hover actions
                            text: modelData.text
                            elide: Text.ElideRight; maximumLineCount: 1
                            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                        }
                    }
                    // hover/selected actions: pin (text only) + delete — on top of the row MouseArea
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 10; z: 2
                        visible: opacity > 0.01
                        opacity: (rowMa.containsMouse || active) ? 1 : 0
                        scale: (rowMa.containsMouse || active) ? 1 : 0.8
                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
                        Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Text {
                            visible: !root.isImg(modelData.text)
                            text: Config.isPinned(modelData.text) ? "★" : "☆"
                            color: Theme.gold; font.pixelSize: Theme.cfs(14)
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                onClicked: Config.togglePin(modelData.text) }
                        }
                        Text {
                            text: "✕"; color: Theme.rose; font.pixelSize: Theme.cfs(13)
                            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                onClicked: root.deleteEntry(modelData) }
                        }
                    }
                }
            }

            Item {
                width: parent.width; height: 22
                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: root.filtered.length + Config.t("clipboard.footerHint")
                    color: Theme.tint(Theme.moonstone, 0.62); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10)
                }
                // wipe the cliphist history (pinned entries survive — they live in Config)
                Rectangle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: wipeT.implicitWidth + 16; height: 22; radius: 8
                    color: wipeH.hovered ? Qt.rgba(0.83, 0.54, 0.60, 0.18) : "transparent"
                    border.color: wipeH.hovered ? Theme.rose : Theme.panelBorder; border.width: 1
                    HoverHandler { id: wipeH }
                    Text {
                        id: wipeT; anchors.centerIn: parent
                        text: Config.t("clipboard.clearUnpinned")
                        color: wipeH.hovered ? Theme.rose : Theme.textSecondary
                        font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10)
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clearUnpinned() }
                }
            }
        }
    }

    // image preview — decoded thumbnail of the selected image entry, floating right of the panel.
    // Two stacked Images crossfade on selection change (the held-channel idiom): the old
    // frame stays put while the new one decodes, then fades over it with a soft scale-in.
    Rectangle {
        visible: root.shown && root.previewPath !== ""
        anchors { left: panel.right; leftMargin: 14; verticalCenter: panel.verticalCenter }
        width: 280; height: 280; radius: 16
        color: Theme.tint(Theme.midnight, 0.92); border.color: Theme.panelBorder; border.width: 1
        opacity: root.prog
        Item {
            anchors.fill: parent; anchors.margins: 12
            Image {   // held previous frame
                id: prevImg
                anchors.fill: parent; fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
            }
            Image {
                id: curImg
                anchors.fill: parent; fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
                source: root.previewPath
                onSourceChanged: { opacity = 0; scale = 0.96 }
                onStatusChanged: if (status === Image.Ready) {
                    if (Motion.on) imgIn.restart(); else { opacity = 1; scale = 1 }
                    prevImg.source = source   // becomes the backdrop for the next swap
                }
                ParallelAnimation { id: imgIn
                    NumberAnimation { target: curImg; property: "opacity"; to: 1; duration: 180 }
                    NumberAnimation { target: curImg; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
