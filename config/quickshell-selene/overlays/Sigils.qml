import "."
import "../glyphs.js" as Glyphs
import "../search-logic.js" as Search
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Sigils — signs and emoji to copy. Typing searches in English and French, the arrows choose, Tab goes to the next group,
// Ctrl+T changes the skin tone, ↵ copies or pastes, Esc closes. Opened by the `sigils` IPC (SUPER+.).
PanelWindow {
    id: root
    visible: panel.there
    property bool shown: false
    property bool gave: false        // made room for another window: its card goes at once
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1  // over the bar too: else the veil cuts the bar's moon in half
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:sigils"

    readonly property int cols: 10
    readonly property bool french: Config.uiLocale === "fr"
    // c: the group in emoji.js, or -1 Selene's own signs, -2 those used last
    readonly property var groups: [ { c: -2, m: "\ue889" }, { c: -1, m: "\ue838" }, { c: 0, m: "\ue7f2" }, { c: 1, m: "\ue766" }, { c: 3, m: "\ue91d" }, { c: 4, m: "\ue541" },
        { c: 5, m: "\ueb9b" }, { c: 6, m: "\uea28" }, { c: 7, m: "\ue0f0" }, { c: 8, m: "\uea1e" }, { c: 9, m: "\ue153" } ]
    readonly property var tones: ["👋", "👋🏻", "👋🏼", "👋🏽", "👋🏾", "👋🏿"]

    // what the grid shows: the groups one after the other, each beginning on a line of its own (null = an empty place), or what was found
    property var cells: []
    property var starts: []          // [{ c, at }], empty while searching
    property int hits: 0
    property int sel: 0
    property var recent: []          // those used last, as they were on opening: the grid must not shift under the hand
    property var sorted: null        // the signs of each group, sorted once
    readonly property var marked: cells[sel] || null
    readonly property int group: { var g = -1; for (var i = 0; i < starts.length; i++) if (starts[i].at <= looked) g = i; return g < 0 ? -9 : starts[g].c }
    // the chosen sign tells the group; scrolled away from it, the first line in sight does
    readonly property int looked: { var top = Math.round(grid.contentY / panel.cell) * cols; return sel >= top && sel < top + panel.rows * cols ? sel : top }

    function fill() {
        var q = Search.fold(field.text), out = [], at = [], n = 0
        if (!sorted) { sorted = ({}); Glyphs.all.forEach(function(e) { (sorted[e.c] = sorted[e.c] || []).push(e) }) }
        if (q) { out = Glyphs.find(q); n = out.length }
        else groups.forEach(function(g) {
            var l = g.c === -2 ? recent : sorted[g.c] || []
            if (!l.length) return
            while (out.length % cols) out.push(null)
            at.push({ c: g.c, at: out.length }); out = out.concat(l); if (g.c !== -2) n += l.length
        })
        still = true; starts = at; hits = n; cells = out; sel = 0; grid.contentY = 0; still = false
    }
    property bool still: false       // the light must not glide while the page is turned
    property int to: -1              // the place to go to when the page is turned
    PageTurn { id: turn; onSwap: { if (root.to < 0) root.fill(); else { root.still = true; root.sel = root.to; grid.contentY = Math.min(Math.floor(root.to / root.cols) * panel.cell, grid.contentHeight - grid.height); root.still = false } root.to = -1 } }

    // i, or the next sign from there on (step 1 or -1) when that place is empty
    function mark(i, step) {
        turn.now(); tabs.over = -9; i = Math.max(0, Math.min(i, cells.length - 1))
        while (i > 0 && i < cells.length && !cells[i]) i += step || -1
        if (i >= cells.length) return
        sel = i; var y = Math.floor(i / cols) * panel.cell; bar.reveal(y, y + panel.cell)
    }
    // to the beginning of a group; its page comes from the side it lies on
    function jump(i) { tabs.over = -9; if (i < 0 || i >= starts.length) return; var at = starts[i].at, by = at > sel ? 1 : -1; if (at === sel && looked === sel) return; to = at; turn.go(by, 0) }
    function step(d) { if (field.text !== "") { field.text = ""; return } turn.now(); var i = starts.findIndex(function(s) { return s.c === group }); jump((i + d + starts.length) % starts.length) }
    function tone() { Config.glyphTone = (Config.glyphTone + 1) % 6; Config.save() }

    IpcHandler {
        target: "sigils"
        function toggle(): void { root.shown ? root.close() : root.openSigils() }
        function open(): void { root.openSigils() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "sigils" && root.shown) { root.gave = true; dusk.give(); root.close() }
        }
    }
    PointerSense { id: ptr }
    function openSigils() {
        gave = false; ptr.reset(); dusk.fall(); ModalState.requestOpen("sigils")
        if (!panel.there) { recent = (Config.glyphRecents || []).map(function(o) { return Glyphs.all.find(function(x) { return x.g === o }) }).filter(function(x) { return x }).slice(0, 2 * cols); field.text = ""; to = -1; turn.now(); fill() }      // called back while it goes: it goes on as it was
        shown = true; field.take()
    }
    function close() { if (!shown) return; ModalState.released("sigils"); shown = false }
    function copyMarked(other) {
        turn.now(); var e = marked
        if (!e) return
        Config.glyphRecents = Search.remember(Config.glyphRecents, e.g, 24); Config.save()
        Quickshell.execDetached(["wl-copy", "--", Search.toned(e, Config.glyphTone)])
        if (!!other !== Config.pasteDirect) Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/paste.sh")])
        close()
    }

    Dusk { id: dusk; sheet: panel; onAway: root.close() }

    Sheet {
        id: panel
        shown: root.shown; atOnce: root.gave
        readonly property int pad: 20
        readonly property int cell: Theme.cfs(42)
        readonly property int rows: Math.max(4, Math.min(8, Math.floor((root.height * 0.72 - grid.y - 60) / cell)))
        width: grid.width + 2 * pad; height: foot.y + foot.height + 18; radius: Theme.radius
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)

        Row { id: title
            x: panel.pad; y: 18; spacing: 8
            Glint { visible: Ornaments.engraved; size: 8; seed: 83; anchors.verticalCenter: parent.verticalCenter }
            Text { textFormat: Text.PlainText
                text: (Ornaments.engraved ? "" : "✧ ") + Config.t("sigils.title")
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight
            }
        }
        // skin tone, for the emoji that have one
        SelButton { id: hand
            anchors { right: parent.right; rightMargin: panel.pad; verticalCenter: title.verticalCenter }
            size: 24; width: Theme.cfs(34); label: root.tones[Config.glyphTone] || root.tones[0]; onAct: root.tone()
        }

        SelField { id: field
            anchors { left: parent.left; right: parent.right; margins: panel.pad } y: title.y + title.height + 12
            hint: Config.t("sigils.placeholder")
            onTextChanged: if (root.shown) { root.to = -1; tabs.over = -9; if (text !== "" && !root.starts.length) turn.dip(); else turn.go(0, 1) }
            onKeys: function(e) {
                var k = e.key
                e.accepted = true
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Right) root.mark(root.sel + 1, 1)
                else if (k === Qt.Key_Left) root.mark(root.sel - 1)
                else if (k === Qt.Key_Down) root.mark(root.sel + root.cols)
                else if (k === Qt.Key_Up) { if (root.sel >= root.cols) root.mark(root.sel - root.cols) }
                else if (k === Qt.Key_PageDown) root.mark(root.sel + root.cols * (panel.rows - 1))
                else if (k === Qt.Key_PageUp) root.mark(Math.max(root.sel % root.cols, root.sel - root.cols * (panel.rows - 1)))
                else if (k === Qt.Key_Home && text === "") root.mark(0)
                else if (k === Qt.Key_End && text === "") root.mark(root.cells.length - 1)
                else if (k === Qt.Key_Tab) root.step(1)
                else if (k === Qt.Key_Backtab) root.step(-1)
                else if (k === Qt.Key_T && e.modifiers & Qt.ControlModifier) root.tone()
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.copyMarked(e.modifiers & Qt.ShiftModifier)
                else e.accepted = false
            }
        }

        // the groups; the light under them glides to the one in sight
        Item {
            id: tabs
            property int over: -9             // the group under the pointer (-9 none): its name stands below
            readonly property real one: width / Math.max(1, model.count)
            x: panel.pad; y: field.y + field.height + 8; width: grid.width; height: Theme.cfs(30)
            Repeater {
                id: model
                model: root.groups.filter(function(g) { return g.c !== -2 || root.recent.length > 0 })
                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool on: root.group === modelData.c
                    x: index * tabs.one; width: tabs.one; height: tabs.height
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: tab.modelData.m; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(18)
                        color: tab.on ? Theme.gold : area.containsMouse ? Theme.moonstone : Theme.textSecondary
                        Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } } }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y)) tabs.over = tab.modelData.c }
                        onExited: if (tabs.over === tab.modelData.c) tabs.over = -9
                        onClicked: { if (field.text !== "") { field.text = ""; turn.now() } root.jump(tab.index) } }
                }
            }
            Rectangle {
                readonly property int at: { for (var i = 0; i < model.count; i++) if (model.itemAt(i) && model.itemAt(i).on) return i; return -1 }
                property int last: 0
                onAtChanged: if (at >= 0) last = at
                y: parent.height - 2; height: 2; radius: 1; width: Theme.cfs(20); color: Theme.gold
                x: (last + 0.5) * tabs.one - width / 2
                opacity: at >= 0 ? 0.9 : 0
                Behavior on x { enabled: Motion.on && root.shown; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } }
            }
        }

        GridView {
            id: grid
            x: panel.pad; y: tabs.y + tabs.height + 8; width: root.cols * panel.cell; height: panel.rows * panel.cell
            cellWidth: panel.cell; cellHeight: panel.cell
            clip: true; boundsBehavior: Flickable.StopAtBounds; snapMode: GridView.SnapToRow
            opacity: turn.light; transform: Translate { x: turn.dx; y: turn.dy }
            model: root.cells.length
            currentIndex: -1
            delegate: Text { textFormat: Text.PlainText
                required property int index
                readonly property var sign: root.cells[index] || null
                width: panel.cell; height: panel.cell; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: sign ? Search.toned(sign, Config.glyphTone) : ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(21)
            }
            Rectangle {
                parent: grid.contentItem; z: -1
                x: root.sel % root.cols * panel.cell + 2; y: Math.floor(root.sel / root.cols) * panel.cell + 2; width: panel.cell - 4; height: width; radius: Theme.radiusSm
                visible: !!root.marked; color: Theme.tint(Theme.accent, 0.16); border.color: Theme.accent; border.width: 1
                Behavior on x { enabled: Motion.on && !root.still; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: Motion.on && !root.still; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }
            // one ear for all of them
            MouseArea {
                parent: grid.contentItem
                width: grid.width; height: grid.contentHeight; hoverEnabled: true
                function at(x, y) { var i = Math.floor(y / panel.cell) * root.cols + Math.floor(x / panel.cell); return root.cells[i] ? i : -1 }
                cursorShape: containsMouse && at(mouseX, mouseY) >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                function look(x, y) { var i = at(x, y); if (ptr.moved(this, x, y) && i >= 0 && i !== root.sel) root.sel = i }
                onEntered: look(mouseX, mouseY)
                onPositionChanged: function(e) { look(e.x, e.y) }
                onClicked: function(e) { var i = at(e.x, e.y); if (i >= 0) { root.sel = i; root.copyMarked() } }
            }
        }
        Text { textFormat: Text.PlainText
            anchors.centerIn: grid; opacity: root.cells.length === 0 ? turn.light : 0
            text: Config.t("misc.noMatch"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
        }
        ScrollMark { id: bar; view: grid; step: panel.cell }

        // the name of the marked sign, or of the group under the pointer
        Text { id: name; textFormat: Text.PlainText
            x: panel.pad + 6; y: grid.y + grid.height + 10; width: grid.width - count.width - 24; elide: Text.ElideRight
            text: tabs.over > -9 ? Config.t("sigils.group" + tabs.over) : root.marked ? Glyphs.named(root.marked, root.french) : ""
            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
        }
        Text { id: count; textFormat: Text.PlainText
            anchors { right: parent.right; rightMargin: panel.pad + 6; baseline: name.baseline }
            text: root.hits; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
        }
        Text { id: foot; textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter; y: name.y + name.height + 10
            text: Config.t(Config.pasteDirect ? "sigils.footerPaste" : "sigils.footer")
            color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
        }
    }
}
