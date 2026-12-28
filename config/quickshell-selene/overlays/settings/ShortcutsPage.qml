import ".."
import "../.."
import Quickshell
import QtQuick

// Settings · Shortcuts: read from hyprland.lua, edited through rebind (the state is in SeleneControl.qml: ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    property alias searchField: seek.input
    property alias commandField: cmd.input
    property alias labelField: words.input

    Row { width: parent.width; spacing: 8
        Rectangle { id: seek; property alias input: said; property bool stop: true; property bool marked: false
            function press() { said.forceActiveFocus(); said.selectAll() }
            width: parent.width - fresh.width - again.width - 16; height: fresh.height; radius: Theme.radiusSm; color: Theme.indigo; border.color: said.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; color: Theme.accent; font.pixelSize: Theme.cfs(15) }
            TextInput { id: said; anchors { left: parent.left; leftMargin: 32; right: many.left; rightMargin: 8; verticalCenter: parent.verticalCenter } clip: true; selectByMouse: true
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); onTextChanged: ctl.scQuery = text
                Keys.onPressed: function(e) { e.accepted = e.key === Qt.Key_Escape || e.key === Qt.Key_Return || e.key === Qt.Key_Enter; if (!e.accepted) return; if (e.key === Qt.Key_Escape && text) text = ""; else seek.forceActiveFocus() }
                Text { visible: !said.text; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: Config.t("control.shortcutSearchPlaceholder"); color: Theme.tint(Theme.mist, 0.4); font: said.font } }
            Text { id: many; textFormat: Text.PlainText; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: { BindingModel.bindings; ctl.scQuery; return ctl.scVisibleCount() + Config.t("control.bindingsCountSuffix") } color: Theme.cyan; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
        }
        SelButton { id: fresh; label: Config.t("control.shortcutAddNew"); on: ctl.adding; onAct: ctl.adding ? ctl.cancelAdd() : ctl.startAdd() }
        SelButton { id: again; label: Config.t("control.shortcutReset"); tint: Theme.rose; onAct: ctl.ask(Config.t("control.shortcutResetConfirm"), ctl.doReset) }
    }

    // a new one: its keys, its command, its name
    Rectangle { visible: ctl.adding; width: parent.width; height: form.height + 20; radius: Theme.radiusSm; color: Theme.tint(Theme.accent, 0.08); border.color: Theme.accent; border.width: 1
        Column { id: form; x: 10; y: 10; width: parent.width - 20; spacing: 8
            Row { spacing: 8
                Rectangle { id: catcher; property bool stop: true; property bool marked: false
                    function press() { ctl.startAddCapture() }
                    width: Theme.cfs(140); height: cmd.height; radius: Theme.radiusSm; color: Theme.void_; border.color: ctl.addCapturing ? Theme.accent : Theme.panelBorder; border.width: 1
                    Text { textFormat: Text.PlainText; visible: ctl.capKey === ""; anchors.centerIn: parent; text: ctl.addCapturing ? Config.t("control.shortcutPressKey") : Config.t("control.shortcutCaptureKey"); color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
                    Combo { visible: ctl.capKey !== ""; anchors.centerIn: parent; mods: ctl.capMods; mainKey: ctl.capKey }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: catcher.press() } }
                Field { id: cmd; add: true; mono: true; width: form.width - catcher.width - 8; place: Config.t("control.shortcutCmdPlaceholder"); onGiven: function(t) { input.text = t; ctl.confirmAdd() } } }
            Row { spacing: 8
                Field { id: words; add: true; width: form.width - done.width - 8; place: Config.t("control.shortcutDescPlaceholder"); onGiven: function(t) { input.text = t; ctl.confirmAdd() } }
                SelButton { id: done; anchors.verticalCenter: words.verticalCenter; live: ctl.capKey !== "" && cmd.input.text.trim() !== ""; on: live; label: Config.t("control.shortcutAdd"); onAct: ctl.confirmAdd() } }
            Text { textFormat: Text.PlainText; visible: ctl.capConflict !== "" || ctl.capPlain; text: ctl.capPlain ? Config.t("control.shortcutPlain") : Config.t("control.shortcutConflictPrefix") + ctl.capConflict; color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
        }
    }
    Repeater {
        model: BindingModel.categoryOrder
        Column {
            id: group
            required property string modelData
            readonly property var rows: { BindingModel.bindings; ctl.scQuery; return ctl.rowsFor(modelData).map(function(b) { return Object.assign({ id: (b.mods || []).join("+") + "+" + b.key + BindingModel.label(b) }, b) }) }
            visible: rows.length > 0
            width: page.width; spacing: 2
            Head { topPadding: 10; text: Config.t("shortcuts.cat-" + group.modelData) }
            // the same rows stay when one of them changes
            Repeater { model: ScriptModel { values: group.rows; objectProp: "id" }
                Item {
                    id: row
                    required property var modelData
                    readonly property string label: BindingModel.label(modelData)        // the search comes here
                    readonly property bool mine: modelData.editable !== false && modelData.line >= 0
                    readonly property bool editing: mine && ctl.editingLine === modelData.line
                    property bool stop: mine && !editing
                    property bool marked: false
                    function press() { ctl.startEdit(modelData.line) }
                    function erase() { var l = modelData.line; ctl.ask(Config.t("control.shortcutDeletePrefix") + BindingModel.label(modelData) + Config.t("control.shortcutDeleteSuffix"), function() { ctl.deleteLine(l) }) }
                    width: page.width; height: editing ? catching.height + 14 : Math.max(26, Theme.cfs(24))
                    Behavior on height { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.InOutSine } }
                    HoverHandler { id: over }
                    Rectangle { visible: row.editing; anchors.fill: parent; radius: Theme.radiusSm; color: Theme.tint(Theme.accent, 0.10); border.color: Theme.accent; border.width: 1 }
                    Row { visible: !row.editing; spacing: 10; anchors.verticalCenter: parent.verticalCenter
                        Combo { id: combo; anchors.verticalCenter: parent.verticalCenter; mods: row.modelData.mods; mainKey: row.modelData.key }
                        Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, row.width - combo.width - 80); elide: Text.ElideRight; text: BindingModel.label(row.modelData); color: Theme.tint(Theme.moonstone, 0.86); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) } }
                    Row { visible: row.mine && !row.editing; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 6; opacity: over.hovered || row.marked ? 1 : 0.5
                        SelButton { property bool stop: false; quiet: true; pad: 6; label: "✎"; onAct: row.press() }
                        SelButton { property bool stop: false; quiet: true; pad: 6; tint: Theme.rose; label: "✕"; onAct: row.erase() } }
                    // the new combination
                    Column { id: catching; visible: row.editing; spacing: 4; anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        Row { spacing: 8
                            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: BindingModel.label(row.modelData) + "  →"; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            Text { visible: ctl.capKey === ""; anchors.verticalCenter: parent.verticalCenter; text: Config.t("control.shortcutTypeCombo"); color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.italic: true }
                            Combo { visible: ctl.capKey !== ""; anchors.verticalCenter: parent.verticalCenter; mods: ctl.capMods; mainKey: ctl.capKey } }
                        Text { textFormat: Text.PlainText; text: ctl.capPlain ? Config.t("control.shortcutPlain") : ctl.capKey === "" ? Config.t("control.shortcutEscHint") : ctl.capConflict ? Config.t("control.shortcutConflictPrefix") + ctl.capConflict + Config.t("control.shortcutConflictReplace") : Config.t("control.shortcutConfirmHint")
                               color: ctl.capConflict || ctl.capPlain ? Theme.rose : Theme.tint(Theme.mist, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) } }
                }
            }
        }
    }
    Info { topPadding: 8; text: Config.t("control.shortcutInfo") }
}
