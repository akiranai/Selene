import "."
import ".."
import "../search-logic.js" as Search
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Prisme — the colour of a point on the screen. `prisme pick` IPC (Super+Shift+C) lets the capture tool pick it, on a frozen picture with a
// magnifier; then this card shows it as a small moon with three ways to write it (↵ copies the marked one) and the colours picked before.
// A makes it the accent of the whole desktop (apply-palette.sh passes it on to the programs).
PanelWindow {
    id: root
    visible: panel.there
    // Saving the settings makes the shell stand still for a moment: it waits until the card has gone
    onVisibleChanged: {
        if (visible) return
        if (accent) { Config.lunaison = false; Config.accent = accent; accent = "" ; Quickshell.execDetached(["sh", "-c", "sleep 0.3; exec \"$1\"", "_", Quickshell.shellPath("scripts/apply-palette.sh")]) }
        Config.save(); if (again) { again = false; CaptureState.open("colour") }
    }
    property string accent: ""
    property bool shown: false
    property bool gave: false        // made room for another window: its card goes at once
    property bool again: false       // the key once more: the card goes, then the next colour is picked
    property string hex: "#000000"
    property int mark: 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1  // over the bar too: else the veil cuts the bar's moon in half
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:prisme"

    IpcHandler {
        target: "prisme"
        function pick(): void { if (root.shown) { root.again = true; root.close() } else CaptureState.open("colour") }
        function toggle(): void { root.shown ? root.close() : CaptureState.open("colour") }
    }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "prisme" && root.shown) { root.gave = true; dusk.give(); root.close() } } }
    Connections { target: CaptureState; function onColourPicked(hex) { root.hex = hex; Config.colourHistory = Search.remember(Config.colourHistory, hex, 12); root.show() } }
    PointerSense { id: ptr }
    function show() { gave = false; again = false; mark = 0; ptr.reset(); dusk.fall(); ModalState.requestOpen("prisme"); shown = true; keys.forceActiveFocus() }
    function close() { if (!shown) return; ModalState.released("prisme"); shown = false }
    function copy(i) { Quickshell.execDetached(["wl-copy", "--", ways[i]]); close() }
    function setAccent() { accent = hex; close() }
    readonly property color picked: hex
    readonly property var ways: [hex, "rgb(" + [picked.r, picked.g, picked.b].map(function(v) { return Math.round(v * 255) }).join(", ") + ")",
        "hsl(" + Math.round(Math.max(0, picked.hslHue) * 360) % 360 + ", " + Math.round(picked.hslSaturation * 100) + "%, " + Math.round(picked.hslLightness * 100) + "%)"]
    readonly property int at: Config.colourHistory.indexOf(hex)
    function step(d) { var c = Config.colourHistory[at + d]; if (c) hex = c }

    Dusk { id: dusk; sheet: panel; onAway: root.close() }

    Sheet {
        id: panel
        shown: root.shown; atOnce: root.gave
        readonly property int pad: 24
        readonly property int gap: Theme.cfs(28)          // from one colour picked before to the next
        width: 12 * gap - Theme.cfs(8) + 2 * pad; height: foot.y + foot.height + 18; radius: Theme.radius
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
        readonly property bool calm: Motion.on && root.shown && p === 1

        Item { id: keys
            Keys.onPressed: function(e) {
                var k = e.key
                e.accepted = true
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.copy(root.mark)
                else if (k === Qt.Key_Down || k === Qt.Key_Tab) root.mark = (root.mark + 1) % 3
                else if (k === Qt.Key_Up || k === Qt.Key_Backtab) root.mark = (root.mark + 2) % 3
                else if (k === Qt.Key_Right) root.step(1)
                else if (k === Qt.Key_Left) root.step(-1)
                else if (k === Qt.Key_A) root.setAccent()
                else e.accepted = false
            }
        }
        Row { id: head
            x: panel.pad; y: 18; spacing: 8
            Glint { visible: Ornaments.engraved; size: 8; seed: 53; anchors.verticalCenter: parent.verticalCenter }
            Text { text: Config.t("prisme.title"); textFormat: Text.PlainText; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight }
        }
        // the colour, as a moon
        Rectangle {
            x: panel.pad; y: rows.y; width: rows.height; height: width; radius: width / 2; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.55); border.width: 1
            Rectangle { anchors { fill: parent; margins: 6 } radius: width / 2; color: root.hex; Behavior on color { enabled: panel.calm; ColorAnimation { duration: 180 } } }
        }
        Item { id: rows
            readonly property int row: Theme.cfs(31)
            x: panel.pad + height + 18; y: head.y + head.height + 14; width: panel.width - panel.pad - x; height: 3 * row + 6
            Rectangle {
                width: parent.width; height: rows.row; y: root.mark * (rows.row + 3); radius: Theme.radiusSm; color: Theme.tint(Theme.accent, 0.16); border.color: Theme.accent; border.width: 1
                Behavior on y { enabled: panel.calm; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            Repeater { model: 3
                Item { id: way
                    required property int index
                    y: index * (rows.row + 3); width: rows.width; height: rows.row
                    Text { textFormat: Text.PlainText; x: 12; anchors.verticalCenter: parent.verticalCenter; text: root.ways[way.index]; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textMD }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copy(way.index)
                        onEntered: if (ptr.moved(this, mouseX, mouseY)) root.mark = way.index
                        onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y)) root.mark = way.index } }
                }
            }
        }
        // picked before
        Item { id: past
            readonly property bool any: Config.colourHistory.length > 1
            x: panel.pad; y: rows.y + rows.height + 18; width: parent.width - 2 * panel.pad; height: any ? Theme.cfs(20) : -18; visible: any
            Repeater { model: Config.colourHistory
                Rectangle { id: old
                    required property string modelData
                    required property int index
                    x: index * panel.gap; width: past.height; height: width; radius: width / 2; color: modelData
                    border.color: Theme.tint(Theme.moonstone, over.containsMouse ? 0.8 : 0.3); border.width: 1
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 120 } }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.hex = old.modelData } } }
            Rectangle {      // the ring glides to the chosen one
                x: Math.max(0, root.at) * panel.gap - 4; y: -4; width: past.height + 8; height: width; radius: width / 2; color: "transparent"; border.color: Theme.gold; border.width: 1; opacity: root.at < 0 ? 0 : 1
                Behavior on x { enabled: panel.calm; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
        }
        Row { id: acts
            x: panel.pad; y: past.y + past.height + 20; spacing: 10
            SelButton { size: 26; width: (panel.width - 2 * panel.pad - 10) / 2; on: true; label: Config.t("prisme.copyBtn"); onAct: root.copy(root.mark) }
            SelButton { size: 26; width: (panel.width - 2 * panel.pad - 10) / 2; label: Config.t("prisme.accentBtn"); onAct: root.setAccent() }
        }
        Text { id: foot; textFormat: Text.PlainText
            x: panel.pad; y: acts.y + acts.height + 14; width: panel.width - 2 * panel.pad; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.15
            text: Config.t(past.any ? "prisme.hintMany" : "prisme.hint"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
        }
    }
}
