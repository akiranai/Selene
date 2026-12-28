import "."
import "../search-logic.js" as Search
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// The map of shortcuts: every key of hyprland.lua (BindingModel) on one plate over the lake. Typing lights up what fits, by its words
// or by its keys ("super c"); the rest only grows dim, so that nothing moves. Ctrl+E changes them in the settings, Esc closes.
// Opened by the `shortcuts` IPC (SUPER+H).
PanelWindow {
    id: root
    visible: panel.there
    property bool shown: false
    property bool gave: false        // made room for another window: its card goes at once
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:shortcuts"

    // what stands on a key, by its name in hyprland.lua; from \ue000 on it is a sign of the icon font
    readonly property var faces: ({ SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: Config.t("shortcuts.key-shift"), SPACE: Config.t("shortcuts.key-space"), PRINT: Config.t("shortcuts.key-print"),
        TAB: "Tab", RETURN: "↵", ESCAPE: "Esc", LEFT: "←", RIGHT: "→", UP: "↑", DOWN: "↓", GRAVE: "`", COMMA: ",", PERIOD: ".", SEMICOLON: ";", MINUS: "-", EQUAL: "=", SLASH: "/", APOSTROPHE: "'",
        XF86AUDIOPLAY: "\uf137", XF86AUDIOPAUSE: "\uf137", XF86AUDIOSTOP: "\ue047", XF86AUDIONEXT: "\ue044", XF86AUDIOPREV: "\ue045", XF86AUDIORAISEVOLUME: "\ue050", XF86AUDIOLOWERVOLUME: "\ue04d",
        XF86AUDIOMUTE: "\ue04f", XF86AUDIOMICMUTE: "\ue02b", XF86MONBRIGHTNESSUP: "\ue1ac", XF86MONBRIGHTNESSDOWN: "\ue1ad" })
    readonly property var held: ({ SUPER: ["super", "logo", "meta"], SHIFT: ["shift", "maj"], CTRL: ["ctrl", "control"], ALT: ["alt"] })
    function face(k) { return faces[k.toUpperCase()] || k }

    // one row for one action: a second key for the same one, with the same keys held, stands beside the first. n: how many shortcuts it tells of
    readonly property var rows: {
        var out = [], seen = ({})
        BindingModel.bindings.forEach(function(b) {
            var words = BindingModel.label(b), id = [b.category, b.mods, words].join("|"), f = face(b.key), r = seen[id], known = r && r.keys.indexOf(f) >= 0
            if (!r || !known && r.keys.length > 1) out.push(r = seen[id] = { cat: b.category, words: words, plain: Search.fold(words), mods: b.mods, keys: [], names: [], n: 0 })
            if (!known) r.keys.push(f)
            r.n++; r.names.push(Search.fold(b.key), Search.fold(f))
        })
        return out
    }
    // the groups shared out so that the columns are about equally long
    readonly property var columns: {
        var cols = [], order = BindingModel.categoryOrder
        for (var i = 0; i < panel.count; i++) cols.push({ tall: 0, parts: [] })
        order.map(function(c) { return { cat: c, rows: rows.filter(function(r) { return r.cat === c }) } }).filter(function(p) { return p.rows.length })
            .sort(function(a, b) { return b.rows.length - a.rows.length })
            .forEach(function(p) { var c = cols.reduce(function(a, b) { return b.tall < a.tall ? b : a }); c.parts.push(p); c.tall += p.rows.length + 2 })
        function at(p) { return order.indexOf(p.cat) }
        cols = cols.filter(function(c) { return c.parts.length }).map(function(c) { return c.parts.sort(function(a, b) { return at(a) - at(b) }) })
        return cols.sort(function(a, b) { return at(a[0]) - at(b[0]) })
    }

    // what is asked for: "super c" wants these keys, other words must stand in the name of the action
    readonly property var asked: Search.fold(field.text).split(/[\s+]+/).filter(function(w) { return w })
    function holds(w, mods) { return w.length > 2 && mods.some(function(m) { return held[m].some(function(n) { return n.indexOf(w) === 0 }) }) }
    readonly property bool byKeys: asked.some(function(w) { return holds(w, Object.keys(held)) })
    function fits(r) {
        return asked.every(function(w) {
            return holds(w, r.mods) || r.names.some(function(n) { return n === w || w.length > 2 && n.indexOf(w) === 0 })
                || (w.length > 1 ? r.plain.indexOf(w) >= 0 : !byKeys && (" " + r.plain).indexOf(" " + w) >= 0)
        })
    }
    readonly property int hits: rows.filter(fits).reduce(function(n, r) { return n + r.n }, 0)
    onAskedChanged: {
        if (!view.interactive || !asked.length) return
        var top = -1
        columns.forEach(function(c) { var y = 0; c.forEach(function(p) { y += panel.head; p.rows.forEach(function(r) { if ((top < 0 || y < top) && fits(r)) top = y; y += panel.line }); y += panel.air }) })
        if (top >= 0) bar.reveal(top - panel.head, top + panel.line * 2)
    }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void { root.shown ? root.close() : root.openMap() }
        function open(): void { root.openMap() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "shortcuts" && root.shown) { root.gave = true; root.close() } }
    }
    function openMap() {
        gave = false; ModalState.requestOpen("shortcuts")
        if (!panel.there) { field.text = ""; view.contentY = 0 }
        shown = true; field.take()
    }
    function close() { if (!shown) return; ModalState.released("shortcuts"); shown = false }
    function change() { close(); Quickshell.execDetached(["sh", "-c", "timeout 3 qs ipc -c selene call settings find control.chapShortcutsName"]) }

    component Cap: Rectangle {
        property string face
        property bool main: false
        readonly property bool sign: face >= "\ue000" && face < "\uf900"
        height: Theme.cfs(20); width: Math.max(height, on.implicitWidth + Theme.cfs(11)); radius: 5
        color: Theme.tint(Theme.void_, 0.6); border.width: 1; border.color: Theme.tint(main ? Theme.gold : Theme.moonstone, main ? 0.65 : 0.22)
        Text { id: on; textFormat: Text.PlainText
            anchors.centerIn: parent; text: parent.face; color: parent.main ? Theme.moonstone : Theme.textSecondary
            font.family: parent.sign ? "Material Symbols Outlined" : Theme.fontSans; font.pixelSize: parent.sign ? Theme.cfs(14) : Theme.textSM; font.weight: parent.sign ? Font.Normal : Font.Medium
        }
    }

    MouseArea { anchors.fill: parent; onClicked: root.close() }
    Sheet {
        id: panel
        shown: root.shown; atOnce: root.gave
        readonly property int pad: 28
        readonly property int gap: 40                         // between two columns
        readonly property int head: Theme.cfs(27)             // the name of a group
        readonly property int line: Theme.cfs(26)
        readonly property int air: Theme.cfs(14)              // between two groups
        readonly property real most: root.width / scale - 80 - 2 * pad + gap
        readonly property int count: Math.max(1, Math.min(3, Math.floor(most / (Theme.cfs(300) + gap))))
        readonly property int one: Math.min(Theme.cfs(360), Math.floor(most / count) - gap)
        width: count * (one + gap) - gap + 2 * pad; height: view.y + view.height + 14 + foot.height + 16; radius: Theme.radius
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
        scale: Theme.menuScale("shortcuts")

        Row { id: title
            x: panel.pad; y: 20; spacing: 8
            Glint { visible: Ornaments.engraved; size: 8; seed: 61; anchors.verticalCenter: parent.verticalCenter }
            Text { id: name; textFormat: Text.PlainText
                text: (Ornaments.engraved ? "" : "✧ ") + Config.t("shortcuts.title")
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight
            }
            Text { textFormat: Text.PlainText
                anchors.baseline: name.baseline; leftPadding: 10
                text: !root.asked.length ? Config.t("shortcuts.count").replace("%1", BindingModel.bindings.length) : root.hits ? Config.t("shortcuts.found").replace("%1", root.hits).replace("%2", BindingModel.bindings.length) : Config.t("misc.noMatch")
                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
            }
        }
        SelField { id: field
            anchors { right: parent.right; rightMargin: panel.pad; verticalCenter: title.verticalCenter }
            width: Math.min(panel.one, panel.width - title.width - 3 * panel.pad)
            hint: Config.t("shortcuts.searchPlaceholder")
            onKeys: function(e) {
                var k = e.key
                e.accepted = true
                if (k === Qt.Key_Escape) { if (text !== "") text = ""; else root.close() }
                else if (k === Qt.Key_E && e.modifiers & Qt.ControlModifier) root.change()
                else if (k === Qt.Key_Down) bar.by(3 * panel.line)
                else if (k === Qt.Key_Up) bar.by(-3 * panel.line)
                else if (k === Qt.Key_PageDown) bar.by(view.height * 0.8)
                else if (k === Qt.Key_PageUp) bar.by(view.height * -0.8)
                else e.accepted = false
            }
        }

        Flickable { id: view
            x: panel.pad; y: title.y + title.height + 20; width: panel.width - 2 * panel.pad
            height: Math.max(panel.line * 4, Math.min(contentHeight, Math.round(root.height * 0.94 / panel.scale) - y - foot.height - 30))
            contentHeight: map.height; interactive: contentHeight > height; clip: interactive; boundsBehavior: Flickable.StopAtBounds
            Row { id: map
                spacing: panel.gap
                Repeater {
                    model: root.columns
                    Column { id: col
                        required property var modelData
                        property real words: Theme.cfs(120)          // from where they stand: behind the longest keys of this column
                        width: panel.one; spacing: panel.air
                        Repeater {
                            model: col.modelData
                            Column { id: part
                                required property var modelData
                                width: panel.one
                                Item {
                                    width: parent.width; height: panel.head
                                    opacity: part.modelData.rows.some(root.fits) ? 1 : 0.3
                                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                                    Text { textFormat: Text.PlainText
                                        text: Config.t("shortcuts.cat-" + part.modelData.cat); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.DemiBold; font.letterSpacing: 1
                                    }
                                    Rectangle { y: Theme.cfs(18); width: parent.width; height: 1
                                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.tint(Theme.gold, 0.5) } GradientStop { position: 1; color: Theme.tint(Theme.gold, 0) } } }
                                }
                                Repeater {
                                    model: part.modelData.rows
                                    Item { id: row
                                        required property var modelData
                                        width: panel.one; height: panel.line
                                        opacity: root.fits(modelData) ? 1 : 0.2
                                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                                        Row {
                                            onWidthChanged: col.words = Math.max(col.words, width + Theme.cfs(14))
                                            anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                            Repeater { model: row.modelData.mods; Cap { required property string modelData; face: root.face(modelData) } }
                                            Repeater { model: row.modelData.keys; Row { id: key
                                                required property string modelData
                                                required property int index
                                                spacing: 4
                                                Text { visible: key.index > 0; anchors.verticalCenter: parent.verticalCenter; text: "/"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
                                                Cap { main: true; face: key.modelData }
                                            } }
                                        }
                                        Text { textFormat: Text.PlainText
                                            x: col.words; width: parent.width - x; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                                            text: row.modelData.words; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Text { textFormat: Text.PlainText
            anchors.centerIn: view; visible: root.rows.length === 0; text: Config.t("misc.noMatch"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
        }
        SoftEdges { view: view }
        ScrollMark { id: bar; view: view }

        Item { id: foot
            x: panel.pad; y: view.y + view.height + 14; width: view.width; height: edit.height
            Text { textFormat: Text.PlainText
                anchors.centerIn: parent; text: Config.t(view.interactive ? "shortcuts.hintScroll" : "shortcuts.hint")
                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
            SelButton { id: edit; anchors.right: parent.right; quiet: true; label: Config.t("shortcuts.footerEdit"); onAct: root.change() }
        }
    }
}
