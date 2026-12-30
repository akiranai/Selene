import "."
import ".."
import "../screens-logic.js" as Logic
import Quickshell
import Quickshell.Io
import QtQuick

// ScreensPanel — Settings, Screens: the screens as they stand on the desk. Drag them, pick one, change
// it; nothing happens until "Try", which goes back by itself after 15 s unless kept (scripts/screens.py,
// whose timer runs outside the shell). A layout is remembered for each set of screens.
Column {
    id: root
    property bool shown: false
    property var now: []                 // as Hyprland has them
    property var plan: []                // as drawn here
    property string pick: ""
    property int secs: 0                 // seconds before it goes back
    property string note: ""
    readonly property var sel: plan.find(function(s) { return s.name === pick }) || null
    readonly property bool changed: plan.length > 0 && !Logic.same(now, plan)
    readonly property string script: Quickshell.shellPath("scripts/screens.py")
    spacing: 10
    onShownChanged: if (shown && secs === 0) { note = ""; plan = now; lister.running = true }
    function label(s) { return s.panel ? Config.t("screens.panel") : s.title }
    function set(what) { note = ""; plan = Logic.change(plan, pick, what) }
    function run(step, input) { if (doer.running) return; note = ""; doer.step = step; doer.input = input || ""; doer.running = true }

    Connections { target: Quickshell; function onScreensChanged() { if (root.shown && root.secs === 0) settle.restart() } }
    Timer { id: settle; interval: 3000; onTriggered: lister.running = true }
    Process { id: lister; command: ["python3", root.script, "list"]
        stdout: StdioCollector { onStreamFinished: { var l; try { l = JSON.parse(text) } catch (e) { return }
            if (root.secs || doer.running) return        // a trial: what is there now is not what it goes back to; asked again after it
            var mine = root.changed && l.length === root.plan.length && root.plan.every(function(p) { return l.some(function(s) { return s.name === p.name }) })
            root.now = l
            root.plan = !mine ? l : root.plan.map(function(p) { return Object.assign({}, p, { main: l.find(function(s) { return s.name === p.name }).main }) })        // moved since it was asked: that stays
            if (!l.some(function(s) { return s.name === root.pick })) root.pick = (l.find(function(s) { return s.on }) || l[0] || { name: "" }).name } } }
    Process {
        id: doer
        property string step: ""
        property string input: ""
        property string err: ""
        command: ["python3", root.script, step]
        stdinEnabled: true
        onStarted: { if (input) write(input); stdinEnabled = false }
        stderr: StdioCollector { onStreamFinished: doer.err = text.trim() }
        onExited: function(code) {
            stdinEnabled = true
            if (code !== 0) root.note = Config.t("screens.refused") + " " + err
            if (step === "try") { if (code === 0) root.secs = 14; return }        // refused: the drawing stays, to be put right
            root.secs = 0
            if (code === 0 && step === "keep") { root.note = Config.t("screens.kept"); root.now = root.plan }
            if (code === 0 && step === "revert") root.plan = root.now
            settle.restart()
        }
    }
    Timer { interval: 1000; repeat: true; running: root.secs > 0; onTriggered: if (--root.secs === 0) { root.plan = root.now; settle.restart() } }

    // ── the desk ──
    Rectangle {
        id: desk
        width: parent.width; height: Theme.cfs(230); radius: Theme.radiusSm
        color: Theme.tint(Theme.ink, 0.45); border.color: Theme.tint(Theme.gold, 0.22); border.width: 1; clip: true
        property var fit: Logic.fit(root.plan, width, height)
        Repeater {
            model: Logic.placed(root.plan).map(function(s) { return s.name })
            delegate: Rectangle {
                id: mon
                required property string modelData
                readonly property var s: root.plan.find(function(x) { return x.name === modelData }) || root.plan[0]
                readonly property var room: Logic.size(s)
                readonly property bool on: root.pick === modelData
                property bool held: false                    // by the hand, that far from its place
                property point off: Qt.point(0, 0)
                width: room.w * desk.fit.k - 4; height: room.h * desk.fit.k - 4
                x: desk.fit.x + s.x * desk.fit.k + 2 + off.x
                y: desk.fit.y + s.y * desk.fit.k + 2 + off.y
                z: held ? 2 : on ? 1 : 0
                radius: 4; color: Theme.tint(on ? Theme.gold : Theme.crystal, on ? 0.20 : 0.12)
                border.color: on ? Theme.gold : Theme.tint(Theme.crystal, 0.6); border.width: on ? 2 : 1
                Behavior on x { enabled: Motion.on && !mon.held; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.OutCubic } }
                Behavior on y { enabled: Motion.on && !mon.held; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.OutCubic } }
                Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.OutCubic } }
                Behavior on height { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.OutCubic } }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.pick = mon.modelData }
                DragHandler {
                    id: hand
                    target: null; enabled: root.secs === 0
                    onTranslationChanged: if (active) mon.off = Qt.point(translation.x, translation.y)
                    onActiveChanged: {
                        mon.held = active; if (active) { root.pick = mon.modelData; return }
                        var to = Logic.snap(root.plan, mon.modelData, mon.s.x + mon.off.x / desk.fit.k, mon.s.y + mon.off.y / desk.fit.k)
                        root.note = ""; mon.off = Qt.point(0, 0)             // let go first: from here it glides to its place
                        root.plan = Logic.settle(Logic.change(root.plan, mon.modelData, to))
                    }
                }
                Column { anchors.centerIn: parent; width: parent.width - 12; spacing: 2
                    Text { textFormat: Text.PlainText; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.label(mon.s); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.DemiBold }
                    Text { textFormat: Text.PlainText; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Logic.res(Logic.modeOf(mon.s)).replace("x", " × "); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                }
            }
        }
    }

    // ── try, then keep: buttons and words change together, the old ones out, then the new ones in ──
    property int count: 0                // like secs, but does not fall to 0 while it is still seen
    onSecsChanged: if (secs > 0) count = secs
    property real trying: secs > 0 ? 1 : 0
    Behavior on trying { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260) } }
    property real undo: changed ? 1 : 0
    Behavior on undo { enabled: Motion.on; NumberAnimation { duration: 130 } }
    Item { width: parent.width; height: Theme.cfs(28)
        Row { spacing: 8; opacity: 1 - 2 * root.trying; visible: opacity > 0; enabled: root.secs === 0
            SelButton { live: root.changed && !doer.running && root.secs === 0; opacity: 0.4 + 0.6 * root.undo; on: root.changed; size: 28; label: Config.t("screens.try"); onAct: root.run("try", JSON.stringify(root.plan)) }
            Item { width: back.width; height: back.height; opacity: root.undo; visible: opacity > 0
                SelButton { id: back; quiet: true; size: 28; label: Config.t("screens.undo"); onAct: { root.note = ""; root.plan = root.now } } }
        }
        Row { spacing: 8; opacity: 2 * root.trying - 1; visible: opacity > 0; enabled: root.secs > 0
            SelButton { on: true; size: 28; label: Config.t("screens.keep").replace("%1", root.count); onAct: root.run("keep") }
            SelButton { size: 28; tint: Theme.rose; label: Config.t("screens.back"); onAct: root.run("revert") }
        }
    }
    component Say: Text { textFormat: Text.PlainText; width: parent.width; wrapMode: Text.WordWrap; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
    Item { width: parent.width; height: Math.max(hint.height, word.height)        // one line or two: nothing below moves
        Say { id: hint; text: Config.t("screens.hint"); visible: false }
        Say { id: word; text: root.note || (root.secs > 0 ? Config.t("screens.trying") : hint.text)
            Behavior on text { enabled: Motion.on; SequentialAnimation {
                NumberAnimation { target: word; property: "opacity"; to: 0; duration: 90 }
                PropertyAction {}
                NumberAnimation { target: word; property: "opacity"; to: 1; duration: 180 } } } }
    }

    component Head: Text { textFormat: Text.PlainText; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14); topPadding: 2 }
    component Picks: Flow {
        id: picks
        property var options: []
        property string value: ""
        signal picked(string key)
        width: root.width; spacing: 8
        Repeater { model: picks.options; delegate: SelButton { required property var modelData; live: root.secs === 0; opacity: 1 - 0.6 * root.trying; label: modelData.label; on: picks.value === modelData.key; onAct: picks.picked(modelData.key) } }
    }

    // ── which one, also those that are off ──
    Picks { visible: root.plan.length > 1; options: root.plan.map(function(s) { return { key: s.name, label: root.label(s) + (s.on ? "" : " · " + Config.t("screens.off")) } }); value: root.pick; onPicked: function(k) { root.pick = k } }

    Column {
        visible: !!root.sel; width: parent.width; spacing: 8
        Item { width: parent.width; height: Theme.cfs(28); visible: root.plan.length > 1
            Head { anchors.verticalCenter: parent.verticalCenter; text: Config.t("screens.use") }
            MoonToggle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } value: !!root.sel && root.sel.on
                onToggled: function(v) { if (root.secs) return; if (!v && Logic.placed(root.plan).filter(function(s) { return s.name !== root.pick }).length === 0) { root.note = Config.t("screens.last"); return } root.set({ on: v }) } } }
        Item { width: parent.width; height: Theme.cfs(40); visible: root.plan.length > 1 && !!root.sel && root.sel.on
            Column { anchors.verticalCenter: parent.verticalCenter
                Head { text: Config.t("screens.main"); topPadding: 0 }
                Text { textFormat: Text.PlainText; text: Config.t("screens.mainHint"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS } }
            Text { visible: !!root.sel && !!root.sel.main; anchors { right: parent.right; verticalCenter: parent.verticalCenter } textFormat: Text.PlainText; text: "✦"; color: Theme.gold; font.pixelSize: Theme.textLG }
            SelButton { visible: !!root.sel && !root.sel.main; live: root.secs === 0 && !root.changed && !doer.running; opacity: 1 - 0.6 * Math.max(root.trying, root.undo); anchors { right: parent.right; verticalCenter: parent.verticalCenter } label: Config.t("screens.makeMain"); onAct: root.run("main", root.pick) } }
        Head { visible: copy.visible; text: Config.t("screens.copy") }
        Picks { id: copy; visible: !!root.sel && root.sel.on && options.length > 1
            options: [{ key: "", label: Config.t("screens.own") }].concat(Logic.placed(root.plan).filter(function(s) { return s.name !== root.pick }).map(function(s) { return { key: s.name, label: Config.t("screens.same").replace("%1", root.label(s)) } }))
            value: root.sel ? root.sel.mirror : ""; onPicked: function(k) { root.set({ mirror: k }) } }
        Column { visible: !!root.sel && root.sel.on; width: parent.width; spacing: 8
            Head { text: Config.t("screens.resolution") }
            Picks { options: root.sel ? Logic.resolutions(root.sel).filter(function(r, i) { return i < 8 || r === Logic.res(Logic.modeOf(root.sel)) }).map(function(r) { return { key: r, label: r.replace("x", " × ") } }) : []
                value: root.sel ? Logic.res(Logic.modeOf(root.sel)) : ""; onPicked: function(k) { root.set({ mode: Logic.best(root.sel, k), scale: 1 }) } }
            Head { text: Config.t("screens.rate") }
            Picks { options: root.sel ? Logic.rates(root.sel, Logic.res(Logic.modeOf(root.sel))).map(function(r) { return { key: r, label: r.replace(/\.?0+$/, "") + " Hz" } }) : []
                value: root.sel ? Logic.rate(Logic.modeOf(root.sel)) : ""; onPicked: function(k) { root.set({ mode: Logic.res(Logic.modeOf(root.sel)) + "@" + k }) } }
            Head { text: Config.t("screens.size") }
            Picks { options: root.sel ? Logic.scales(root.sel).map(function(k) { return { key: k.toFixed(3), label: Math.round(k * 100) + " %" } }) : []
                value: root.sel ? root.sel.scale.toFixed(3) : ""; onPicked: function(k) { root.set({ scale: Logic.scales(root.sel).find(function(x) { return x.toFixed(3) === k }) }) } }
            Head { text: Config.t("screens.turn") }
            Picks { options: [{ key: "0", label: Config.t("screens.turn0") }, { key: "1", label: Config.t("screens.turn1") }, { key: "3", label: Config.t("screens.turn3") }, { key: "2", label: Config.t("screens.turn2") }]
                value: root.sel ? "" + root.sel.turn : ""; onPicked: function(k) { root.set({ turn: parseInt(k) }) } }
        }
    }
}
