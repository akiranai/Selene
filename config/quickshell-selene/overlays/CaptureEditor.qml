import "."
import ".."
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../capture-logic.js" as Logic

// CaptureEditor — draws on a captured picture: arrow, frame, pen, marker, text, numbers, blur, hide.
// The marks live in picture pixels on `page`, which is what gets saved; the view only scales it.
// The picture hangs in a painted frame, its tools lie on a small window at the foot of the screen.
PanelWindow {
    id: root
    readonly property string path: CaptureState.editing
    property string held: ""               // stays while the window closes
    readonly property bool shown: path !== ""
    readonly property bool aside: shown && ModalState.active !== "" && ModalState.active !== "capture-editor"     // another menu is up: the marks wait underneath
    onAsideChanged: if (shown && !aside) keys.forceActiveFocus()
    readonly property bool there: shown && !aside && photo.status !== Image.Loading
    visible: shown && !aside || frame.there
    onVisibleChanged: if (!visible && !shown) { held = ""; marks = []; undone = [] }
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown && !aside ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:capture-editor"
    mask: Region { width: root.shown ? root.width : 0; height: root.shown ? root.height : 0 }

    readonly property var tools: [
        { key: "arrow", cp: 0xf8ce, k: "A" }, { key: "box", cp: 0xe3c6, k: "R" }, { key: "pen", cp: 0xe746, k: "P" }, { key: "marker", cp: 0xe6d1, k: "M" },
        { key: "text", cp: 0xe264, k: "T" }, { key: "number", cp: 0xe400, k: "N" }, { key: "blur", cp: 0xe3a5, k: "B" }, { key: "hide", cp: 0xe8f5, k: "H" } ]
    readonly property var inks: ["gold", "#ff5d73", "#58d68d", "#5bc8ff", "#ffffff", "#0b0f24"]
    property string tool: "arrow"
    property int inkAt: 0
    readonly property color ink: Theme.hue(inks[inkAt])
    property int weight: 2                 // 1 thin, 2 normal, 3 bold
    property var marks: []                 // [{t, x1, y1, x2, y2, pts, text, n, c, s}] in picture pixels
    property var undone: []
    property var draft: null               // the mark being drawn
    property bool saving: false
    readonly property bool dirty: marks.length > 0
    Binding { target: CaptureState; property: "unsaved"; value: root.shown && root.dirty }
    property bool ask: false               // close, although something is drawn?
    // strokes keep the same look on small and huge pictures
    readonly property real unit: Math.max(Math.min(1, 2 / stage.k), Math.sqrt(page.width * page.height) / 700)

    onPathChanged: if (path) {
        held = path; marks = []; undone = []; draft = null; ask = false; tool = "arrow"; typing.visible = false
        if (ModalState.active !== "capture-editor") ModalState.requestOpen("capture-editor")
        keys.forceActiveFocus()
    }
    // another picture waits (CaptureState.next): first a word about this one
    Connections { target: CaptureState; function onNextChanged() { if (CaptureState.next !== "") { root.commitText(); root.ask = true } } }
    function close() {
        var n = CaptureState.next; CaptureState.next = ""       // the question stays while the window goes
        if (n !== "") { ask = false; CaptureState.editing = n; return }
        CaptureState.editing = ""; ModalState.released("capture-editor")
    }
    function leave() { commitText(); if (dirty && !ask) ask = true; else close() }
    function goOn() { ask = false; CaptureState.next = ""; keys.forceActiveFocus() }
    function add(m) { marks = marks.concat([m]); undone = [] }
    function undo() { if (!marks.length) return; undone = undone.concat([marks[marks.length - 1]]); marks = marks.slice(0, -1) }
    function redo() { if (!undone.length) return; marks = marks.concat([undone[undone.length - 1]]); undone = undone.slice(0, -1) }
    function commitText() {
        if (!typing.visible) return
        var t = typing.text.trim(); typing.visible = false
        if (t) add({ t: "text", x1: typing.px, y1: typing.py, text: t, c: String(ink), s: weight })
        keys.forceActiveFocus()
    }
    // writes a new picture beside the first one, which stays as it was. Nothing drawn: the first one is copied, no second one is made
    function save() {
        commitText(); if (saving || !shown) return
        var size = page.width + "x" + page.height
        function done(file, size) { Quickshell.execDetached(["bash", CaptureState.script, "file", file, size]); root.close(); CaptureState.result = { kind: "picture", path: file } }
        if (!dirty) { done(path, ""); return }
        saving = true
        var out = path.replace(/(-edit\d*)?\.(png|jpe?g|webp|bmp|gif|avif|jxl|tiff?)$/i, "") + "-edit" + (Date.now() % 100000) + ".png"
        if (!paper.grabToImage(function(r) {
            root.saving = false
            if (r.saveToFile(out)) done(out, size); else CaptureState.result = { kind: "error", text: Config.t("capture.failed") }
        }, Qt.size(paper.nw, paper.nh))) { saving = false; CaptureState.result = { kind: "error", text: Config.t("capture.failed") } }
    }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "capture-editor" && root.shown && !root.dirty) CaptureState.editing = "" } }

    Rectangle {
        anchors.fill: parent; color: Theme.tint(Theme.void_, 0.84); opacity: frame.p
        MouseArea {                        // a click beside it closes; a line that was begun beside it does not
            anchors.fill: parent; property point from
            onPressed: function(e) { from = Qt.point(e.x, e.y) }
            onClicked: function(e) { if (Math.abs(e.x - from.x) + Math.abs(e.y - from.y) > 5) return; if (root.ask) root.goOn(); else root.leave() }
        }
    }

    component Mark: Item {
        id: mk
        property var m: null
        anchors.fill: parent
        readonly property real lw: m ? root.unit * [2, 3.5, 6][(m.s || 2) - 1] : 1
        readonly property var r: m && m.x2 !== undefined ? Logic.rect(m.x1, m.y1, m.x2, m.y2, page.width, page.height) : { x: 0, y: 0, w: 0, h: 0 }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            visible: !!mk.m && (mk.m.t === "arrow" || mk.m.t === "pen" || mk.m.t === "marker")
            opacity: mk.m && mk.m.t === "marker" ? 0.42 : 1
            ShapePath {
                strokeColor: mk.m ? mk.m.c : "white"; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin
                strokeWidth: mk.lw * (mk.m && mk.m.t === "marker" ? 5 : 1); capStyle: mk.m && mk.m.t === "marker" ? ShapePath.FlatCap : ShapePath.RoundCap
                PathPolyline {
                    path: {
                        var m = mk.m; if (!m) return []
                        if (m.t === "pen" || m.t === "marker") return m.pts.map(function(p) { return Qt.point(p.x, p.y) })
                        if (m.t !== "arrow") return []
                        var h = Logic.arrowHead(m.x1, m.y1, m.x2, m.y2, mk.lw * 5), e = Qt.point(m.x2, m.y2)
                        return [Qt.point(m.x1, m.y1), e, Qt.point(h[0].x, h[0].y), e, Qt.point(h[1].x, h[1].y)]
                    }
                }
            }
        }
        Rectangle { visible: !!mk.m && (mk.m.t === "box" || mk.m.t === "hide"); x: mk.r.x; y: mk.r.y; width: mk.r.w; height: mk.r.h; radius: mk.m && mk.m.t === "box" ? mk.lw * 1.5 : 0
                    color: mk.m && mk.m.t === "hide" ? "#0b0f24" : "transparent"; border.color: mk.m ? mk.m.c : "white"; border.width: mk.m && mk.m.t === "box" ? mk.lw : 0 }
        // blur = big blocks of the picture itself
        ShaderEffectSource {
            visible: !!mk.m && mk.m.t === "blur" && mk.r.w > 1 && mk.r.h > 1
            x: mk.r.x; y: mk.r.y; width: mk.r.w; height: mk.r.h; sourceItem: visible ? photo : null; smooth: false
            readonly property real block: Math.max(1, 14 * root.unit || 1)      // no picture yet: no size yet
            sourceRect: Qt.rect(x, y, width, height); textureSize: Qt.size(Math.max(1, Math.round(width / block)), Math.max(1, Math.round(height / block)))
        }
        Text { visible: !!mk.m && mk.m.t === "text"; x: mk.m ? mk.m.x1 || 0 : 0; y: mk.m ? mk.m.y1 || 0 : 0; text: mk.m && mk.m.text || ""; textFormat: Text.PlainText; color: mk.m ? mk.m.c : "white"
               style: Text.Outline; styleColor: Qt.color(mk.m ? mk.m.c : "white").hslLightness < 0.3 ? "#ccffffff" : "#cc0b0f24"
               font.family: Theme.fontSans; font.weight: Font.DemiBold; font.pixelSize: root.textSize(mk.m ? mk.m.s : 2) }
        Rectangle { visible: !!mk.m && mk.m.t === "number"; width: root.textSize(mk.m ? mk.m.s : 2) * 1.7; height: width; radius: width / 2; x: (mk.m ? mk.m.x1 || 0 : 0) - width / 2; y: (mk.m ? mk.m.y1 || 0 : 0) - height / 2
                    color: mk.m ? mk.m.c : "white"
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: mk.m && mk.m.n || ""; color: Qt.color(parent.color).hslLightness < 0.3 ? "#ffffff" : "#0b0f24"; font.family: Theme.fontSans; font.weight: Font.Bold; font.pixelSize: parent.width * 0.58 } }
    }
    function textSize(s) { return Math.round(unit * [13, 18, 28][(s || 2) - 1]) }

    Sheet {
        id: frame
        readonly property int edge: 11
        readonly property real most: Math.min((root.width - 140) / Math.max(1, page.width), (bar.y - 90) / Math.max(1, page.height))
        shown: root.there; atOnce: root.aside
        width: Math.round(stage.width) + 2 * edge; height: Math.round(stage.height) + 2 * edge
        x: Math.round((root.width - width) / 2); y: Math.round(24 + (bar.y - 24 - height) / 2)
        radius: 6; plate: Theme.void_
        Item {
            id: stage
            // as large as it is, or as the screen allows; very small ones larger, to be drawn on
            readonly property real k: frame.most < 1 ? frame.most : Math.max(1, Math.min(frame.most, Math.floor(Math.min(8, 420 / Math.max(page.width, page.height)))))
            x: frame.edge; y: frame.edge; width: page.width * k; height: page.height * k
            Item {                             // what is saved. It is measured in points of the screen: on a scaled one it is as much larger as is needed for
                id: paper                      // whole points, so that every pixel of the picture stays one pixel; capture.sh cuts the rest away
                readonly property real dots: root.devicePixelRatio || 1
                readonly property int nw: Math.ceil(page.width / dots - 0.001)
                readonly property int nh: Math.ceil(page.height / dots - 0.001)
                scale: stage.k; transformOrigin: Item.TopLeft; width: Math.round(nw * dots); height: Math.round(nh * dots)
                Item {
                    id: page
                    width: Math.max(1, photo.sourceSize.width); height: Math.max(1, photo.sourceSize.height); clip: true
                    Image {
                        id: photo
                        anchors.fill: parent; source: root.held ? "file://" + CaptureState.safe(root.held) : ""
                        asynchronous: true; cache: false; mipmap: true; smooth: stage.k <= 1
                        onStatusChanged: if (status === Image.Error && root.shown) { root.marks = []; CaptureState.next = ""; root.close(); CaptureState.result = { kind: "error", text: Config.t("capture.noPicture") } }
                    }
                    Repeater { model: ScriptModel { values: root.marks } Mark { required property var modelData; m: modelData } }
                    Mark { visible: !!root.draft; m: root.draft }
                }
            }
            MouseArea {                    // a little larger than the picture: one can begin at its very edge
                anchors { fill: parent; margins: -20 }
                enabled: root.shown; cursorShape: root.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
                function px(e) { return Math.max(0, Math.min(page.width, (e.x - 20) / stage.k)) }
                function py(e) { return Math.max(0, Math.min(page.height, (e.y - 20) / stage.k)) }
                onPressed: function(e) {
                    var x = px(e), y = py(e)
                    if (root.ask) { root.goOn(); return }
                    if (typing.visible) { root.commitText(); return }
                    if (root.tool === "text") { typing.px = x; typing.py = y; typing.text = ""; typing.visible = true; typing.forceActiveFocus(); return }
                    if (root.tool === "number") { root.add({ t: "number", x1: x, y1: y, n: root.marks.filter(function(m) { return m.t === "number" }).length + 1, c: String(root.ink), s: root.weight }); return }
                    root.draft = { t: root.tool, x1: x, y1: y, x2: x, y2: y, pts: [{ x: x, y: y }], c: String(root.ink), s: root.weight }
                }
                onPositionChanged: function(e) {
                    if (!root.draft) return
                    var d = Object.assign({}, root.draft), x = px(e), y = py(e)
                    // the marker stays straight (Alt: free), the arrow with Shift
                    if (d.t === "marker" && !(e.modifiers & Qt.AltModifier)) { d.pts = [d.pts[0], { x: x, y: d.pts[0].y }] }
                    else if (d.t === "pen" || d.t === "marker") d.pts = d.pts.concat([{ x: x, y: y }])
                    if (d.t === "arrow" && e.modifiers & Qt.ShiftModifier) { if (Math.abs(x - d.x1) > Math.abs(y - d.y1)) y = d.y1; else x = d.x1 }
                    d.x2 = x; d.y2 = y; root.draft = d
                }
                onReleased: { var d = root.draft; root.draft = null; if (d && (Math.abs(d.x2 - d.x1) + Math.abs(d.y2 - d.y1) > 6 / stage.k || d.pts.length > 4)) root.add(d) }
                onCanceled: root.draft = null
            }
            TextInput {
                id: typing
                property real px: 0
                property real py: 0
                readonly property bool dark: root.ink.hslLightness < 0.3
                visible: false; x: px * stage.k; y: py * stage.k; color: root.ink
                font.family: Theme.fontSans; font.weight: Font.DemiBold; font.pixelSize: Math.max(8, root.textSize(root.weight) * stage.k)
                Rectangle { z: -1; x: -6; y: -4; width: Math.max(48, parent.width + 12); height: parent.height + 8; color: typing.dark ? Theme.tint(Theme.moonstone, 0.7) : Theme.tint(Theme.void_, 0.55); border.color: Theme.gold; border.width: 1; radius: Theme.radiusTab }
                Keys.onPressed: function(e) { if (e.key === Qt.Key_Escape) { visible = false; keys.forceActiveFocus(); e.accepted = true } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.commitText(); e.accepted = true } }
            }
        }
    }

    // ── the tools ──
    Sheet {
        id: bar
        shown: root.there; atOnce: root.aside
        width: Math.max(row.implicitWidth, question.implicitWidth) + 44; height: 60 + words.implicitHeight + 20
        x: Math.round((root.width - width) / 2); y: root.height - height - 26
        radius: Theme.radiusCard; beads: Qt.vector4d(0, 0, 0, 0)
        property string over: ""             // what the mouse is on
        readonly property var now: root.tools.find(function(t) { return t.key === root.tool })
        // the question takes the place of the tools
        property real asks: root.ask ? 1 : 0
        Behavior on asks { enabled: Motion.on && bar.p === 1; NumberAnimation { duration: Motion.pace(270) } }
        readonly property real away: Math.max(0, 1 - 3 * asks)
        readonly property real come: Math.max(0, 1.5 * asks - 0.5)

        component Rule: Rectangle { width: 1; height: 28; color: Theme.tint(Theme.gold, 0.25); anchors.verticalCenter: parent.verticalCenter }
        component Tip: MouseArea {
            property string tip: ""
            signal act()
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: if (containsMouse) bar.over = tip; else if (bar.over === tip) bar.over = ""
            onClicked: { root.commitText(); act() }
        }
        component Seat: Item {               // a round glass
            id: seat
            property int cp: 0
            property string tip: ""
            property bool on: false
            property bool can: true
            signal act()
            width: 44; height: 60; anchors.verticalCenter: parent.verticalCenter
            opacity: can ? 1 : 0.35; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } }
            HouseMoon { anchors.centerIn: parent; radius: 17; glyph: String.fromCodePoint(seat.cp || 32); sel: seat.on ? 1 : touch.containsMouse && seat.can ? 0.5 : 0 }
            Tip { id: touch; anchors.fill: parent; tip: seat.tip; onAct: seat.act() }
        }
        component Ring: Rectangle {          // the chosen one of a group: it glides
            property Item on: null
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            x: on ? on.x + on.width / 2 - 13 : 0; width: 26; height: 26; radius: 13; antialiasing: true; color: "transparent"; border.color: Theme.gold; border.width: 1.5
            Behavior on x { enabled: Motion.on && bar.p === 1; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter; y: 6; height: 60; spacing: 12
            opacity: bar.away; visible: opacity > 0; enabled: !root.ask
            Row { height: 60; Repeater { model: root.tools; Seat { required property var modelData; cp: modelData.cp; on: root.tool === modelData.key; tip: root.named(modelData); onAct: root.tool = modelData.key } } }
            Rule {}
            Item {
                width: 6 * 28; height: 60
                Ring { on: colours.count > root.inkAt ? colours.itemAt(root.inkAt) : null }
                Repeater { id: colours; model: root.inks
                    Item { required property string modelData; required property int index; x: index * 28; width: 28; height: 60
                        Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; antialiasing: true; color: Theme.hue(parent.modelData); border.color: Theme.tint(Theme.moonstone, 0.3); border.width: 1 }
                        Tip { anchors.fill: parent; tip: Config.t("capture.ink") + "  (" + (parent.index + 1) + ")"; onAct: root.inkAt = parent.index } } }
            }
            Rule {}
            Item {
                width: 3 * 28; height: 60
                Ring { on: sizes.count > 2 ? sizes.itemAt(root.weight - 1) : null }
                Repeater { id: sizes; model: 3
                    Item { required property int index; x: index * 28; width: 28; height: 60
                        Rectangle { anchors.centerIn: parent; width: [5, 9, 14][parent.index]; height: width; radius: width / 2; antialiasing: true; color: root.weight === parent.index + 1 ? Theme.moonstone : Theme.textSecondary }
                        Tip { anchors.fill: parent; tip: Config.t("capture.weight") + "  (+  −)"; onAct: root.weight = parent.index + 1 } } }
            }
            Rule {}
            Row { height: 60
                Seat { cp: 0xe166; can: root.marks.length > 0; tip: Config.t("capture.undo"); onAct: root.undo() }
                Seat { cp: 0xe15a; can: root.undone.length > 0; tip: Config.t("capture.redo"); onAct: root.redo() } }
            SelButton { anchors.verticalCenter: parent.verticalCenter; size: 26; on: true; live: !root.saving; label: Config.t("capture.keep"); onAct: root.save() }
            SelButton { anchors.verticalCenter: parent.verticalCenter; size: 26; quiet: true; label: Config.t("capture.close"); onAct: root.leave() }
        }
        Text { textFormat: Text.PlainText
            id: words
            anchors.horizontalCenter: parent.horizontalCenter; y: 64; opacity: bar.away
            text: bar.over || root.named(bar.now) + "      " + Config.t("capture.editHint")
            color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
        }
        Row {
            id: question
            anchors.centerIn: parent; anchors.horizontalCenterOffset: 14 * (1 - bar.come); spacing: 10
            opacity: bar.come; visible: opacity > 0; enabled: root.ask
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; rightPadding: 10; text: Config.t("capture.askClose"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD }
            SelButton { size: 26; on: true; live: !root.saving; label: Config.t("capture.keep"); onAct: root.save() }
            SelButton { size: 26; tint: Theme.rose; label: Config.t("capture.discard"); onAct: root.close() }
            SelButton { size: 26; quiet: true; label: Config.t("capture.goOn"); onAct: root.goOn() }
        }
    }
    function named(t) {
        var more = t.key === "arrow" ? "capture.tipArrow" : t.key === "marker" ? "capture.tipMarker" : ""
        return Config.t("capture.tool-" + t.key) + "  (" + t.k + ")" + (more ? "   ·   " + Config.t(more) : "")
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: function(e) {
            e.accepted = true
            var ctrl = e.modifiers & Qt.ControlModifier, k = e.key, i
            if (k === Qt.Key_Escape) root.leave()
            else if (ctrl && (k === Qt.Key_S || k === Qt.Key_C) || k === Qt.Key_Return || k === Qt.Key_Enter) root.save()
            else if (root.ask) return
            else if (ctrl && k === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) root.redo(); else root.undo() }
            else if (ctrl && k === Qt.Key_Y) root.redo()
            else if (!ctrl && (k === Qt.Key_Plus || k === Qt.Key_Minus)) root.weight = Math.max(1, Math.min(3, root.weight + (k === Qt.Key_Plus ? 1 : -1)))
            else if (!ctrl && (i = "123456".indexOf(e.text)) >= 0 && e.text !== "") root.inkAt = i
            else if (!ctrl) { var u = e.text.toUpperCase(); for (i = 0; i < root.tools.length; i++) if (root.tools[i].k === u) root.tool = root.tools[i].key }
        }
    }
}
