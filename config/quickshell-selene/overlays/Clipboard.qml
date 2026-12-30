import "."
import "../search-logic.js" as Search
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Clipboard history, "Presse-papiers" (cliphist). Typing searches, ↑↓ choose, ↵ copies or pastes, Tab or → goes on to the
// small buttons of the marked entry, Del deletes it, Esc closes. Opened by the `clipboard` IPC (SUPER+SHIFT+V).
PanelWindow {
    id: root
    visible: panel.there
    property bool shown: false
    property bool gave: false                 // made room for another window: its card goes at once
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1  // over the bar too: else the veil cuts the bar's moon in half
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:clipboard"

    property var entries: []                  // rows from cliphist, newest first
    property bool answered: false             // cliphist has said what there is: only then "empty" is true
    property bool fresh: false                // just opened: the newest one is marked as soon as the list is there
    property var gone: ({})                   // deleted here, in case a list with them is still on its way
    property int act: -1                      // where the keys are: -1 the entry, 0.. its small buttons, then "Clear"
    property bool sure: false                 // "Clear" was pressed once
    readonly property var marked: filtered[list.currentIndex] || null
    readonly property var acts: !marked ? [] : isImg(marked.text) || !Config.has("qrencode") ? ["pin", "delete"] : ["code", "pin", "delete"]
    onMarkedChanged: updatePreview()

    // One object for one row, however often the list is read again: ScriptModel knows a row that stays only by that, else it
    // changes the rows in place and takes away the last one. f = the text folded, to search in
    property var known: ({})
    function row(key, id, text, file) { var r = known[key]; return r && r.text === text ? r : known[key] = { id: id, text: text, file: file || "", pinned: id === "" || !!file, f: Search.fold(text) } }
    // what is kept (persisted in Config) comes first, then the history without what is kept
    readonly property var kept: (Config.clipboardPics || []).map(function(p) { return row("p" + p.file, p.id, p.text, p.file) })
        .concat((Config.clipboardPins || []).map(function(t) { return row("t" + t, "", t) }))
    readonly property var filtered: {
        var q = Search.fold(field.text), hide = ({}), out = kept.filter(function(k) {
            if (k.file) hide[k.id + "\t" + k.text] = true; else hide[k.text] = hide[listed(k.text)] = true
            return k.f.indexOf(q) >= 0
        })
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i]
            if (hide[e.text] || hide[e.id + "\t" + e.text]) continue
            // hide sub-3-char junk ("t", "}", "as"…) — still in cliphist, and still
            // findable: an explicit search shows everything that matches
            if (q === "" ? e.text.trim().length >= 3 || isImg(e.text) : e.f.indexOf(q) >= 0) out.push(e)
        }
        return out
    }
    // "[[ binary data 6 KiB png 200x600 ]]" in plain words
    function named(t) { var m = /^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/.exec(t); return m ? m[3] + " × " + m[4] + "  ·  " + m[2].toUpperCase() + "  ·  " + m[1] : t }
    // how `cliphist list` shows a text: one line, a hundred characters
    function listed(t) { t = String(t).trim().replace(/\s+/g, " "); var m = /^.{100}(?=.)/u.exec(t); return m ? m[0] + "…" : t }      // u: an emoji is one character
    function isImg(t) { return /^\[\[ binary data /.test(t) }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.shown ? root.close() : root.openClip() }
        function open(): void { root.openClip() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "clipboard" && root.shown) { root.gave = true; dusk.give(); root.close() }
        }
    }
    PointerSense { id: ptr }
    function openClip() {
        gave = false
        dusk.fall(); ModalState.requestOpen("clipboard")
        if (!panel.there) { field.text = ""; mark(0, true); fresh = true }      // called back while it goes: it goes on as it was
        ptr.reset(); act = -1; sure = false; relist()
        shown = true; field.take()
    }
    function close() { if (!shown) return; ModalState.released("clipboard"); shown = false }
    function mark(i, atOnce) {
        fresh = false; act = -1; list.currentIndex = Math.max(0, Math.min(i, list.count - 1))
        var y = list.originY + list.currentIndex * panel.rowStep; bar.reveal(y, y + panel.rowStep - list.spacing, atOnce)
    }

    function copyMarked(other) {
        var e = marked
        if (!e) return
        // picture or text kept here, else straight from the history; then into the window, if asked
        if (e.file) Quickshell.execDetached(["bash", clip, "copy", e.file])
        else if (e.pinned) { give.text = e.text; give.running = true }
        else Quickshell.execDetached(["bash", "-c", 'cliphist decode "$1" >/dev/null && cliphist decode "$1" | wl-copy $2', "_", e.id, Search.isText(e.text) ? "--type text/plain" : ""])      // gone meanwhile: the clipboard stays as it is
        if (!!other !== Config.pasteDirect) Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/paste.sh")])
        close()
    }
    // a text of this length does not fit on a command line (128 KiB): it is poured in
    component Pour: Process { property string text: ""; stdinEnabled: true; onStarted: { write(text); stdinEnabled = false } onExited: stdinEnabled = true }
    property Process give: Pour { command: ["wl-copy", "--type", "text/plain"] }
    function doAct(name) { var e = marked; if (!e) return; act = -1; if (name === "code") share(e); else if (name === "pin") pin(e); else drop(e) }

    // ── keeping one ──
    readonly property string clip: Quickshell.shellPath("scripts/clip.sh")
    function unpinPic(e) { Config.clipboardPics = Config.clipboardPics.filter(function(p) { return p.file !== e.file }); Config.save(); Quickshell.execDetached(["bash", clip, "drop", e.file]) }
    property Process pinPic: Process {
        property var entry: null
        stdout: StdioCollector { onStreamFinished: { var f = text.trim(), e = root.pinPic.entry; if (!f || !e) return
            Config.clipboardPics = [{ file: f, id: e.id, text: e.text }].concat((Config.clipboardPics || []).filter(function(p) { return p.file !== f })); Config.save() } }
    }
    property Process pinProc: Process {
        stdout: StdioCollector { onStreamFinished: if (text !== "" && text.length <= 100000 && !Config.isPinned(text)) Config.togglePin(text) }
    }
    function pin(e) {
        if (e.pinned) { if (back.running) return; back.kept = e; back.running = true; return }      // one at a time: the end of the first would take away the second before it is in the history
        if (isImg(e.text)) { if (pinPic.running) return; pinPic.entry = e; pinPic.command = ["bash", clip, "pin", e.id]; pinPic.running = true; return }
        pinProc.command = ["cliphist", "decode", e.id]; pinProc.running = true
    }
    // no longer kept: it goes back to the history (which may have forgotten it), so a slip of the hand loses nothing
    property Process back: Pour {
        property var kept: null
        text: kept && !kept.file ? kept.text : ""
        command: !kept ? [] : kept.file ? ["bash", "-c", 'cliphist store < "$1"', "_", kept.file] : ["cliphist", "store"]
        onExited: { if (kept.file) root.unpinPic(kept); else if (Config.isPinned(kept.text)) Config.togglePin(kept.text); root.relist() }
    }
    // a QR code of the text, for a phone
    function share(e) { if (e.pinned) { close(); CaptureState.share(e.text) } else { shareProc.command = ["cliphist", "decode", e.id]; shareProc.running = true } }
    property Process shareProc: Process { stdout: StdioCollector { onStreamFinished: if (text !== "") { root.close(); CaptureState.share(text) } } }

    // ── deleting: gone from the list at once, from the history one after the other ──
    property var doomed: []                   // their exact lines of the list, that is what cliphist wants
    function drop(e) {
        var twins = !e.pinned ? [e.id] : entries.filter(function(x) { return e.file ? x.id === e.id && x.text === e.text : e.text.length <= 100 && x.text === listed(e.text) }).map(function(x) { return x.id })
        entries = entries.filter(function(x) { if (twins.indexOf(x.id) < 0) return true; gone[x.id] = true; doomed.push(x.id + "\t" + x.text); return false })
        delProc.next()
        if (e.file) unpinPic(e); else if (e.pinned) Config.togglePin(e.text)
    }
    property Process delProc: Process {
        function next() { if (running || !root.doomed.length) return; environment = { "SELENE_CLIP_LINE": root.doomed.shift() }; running = true }
        command: ["bash", "-c", "printf '%s' \"$SELENE_CLIP_LINE\" | cliphist delete"]
        onExited: next()
    }
    // the whole history; what is kept lives in Config and stays. The first press only asks
    function clear() { if (!entries.length) return; if (!sure) { sure = true; return } sure = false; act = -1; entries = []; doomed = []; wipeProc.running = true }
    Timer { running: root.sure; interval: 4000; onTriggered: root.sure = false }
    property Process wipeProc: Process { command: ["cliphist", "wipe"]; onExited: { root.gone = ({}); root.made = ({}) } }

    // ── the list ──
    function relist() { if (!Config.has("cliphist")) answered = true; else if (listProc.running) listProc.again = true; else { listProc.acc = []; listProc.running = true } }
    property Process listProc: Process {
        command: ["cliphist", "list"]
        property var acc: []
        property bool again: false
        stdout: SplitParser {
            onRead: function(line) {
                var t = line.indexOf("\t")
                if (t > 0) { var id = line.substring(0, t); listProc.acc.push(root.row(id, id, line.substring(t + 1))) }
            }
        }
        onExited: {
            root.entries = acc.filter(function(e) { return !root.gone[e.id] }); root.answered = true
            if (root.fresh) root.mark(0, true)
            if (again) { again = false; root.relist() }
        }
    }

    // ── the marked picture, beside the list. They live in XDG_RUNTIME_DIR (user-private, tmpfs) and go with the window ──
    readonly property string previewDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    property string previewPath: ""           // "" = the marked one is no picture
    property var made: ({})                   // ids that are decoded already
    onVisibleChanged: if (!visible) { previewPath = ""; pic.source = ""; made = ({}); Quickshell.execDetached(["bash", "-c", 'rm -f -- "$1"/selene-clip-*.png', "_", previewDir]) }
    function updatePreview() {
        var e = marked, dec = shown && e && !e.file && isImg(e.text)
        previewProc.want = dec && !made[e.id] ? e.id : ""
        if (previewProc.want) previewProc.next()
        else previewPath = !shown || !e ? "" : e.file ? "file://" + e.file : dec ? "file://" + previewProc.at(e.id) : ""
    }
    property Process previewProc: Process {
        // one picture at a time: `want` can move on while `clipId` is still being decoded
        property string want: ""
        property string clipId: ""
        function at(id) { return root.previewDir + "/selene-clip-" + id + ".png" }
        function next() { if (running || want === "") return; clipId = want; running = true }
        command: ["bash", "-c", 'cliphist decode "$1" > "$2"', "_", clipId, at(clipId)]
        onExited: { root.made[clipId] = true; if (want === clipId) root.updatePreview(); else next() }
    }

    Dusk { id: dusk; sheet: panel; onAway: root.close() }

    component Tool: RowTool {
        property string name
        property bool active: false            // on the marked row
        on: active; lit: active && root.acts[root.act] === name; onAct: root.doAct(name)
    }

    Sheet {
        id: panel
        shown: root.shown; atOnce: root.gave
        readonly property int pad: 20
        readonly property int rowStep: Theme.cfs(35) + 4
        readonly property int rows: Math.max(4, Math.min(10, Math.floor((root.height * 0.72 - list.y - foot.height - 34) / rowStep)))      // whole ones
        width: Math.min(root.width - 32, Theme.cfs(520)); height: foot.y + foot.height + 18; radius: Theme.radius
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)

        Row { id: title      // engraved set: a star glint leads the title (classic keeps the ✦ glyph)
            x: panel.pad; y: 18; spacing: 8
            Glint { visible: Ornaments.engraved; size: 8; seed: 61; anchors.verticalCenter: parent.verticalCenter }
            Text { textFormat: Text.PlainText
                text: (Ornaments.engraved ? "" : "✦ ") + Config.t("clipboard.title")
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight
            }
        }
        Row {
            anchors { right: parent.right; rightMargin: panel.pad; verticalCenter: title.verticalCenter }
            spacing: 12
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: root.filtered.length; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
            // wipe the cliphist history (pinned entries survive — they live in Config)
            SelButton { size: 22; tint: Theme.rose; live: root.entries.length > 0; on: root.sure; label: Config.t(root.sure ? "clipboard.clearSure" : "clipboard.clearUnpinned"); onAct: root.clear()
                Rectangle { anchors { fill: parent; margins: -3 } radius: Theme.radiusTab + 2; color: "transparent"; border.width: 1; border.color: Theme.rose; visible: root.act === root.acts.length } }      // the keys are here
        }

        SelField { id: field
            anchors { left: parent.left; right: parent.right; margins: panel.pad } y: title.y + title.height + 12
            hint: Config.t("clipboard.searchPlaceholder")
            onTextChanged: if (root.shown) { root.sure = false; root.mark(0) }
            onKeys: function(e) {
                var k = e.key, n = root.acts.length, i = list.currentIndex, page = panel.rows - 1
                e.accepted = true
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Down) root.mark(i + 1)
                else if (k === Qt.Key_Up) root.mark(i - 1)
                else if (k === Qt.Key_PageDown) root.mark(i + page)
                else if (k === Qt.Key_PageUp) root.mark(i - page)
                else if (k === Qt.Key_Home && text === "") root.mark(0)
                else if (k === Qt.Key_End && text === "") root.mark(list.count - 1)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (root.act < 0) root.copyMarked(e.modifiers & Qt.ShiftModifier); else if (root.act >= n) root.clear(); else root.doAct(root.acts[root.act]) }
                else if (k === Qt.Key_Delete && atEnd && root.marked) root.drop(root.marked)
                else if (k === Qt.Key_Tab) root.act = root.act >= n ? -1 : root.act + 1
                else if (k === Qt.Key_Backtab) root.act = root.act < 0 ? n : root.act - 1
                else if (k === Qt.Key_Right && atEnd && root.act < n - 1) root.act++
                else if (k === Qt.Key_Left && root.act >= 0) root.act--
                else e.accepted = false
            }
        }

        ListView {
            id: list
            anchors { left: field.left; right: field.right } y: field.y + field.height + 10
            height: panel.rows * panel.rowStep - 4
            clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds; snapMode: ListView.SnapToItem
            model: ScriptModel { values: root.filtered; comparisonMode: ObjectComparison.Identity }
            // the light glides to the place of the marked row; it does not run after the row itself, which may be moving too
            Rectangle { parent: list.contentItem; width: list.width; height: panel.rowStep - list.spacing; radius: Theme.radiusSm; color: Theme.tint(Theme.accent, 0.16); border.color: Theme.accent; border.width: 1
                y: list.originY + Math.max(0, list.currentIndex) * panel.rowStep; opacity: list.count ? 1 : 0; visible: opacity > 0
                Behavior on y { enabled: list.calm; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: list.calm; NumberAnimation { duration: 90 } } }
            // only what changes while one looks at it moves: not on opening
            readonly property bool calm: Motion.on && root.shown && panel.p === 1
            add: Transition { enabled: list.calm; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 } }
            remove: Transition { enabled: list.calm; NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
            displaced: Transition { enabled: list.calm; NumberAnimation { property: "y"; duration: Motion.pace(220); easing.type: Easing.InOutCubic } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
            move: displaced
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool active: ListView.isCurrentItem
                readonly property bool img: root.isImg(modelData.text)
                width: list.width; height: Theme.cfs(35)
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: if (ptr.moved(this, mouseX, mouseY)) root.mark(row.index)
                    onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y) && !row.active) root.mark(row.index) }
                    onClicked: { root.mark(row.index); root.copyMarked() }
                }
                Text { id: sign; textFormat: Text.PlainText
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    text: row.img ? "\ue3f4" : "\ue14f"
                    font.family: "Material Symbols Rounded"; font.pixelSize: Theme.cfs(17)
                    color: row.img ? Theme.cyan : Theme.tint(Theme.moonstone, 0.55)
                }
                Text { textFormat: Text.PlainText
                    anchors { left: sign.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    width: (del.opacity > 0 ? tools.x : row.modelData.pinned ? tools.x + star.x : row.width - 4) - 8 - x
                    text: root.named(row.modelData.pinned ? root.listed(row.modelData.text) : row.modelData.text)
                    elide: Text.ElideRight; maximumLineCount: 1; horizontalAlignment: Text.AlignLeft
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
                }
                Row { id: tools
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Tool { name: "code"; visible: !row.img && Config.has("qrencode"); active: row.active; sign: "\uef6b"; tint: Theme.crystal }
                    Tool { id: star; name: "pin"; active: row.active; on: active || row.modelData.pinned; full: row.modelData.pinned; sign: "\ue838" }
                    Tool { id: del; name: "delete"; active: row.active; sign: "\ue5cd"; tint: Theme.rose }
                }
            }
            // empty state — distinguishes "cliphist not installed" from a bare history
            Text { textFormat: Text.PlainText
                anchors.centerIn: parent
                opacity: list.count === 0 && root.answered ? 1 : 0
                Behavior on opacity { enabled: list.calm; NumberAnimation { duration: 180 } }
                // while it fades it says what it said
                readonly property string now: Config.t(root.entries.length > 0 ? "misc.noMatch" : Config.has("cliphist") ? "clipboard.empty" : "clipboard.noCliphist")
                readonly property int many: list.count
                function say() { if (!many) text = now }
                onNowChanged: Qt.callLater(say)
                onManyChanged: Qt.callLater(say)
                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
            }
        }
        ScrollMark { id: bar; view: list; step: panel.rowStep }

        Text { id: foot; textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter; y: list.y + list.height + 14
            text: Config.t(Config.pasteDirect ? "clipboard.footerHintPaste" : "clipboard.footerHint")
            color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
        }
    }

    // The picture stays for a moment when the marked entry is a text again: going down the list, it does not flicker.
    Sheet {
        id: side
        property bool on: false
        shown: root.shown && on && pic.status !== Image.Error; atOnce: root.gave
        x: panel.x + panel.width + 14; y: Math.round(panel.y + (panel.height - height) / 2)
        width: Math.min(Theme.cfs(270), root.width - x - 16); height: width; radius: Theme.radiusCard + 4
        Timer { id: linger; interval: Motion.on ? 320 : 0; onTriggered: side.on = false }
        Image {
            id: pic
            anchors { fill: parent; margins: 14 }
            fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false; sourceSize: Qt.size(2 * width, 2 * height)
            property string want: root.previewPath
            onWantChanged: {
                if (want === "") { if (root.shown) linger.restart(); return }
                linger.stop(); side.on = true
                come.stop(); if (side.p > 0 && Motion.on && opacity > 0) leave.restart(); else { leave.stop(); swap() }
            }
            function swap() { if ("" + source === want) come.restart(); else { opacity = 0; source = want } }
            onStatusChanged: if (status === Image.Ready && !leave.running) come.restart()
            SequentialAnimation { id: leave
                NumberAnimation { target: pic; property: "opacity"; to: 0; duration: 90 }
                ScriptAction { script: pic.swap() }
            }
            NumberAnimation { id: come; target: pic; property: "opacity"; to: 1; duration: Motion.on ? 180 : 0 }
        }
    }
}
