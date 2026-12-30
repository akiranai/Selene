import "."
import ".."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Notebook — to-dos on the left page, notes on the right. `notebook toggle` IPC (Super+B). Everything is saved as it is typed
// (NotebookState), and what was deleted comes back with Ctrl+Z.
PanelWindow {
    id: root
    visible: panel.there
    onVisibleChanged: if (!visible) NotebookState.tidy()
    Component.onDestruction: NotebookState.leave()
    property bool shown: false
    property bool gave: false        // made room for another window: its card goes at once
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1  // over the bar too: else the veil cuts the bar's moon in half
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:notebook"

    property bool held: false        // the keys are in the list: Space, ↵ and Del mean the marked to-do. The mouse only lights a row up
    property var editing: null       // the to-do whose words are being changed
    property string was: ""          // ... and what they were
    property string note: ""         // the chosen note
    property string read: ""         // the one that stands on the page: for a moment still the one before
    property var said: null          // what was deleted a moment ago, with the way back
    readonly property string place: editing ? "Edit" : page.activeFocus ? "Page" : strip.activeFocus ? "Strip" : held ? "List" : "Entry"

    IpcHandler { target: "notebook"; function toggle(): void { root.shown ? root.close() : root.show() } function open(): void { root.show() } }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "notebook" && root.shown) { root.gave = true; dusk.give(); root.close() } } }
    PointerSense { id: ptr }
    function show() {
        gave = false; ptr.reset(); dusk.fall(); ModalState.requestOpen("notebook")
        if (!panel.there) {      // called back while it goes: it goes on as it was
            held = false; said = null; todo.currentIndex = -1; todo.positionViewAtBeginning(); field.text = NotebookState.draft
            if (!NotebookState.find("notes", note)) note = NotebookState.notes.length ? NotebookState.notes[0].id : ""
            turn.now(); load(); reach(true)
        }
        shown = true; field.take()
    }
    function close() { if (!shown) return; ModalState.released("notebook"); shown = false; finish() }
    function title(t) { return t.trim().split("\n")[0] || Config.t("notebook.blank") }

    // ── to-dos ──
    function mark(i, keys) {
        if (editing) return
        i = Math.min(i, todo.count - 1); held = !!keys && i >= 0; todo.currentIndex = i
        if (held) bar.bring(i)
    }
    function edit(t) { finish(); said = null; was = t.text; editing = t }
    function finish(undo) {
        var t = editing; if (!t) return
        editing = null; NotebookState.write("todos", t.id, undo || !t.text.trim() ? was : t.text.trim())
        if (shown) field.take()
    }
    function drop(t) { finish(); NotebookState.drop(t.id); tell() }
    // the way back
    function tell() { said = NotebookState.gone[NotebookState.gone.length - 1] || null; calm.restart() }
    Timer { id: calm; interval: 8000; onTriggered: if (root.shown) root.said = null }
    function back() {
        finish(); var g = NotebookState.back(); if (!g) return
        said = null
        if (g.list === "notes") { pick(g.items[0][1].id); page.forceActiveFocus() } else { field.take(); mark(g.items[0][0], true) }
    }
    Connections { target: NotebookState; function onSorted() { var i = todo.currentIndex; if (i >= 0) todo.currentIndex = i }      // the light stays, the row goes
        function onRenewed() { if (panel.there) root.renew() } }

    // ── notes ──
    readonly property int at: NotebookState.notes.findIndex(function(n) { return n.id === root.note })
    onAtChanged: reach()
    function reach(atOnce) {
        var x = Math.max(0, at) * strip.step, now = roll.running ? roll.to : strip.contentX
        var to = Math.max(0, Math.min(x < now ? x : x + strip.step - 4 + far.reach > now + strip.width ? x + strip.step - 4 + far.reach - strip.width : now, strip.count * strip.step - 4 - strip.width))
        if (atOnce || !Motion.on || !shown) { roll.stop(); strip.contentX = to } else if (to !== now) { roll.to = to; roll.restart() }
    }
    function pick(i) { if (i === note) return; var from = at; note = i; turn.go(at < from ? -1 : 1, 0) }
    function step(d) { var n = NotebookState.notes[at + d]; if (n) pick(n.id) }
    function load() { read = ""; var n = NotebookState.find("notes", note); page.text = n ? n.text : ""; read = n ? note : ""; page.cursorPosition = page.length; flick.contentY = 0 }
    PageTurn { id: turn; onSwap: root.load() }
    // the page shows what the file says now: else the next key would write the words from before over the new ones
    function renew() {
        var c = page.cursorPosition, here = page.activeFocus; turn.now(); if (at < 0) note = NotebookState.notes.length ? NotebookState.notes[0].id : ""
        var n = NotebookState.find("notes", note), same = read === note; if (same && (!n || n.text === page.text)) return
        load(); if (same) page.cursorPosition = Math.min(c, page.length); if (here && !note) field.take()
    }
    function fresh() {
        finish(); page.forceActiveFocus(); turn.now()
        if (read !== "" && !page.text.trim()) return           // there is an empty one already
        note = NotebookState.newNote(); turn.go(-1, 0)
    }
    function dropNote() {
        turn.now(); if (at < 0) return
        var i = note, l = NotebookState.notes, next = l[at + 1] || l[at - 1], by = l[at + 1] ? 1 : -1, words = page.text.trim()
        note = next ? next.id : ""; NotebookState.dropNote(i); turn.go(by, 0); if (words) tell()
        if (!next) field.take()
    }

    Dusk { id: dusk; sheet: panel; onAway: root.close() }

    component Head: Row {
        property alias text: name.text
        property alias seed: star.seed
        spacing: 8
        Glint { id: star; visible: Ornaments.engraved; size: 8; anchors.verticalCenter: parent.verticalCenter }
        Text { id: name; textFormat: Text.PlainText; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight }
    }
    component Quiet: Text { textFormat: Text.PlainText; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD }

    Sheet {
        id: panel
        shown: root.shown; atOnce: root.gave
        readonly property int pad: 24
        readonly property int mid: Math.round((width - 2 * pad) * 0.43) + pad          // the fold between the pages
        width: Math.min(root.width - 80, Theme.cfs(780)); height: Math.min(root.height - 120, Theme.cfs(500)); radius: Theme.radius
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
        // only what changes while one looks at it moves: not on opening
        readonly property bool calm: Motion.on && root.shown && p === 1

        // ── left page: to do ──
        Head { id: lh; x: panel.pad; y: 18; seed: 29; text: Config.t("notebook.todo") }
        SelButton {
            readonly property bool any: NotebookState.todos.length > NotebookState.open
            anchors { right: field.right; verticalCenter: lh.verticalCenter } size: 22; quiet: true; enabled: any; opacity: any ? 1 : 0
            Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 140 } }
            label: Config.t("notebook.clearDone"); onAct: { root.finish(); NotebookState.clearDone(); root.tell() }
        }
        SelField { id: field
            x: panel.pad; y: lh.y + lh.height + 12; width: panel.mid - 20 - x
            hint: Config.t("notebook.addTodo")
            Connections { target: field.input; function onActiveFocusChanged() { if (!field.input.activeFocus && root.held) root.mark(-1) } }      // only one place is marked
            onTextChanged: if (root.shown) { NotebookState.draft = text; if (root.held) root.mark(-1) }
            onKeys: function(e) {
                var k = e.key, i = root.held ? todo.currentIndex : -1, t = i >= 0 ? NotebookState.todos[i] : null, ctrl = e.modifiers & Qt.ControlModifier
                e.accepted = true
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Down) root.mark(i + 1, true)
                else if (k === Qt.Key_Up) root.mark(i - 1, true)
                else if (k === Qt.Key_PageDown) root.mark(i + 8, true)
                else if (k === Qt.Key_PageUp) root.mark(Math.max(0, i - 8), true)
                else if (t && k === Qt.Key_Home) root.mark(0, true)
                else if (t && k === Qt.Key_End) root.mark(todo.count - 1, true)
                else if (t && k === Qt.Key_Space) NotebookState.toggle(t.id)
                else if (t && k === Qt.Key_Delete) root.drop(t)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (t) root.edit(t); else { var w = text; text = ""; NotebookState.add(w); if (todo.count) bar.bring(0) } }
                else if (k === Qt.Key_Tab) { if (NotebookState.notes.length) strip.forceActiveFocus(); else root.fresh() }
                else if (k === Qt.Key_Backtab) { if (NotebookState.notes.length) page.forceActiveFocus(); else root.fresh() }
                else if (ctrl && k === Qt.Key_N) root.fresh()
                else if (ctrl && k === Qt.Key_Z && (t || !input.canUndo)) root.back()
                else e.accepted = false
            }
        }
        ListView {
            id: todo
            anchors { left: field.left; right: field.right } y: field.y + field.height + 10; height: foot.y - 12 - y
            clip: true; spacing: 3; boundsBehavior: Flickable.StopAtBounds; snapMode: ListView.SnapToItem; currentIndex: -1
            model: ScriptModel { values: NotebookState.todos; comparisonMode: ObjectComparison.Identity }
            onCountChanged: if (!count) root.held = false
            HoverHandler { onHoveredChanged: if (!hovered && !root.held && !root.editing) todo.currentIndex = -1 }
            // the light glides to where the marked row stands, or will stand when the rows have moved
            highlightFollowsCurrentItem: false
            Rectangle { id: light
                readonly property Item on: todo.currentItem
                property real goal: 0
                property real tall: Theme.cfs(31)
                Binding { target: light; property: "goal"; value: light.on ? light.on.seat : 0; when: !!light.on; restoreMode: Binding.RestoreNone }
                Binding { target: light; property: "tall"; value: light.on ? light.on.height : 0; when: !!light.on; restoreMode: Binding.RestoreNone }
                parent: todo.contentItem; z: -1; width: todo.width; y: goal; height: tall; radius: Theme.radiusSm
                color: Theme.tint(Theme.accent, 0.16); border.color: Theme.accent; border.width: 1
                opacity: on ? 1 : 0
                Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 140 } }
                Behavior on y { enabled: panel.calm && light.opacity > 0; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on height { enabled: panel.calm && light.opacity > 0; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            add: Transition { enabled: panel.calm; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 } }
            remove: Transition { enabled: panel.calm; NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
            displaced: Transition { id: shove; enabled: panel.calm
                SequentialAnimation {
                    PropertyAction { property: "dest"; value: shove.ViewTransition.destination.y }
                    PropertyAction { property: "goes"; value: true }
                    ParallelAnimation { NumberAnimation { property: "y"; duration: Motion.pace(240); easing.type: Easing.InOutCubic } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
                    PropertyAction { property: "goes"; value: false }
                } }
            move: Transition { id: walk; enabled: panel.calm; PropertyAction { property: "y"; value: walk.ViewTransition.destination.y } }      // it has faded and stands there at once; without this the others would jump
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                property real dest: 0
                property bool goes: false
                readonly property real seat: goes ? dest : y
                readonly property bool active: ListView.isCurrentItem
                readonly property bool edits: root.editing === modelData
                readonly property bool done: { NotebookState.turn; return modelData.done }
                width: todo.width; height: Math.max(Theme.cfs(31), (edits ? change.height : words.implicitHeight) + 12)
                Item { id: body; anchors.fill: parent
                opacity: NotebookState.parting && NotebookState.ticked.indexOf(row.modelData) >= 0 ? 0 : 1; Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 90 + 90 * body.opacity } }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: if (ptr.moved(this, mouseX, mouseY)) root.mark(row.index)
                    onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y) && !row.active) root.mark(row.index) }
                    onClicked: if (root.editing) root.finish(); else NotebookState.toggle(row.modelData.id)
                }
                // its moon fills when it is done
                Rectangle { id: moon; x: 10; anchors.verticalCenter: parent.verticalCenter; width: Theme.cfs(13); height: width; radius: width / 2; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.85); border.width: 1.2
                    Rectangle { anchors.centerIn: parent; width: parent.width; height: width; radius: width / 2; color: Theme.gold; opacity: row.done ? 1 : 0; scale: row.done ? 1 : 0.4
                        Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 160 } }
                        Behavior on scale { enabled: panel.calm; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } } }
                Text { id: words; textFormat: Text.PlainText
                    anchors { left: moon.right; leftMargin: 10; right: tools.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    text: { NotebookState.turn; return row.modelData.text } visible: !row.edits; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignLeft
                    color: row.done ? Theme.textSecondary : Theme.moonstone; font.strikeout: row.done; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
                    Behavior on color { enabled: panel.calm; ColorAnimation { duration: 160 } }
                }
                Loader { id: change
                    anchors { left: words.left; right: words.right; verticalCenter: parent.verticalCenter }
                    active: row.edits; focus: true
                    sourceComponent: TextEdit {
                        wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                        color: Theme.moonstone; selectionColor: Theme.tint(Theme.gold, 0.5); font.family: Theme.fontSans; font.pixelSize: Theme.textMD
                        Component.onCompleted: { text = row.modelData.text; cursorPosition = length; forceActiveFocus() }
                        onTextChanged: if (activeFocus) NotebookState.write("todos", row.modelData.id, text)
                        onActiveFocusChanged: if (!activeFocus) root.finish()
                        Keys.onPressed: function(e) {
                            var k = e.key
                            e.accepted = true
                            if (k === Qt.Key_Escape) root.finish(true)
                            else if (k === Qt.Key_Tab || k === Qt.Key_Backtab || (k === Qt.Key_Return || k === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) root.finish()
                            else e.accepted = false
                        }
                    }
                }
                Row { id: tools
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    RowTool { on: row.active && !row.edits; sign: "\ue3c9"; onAct: root.edit(row.modelData) }
                    RowTool { on: row.active && !row.edits; sign: "\ue5cd"; tint: Theme.rose; onAct: root.drop(row.modelData) }
                }
                }
            }
        }
        SoftEdges { id: low; view: todo }
        ScrollMark { id: bar; view: todo; edge: low.reach }
        Quiet { anchors.centerIn: todo; text: Config.t("notebook.noTodo"); opacity: todo.count ? 0 : 1; Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 180 } } }

        Rectangle { x: panel.mid; y: lh.y + 8; width: 1; height: foot.y - 12 - y; color: Theme.tint(Theme.gold, 0.22) }

        // ── right page: notes ──
        Head { id: rh; x: panel.mid + 20; y: 18; seed: 47; text: Config.t("notebook.notes") }
        Row { anchors { right: strip.right; verticalCenter: rh.verticalCenter } spacing: 6
            SelButton { size: 22; quiet: true; tint: Theme.rose; enabled: root.at >= 0; opacity: root.at >= 0 ? 1 : 0; Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 140 } }
                label: Config.t("notebook.delete"); onAct: root.dropNote() }
            SelButton { size: 22; label: Config.t("notebook.new"); onAct: root.fresh() }
        }
        ListView {
            id: strip
            readonly property int step: Theme.cfs(108) + 4
            x: rh.x; y: field.y; width: panel.width - panel.pad - x; height: field.height
            orientation: ListView.Horizontal; spacing: 4; clip: true; boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: NotebookState.notes; comparisonMode: ObjectComparison.Identity }
            NumberAnimation { id: roll; target: strip; property: "contentX"; duration: 180; easing.type: Easing.OutCubic }
            onMovementStarted: roll.stop()
            WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: function(w) { root.step((w.angleDelta.y || w.angleDelta.x) > 0 ? -1 : 1) } }
            add: Transition { enabled: panel.calm; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 } }
            remove: Transition { enabled: panel.calm; NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
            displaced: Transition { enabled: panel.calm; NumberAnimation { property: "x"; duration: Motion.pace(220); easing.type: Easing.InOutCubic } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
            Keys.onPressed: function(e) {
                var k = e.key, ctrl = e.modifiers & Qt.ControlModifier
                e.accepted = true
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Left) root.step(-1)
                else if (k === Qt.Key_Right) root.step(1)
                else if (k === Qt.Key_Delete) root.dropNote()
                else if (k === Qt.Key_Tab || k === Qt.Key_Down || k === Qt.Key_Return || k === Qt.Key_Enter) { turn.now(); page.forceActiveFocus() }
                else if (k === Qt.Key_Backtab || k === Qt.Key_Up) field.take()
                else if (ctrl && k === Qt.Key_N) root.fresh()
                else if (ctrl && k === Qt.Key_Z) root.back()
                else e.accepted = false
            }
            delegate: Item {
                id: tab
                required property var modelData
                readonly property bool on: root.note === modelData.id
                width: strip.step - 4; height: strip.height
                Text { textFormat: Text.PlainText; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight
                    text: { NotebookState.turn; return root.title(tab.modelData.text) } color: tab.on ? Theme.gold : over.containsMouse ? Theme.moonstone : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } } }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.pick(tab.modelData.id); page.forceActiveFocus() } }
            }
            // the light under the chosen one; with the keys on it, it goes round it
            Rectangle {
                parent: strip.contentItem; z: -1; width: strip.step - 4; height: strip.height; radius: Theme.radiusSm; x: Math.max(0, root.at) * strip.step
                color: Theme.tint(Theme.accent, 0.16); border.color: Theme.accent; border.width: 1; opacity: strip.activeFocus && root.at >= 0 ? 1 : 0
                Behavior on x { enabled: panel.calm; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 140 } }
            }
            Rectangle {
                parent: strip.contentItem; y: strip.height - 2; width: strip.step - 20; height: 2; radius: 1; x: Math.max(0, root.at) * strip.step + 8
                color: Theme.gold; opacity: root.at >= 0 && !strip.activeFocus ? 0.9 : 0
                Behavior on x { enabled: panel.calm; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 140 } }
            }
        }
        SoftEdges { id: far; view: strip; across: true }
        Flickable {
            id: flick
            x: strip.x; y: todo.y; width: strip.width; height: todo.height; clip: true; contentHeight: Math.max(height, page.implicitHeight + 12); boundsBehavior: Flickable.StopAtBounds
            opacity: turn.light; transform: Translate { x: turn.dx }
            TextEdit {
                id: page
                x: 8; width: flick.width - 16; height: Math.max(flick.height, implicitHeight); wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; enabled: root.note !== ""
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; selectionColor: Theme.tint(Theme.gold, 0.5)
                onTextChanged: if (root.read !== "") NotebookState.write("notes", root.read, text)
                onCursorRectangleChanged: { var c = cursorRectangle; if (!activeFocus) return; if (c.y < flick.contentY) flick.contentY = c.y; else if (c.y + c.height > flick.contentY + flick.height) flick.contentY = c.y + c.height - flick.height }
                Keys.onPressed: function(e) {
                    var k = e.key, ctrl = e.modifiers & Qt.ControlModifier
                    turn.now(); e.accepted = true                       // what is typed belongs to the note one has turned to
                    if (k === Qt.Key_Escape) root.close()
                    else if (k === Qt.Key_Tab) field.take()
                    else if (k === Qt.Key_Backtab) strip.forceActiveFocus()
                    else if (ctrl && k === Qt.Key_N) root.fresh()
                    else if (ctrl && k === Qt.Key_Z && !canUndo) root.back()
                    else e.accepted = false
                }
            }
            Quiet { x: 8; visible: root.read !== "" && page.length === 0 && page.preeditText === ""; text: Config.t("notebook.write"); opacity: 0.8 }
        }
        SoftEdges { view: flick }
        ScrollMark { view: flick }
        MouseArea { anchors.fill: flick; enabled: root.at < 0; visible: enabled; cursorShape: Qt.PointingHandCursor; onClicked: root.fresh()
            Quiet { anchors.centerIn: parent; text: Config.t("notebook.noNote") } }

        // what the keys do here; after deleting for a while the way back
        Item {
            id: foot
            x: panel.pad; width: panel.width - 2 * panel.pad; height: Theme.cfs(22); y: panel.height - 16 - height
            // one line for all it may say: the old words go, then the new ones come
            property string shows: "hint"
            property real clear: 1
            readonly property string what: root.said ? "gone" : NotebookState.failed ? "failed" : "hint"
            readonly property string hint: Config.t("notebook.hint" + root.place)
            function say() { shows = what; hints.text = hint; if (root.said) back.last = root.said }
            function speak() { if (panel.calm) trade.restart(); else { trade.stop(); clear = 1; say() } }
            onWhatChanged: speak()
            onHintChanged: if (shows === "hint") speak(); else hints.text = hint
            Connections { target: root; function onSaidChanged() { if (root.said) foot.speak() } }
            Component.onCompleted: say()
            SequentialAnimation { id: trade
                NumberAnimation { target: foot; property: "clear"; to: 0; duration: 90 }
                ScriptAction { script: foot.say() }
                NumberAnimation { target: foot; property: "clear"; to: 1; duration: 180 }
            }
            Text { id: hints; textFormat: Text.PlainText
                anchors.centerIn: parent; opacity: foot.shows === "hint" ? foot.clear : 0
                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
            Quiet { anchors.centerIn: parent; text: Config.t("notebook.failed"); color: Theme.rose; font.pixelSize: Theme.textSM; opacity: foot.shows === "failed" ? foot.clear : 0 }
            Row {
                id: back
                property var last: null
                anchors.centerIn: parent; spacing: 12; enabled: !!root.said; opacity: foot.shows === "gone" ? foot.clear : 0; visible: opacity > 0
                Quiet { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Theme.textSM; width: Math.min(implicitWidth, foot.width * 0.6); elide: Text.ElideRight
                    text: !back.last ? "" : back.last.items.length > 1 ? Config.t("notebook.goneMany").replace("%1", back.last.items.length) : Config.t("notebook.gone").replace("%1", function() { return root.title(back.last.items[0][1].text) }) }
                SelButton { size: 20; label: Config.t("notebook.back"); onAct: root.back() }
            }
        }
    }
}
