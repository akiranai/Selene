import "."
import ".."
import Quickshell
import QtQuick
import "../almanac-logic.js" as Logic

// AlmanacPanels — the two leaves beside the calendar disc: the hourglass (timers, focus, stopwatch)
// on the left, the chosen day (events, sky) on the right. The calendar gives the day and the keys.
Item {
    id: root
    property var day: new Date()           // the chosen one
    property int dir: 1                    // the way one went to it: 1 on, -1 back
    property var dayName: function(d) { return "" }
    property bool awake: true              // on the screen: what changes, changes calmly
    // the day whose words are shown, here and in the middle of the clock
    readonly property alias turn: dayTurn
    readonly property var seen: Logic.parseDay(dayTurn.seen) || day
    Turn { id: dayTurn; want: Logic.dayKey(root.day); dir: root.dir; calm: root.awake; onSeenChanged: Qt.callLater(evList.positionViewAtBeginning) }      // a day begins with its first event

    property bool open: true               // the leaves; the day may come later
    property bool dayOpen: open
    property real reach: 366               // from the centre to the leaf
    readonly property int wide: 284
    property real zoom: 1                  // the menu's size
    // both leaves keep their upper edge while they grow; only one that would leave the screen below moves up
    function edge(h) { var half = height / 2 / zoom - 24; return Math.round(height / 2 + Math.max(-half, Math.min(-200, half - h))) }
    signal released()                      // give the keyboard back to the disc
    signal key(var e)                      // one these have no use for
    // Tab goes from the disc through both leaves and back; the arrows go along like it, ↵ or space press what has the ring
    function press(e, it) {
        var k = e.key; e.accepted = true
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) it.act()
        else if (!e.modifiers && (k === Qt.Key_Right || k === Qt.Key_Down)) it.nextItemInFocusChain().forceActiveFocus()
        else if (!e.modifiers && (k === Qt.Key_Left || k === Qt.Key_Up)) it.nextItemInFocusChain(false).forceActiveFocus()
        else { e.accepted = false; if (k !== Qt.Key_Escape) key(e) }
    }

    property var draft: null               // the event being written; null = the list
    property var page: ({})                // the last one written: the form keeps its words while it goes
    property bool series: false            // it was already repeating: what is changed holds for every date
    onDraftChanged: if (draft) page = draft
    Turn { id: formTurn; want: !!root.draft; calm: root.awake }
    readonly property bool form: !!formTurn.seen
    readonly property var cats: ["personal", "work", "project", "celestial"]
    readonly property var repeats: ["", "day", "week", "month", "year"]
    readonly property var reminds: [-1, 0, 10, 60, 1440]
    function catColor(c) { return c === "work" ? Theme.crystal : c === "personal" ? Theme.rose : c === "celestial" ? Theme.gold : c === "project" ? Theme.aurora : Theme.starlight }
    function begin(e) {
        if (AlmanacState.broken) return
        series = !!(e && e.repeat); evField.wrong = false
        draft = e ? Object.assign({ category: "personal", repeat: "", remind: -1 }, e) : { date: Logic.dayKey(day), time: "", title: "", category: "personal", repeat: "", remind: 10 }
        evField.input.text = e ? (e.time ? e.time + " " : "") + e.title : ""; write()
    }
    function write() { evField.input.forceActiveFocus() }
    function set(k, v) { var d = Object.assign({}, draft); d[k] = v; draft = d }
    function commit() {
        if (evField.input.text.trim() === "") { cancel(); return }
        var p = Logic.parseEvent(evField.input.text); if (!p.title) { evField.wrong = true; return }
        var d = Object.assign({}, draft, p); if (AlmanacState.put(d)) cancel()
    }
    function cancel() { draft = null; released() }
    function beginTimer() { tmField.input.forceActiveFocus() }
    onDayChanged: if (draft && !draft.id) set("date", Logic.dayKey(day)); else if (draft) cancel()      // cancel, not only empty: the keys go back to the disc
    function reset() { draft = null; tmField.input.text = ""; tmField.wrong = false; evList.positionViewAtBeginning(); tmList.positionViewAtBeginning() }      // a half-written event does not wait for the next opening

    // this day first, else what comes next after it; the lines change only when others are next
    readonly property int skyAt: { var from = new Date(day); from.setHours(0, 0, 0, 0); return AlmanacState.sky.findIndex(function(e) { return e.ms >= from.getTime() }) }
    Turn { id: skyTurn; want: root.skyAt; dir: root.dir; calm: root.awake }
    readonly property var skyNext: skyTurn.seen >= 0 ? AlmanacState.sky.slice(skyTurn.seen, skyTurn.seen + 3) : []

    // Words that change: the old ones leave, the new ones come from the side one went to (p, way). Asked again before the keys have
    // rested they change where they stand: quick keys count on, and the place is never empty
    component Turn: Item {
        id: tn
        property var want
        property var seen
        property int dir: 1
        property bool calm: true
        property real p: 1
        property bool going: false
        readonly property real way: (going ? -14 : 14) * dir * (1 - p)
        readonly property bool busy: run.running || rest.on
        Component.onCompleted: seen = want
        onWantChanged: {
            if (!Motion.on || !calm) { run.stop(); going = false; seen = want; p = 1; return }
            var quick = rest.on; rest.begin()
            if (going) return
            if (quick) seen = want; else run.restart()
        }
        Pause { id: rest; interval: 300 }
        SequentialAnimation { id: run
            ScriptAction { script: tn.going = true }
            NumberAnimation { target: tn; property: "p"; to: 0; duration: 90; easing.type: Easing.InOutSine }
            ScriptAction { script: { tn.seen = tn.want; tn.going = false } }
            NumberAnimation { target: tn; property: "p"; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
    }
    // Room for something that comes and goes or changes its height: all that follows moves along with it
    component Room: Item {
        property real want: 0
        width: parent.width; height: want; clip: moving.running
        Behavior on height { enabled: Motion.on && root.awake; NumberAnimation { id: moving; duration: Motion.pace(220); easing.type: Easing.InOutSine } }
    }
    // a new row comes when the others have made room for it
    component Late: SequentialAnimation {
        PropertyAction { property: "opacity"; value: 0 }
        PauseAnimation { duration: 110 }
        NumberAnimation { property: "opacity"; to: 1; duration: 140; easing.type: Easing.OutCubic }
    }
    // Rows in a Room: they come and go one by one, the others close up. Always as high as it may get, the Room shows what is needed: a change
    // of height would end the fading of a row at once. Not live: all are exchanged at once
    component Rows: ListView {
        id: rs
        property int most: 0               // no higher than this, the rest is scrolled to
        property bool live: true
        readonly property int foot: contentHeight > most + 1 ? 26 : 0      // for the line below that says how many more there are
        readonly property real full: count ? Math.min(contentHeight, most) : 0
        readonly property real want: full + foot
        function at(y) { return Math.max(indexAt(4, y), indexAt(4, y - spacing - 1)) }
        function within(it) { return Math.max(0, Math.min(1, (Math.min(it.y + it.height, contentY + height) - Math.max(it.y, contentY)) / it.height * 2 - 1)) }      // at the edge a row fades: no words cut in half
        readonly property string more: { var laid = contentHeight, a = Math.max(0, at(contentY + 16)), b = count - 1 - at(contentY + height - 16); return (a ? "↑ +" + a : "") + (a && b ? "   " : "") + (b ? "↓ +" + b : "") }
        width: parent.width; height: most; clip: true; interactive: foot > 0; boundsBehavior: Flickable.StopAtBounds; snapMode: ListView.SnapToItem
        add: Transition { enabled: rs.live && Motion.on && root.awake; Late {} }
        remove: Transition { enabled: rs.live && Motion.on && root.awake; NumberAnimation { property: "opacity"; to: 0; duration: 120; easing.type: Easing.InOutSine } }
        displaced: Transition { enabled: rs.live && Motion.on && root.awake; NumberAnimation { property: "y"; duration: Motion.pace(220); easing.type: Easing.InOutSine } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
    }
    component Leaf: Sheet { width: root.wide; y: root.edge(height); zoom: root.zoom; frameOpacity: 0.8; closeMs: Motion.shutDur / 2 }      // gone before the lake draws back from its place
    component Head: Text { textFormat: Text.PlainText; color: Theme.gold; font.family: Theme.fontSerif; font.pixelSize: Theme.textCard; font.weight: Theme.serifTitleWeight; elide: Text.ElideRight }
    component Small: Text { textFormat: Text.PlainText; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
    component Digits: Text { textFormat: Text.PlainText; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(13); font.features: ({ "tnum": 1 }) }      // all as wide as each other: nothing beside them moves
    component Rule: Rectangle { width: parent.width; height: 1; color: Theme.tint(Theme.gold, 0.22) }
    component Ring: Rectangle { anchors.fill: parent; anchors.margins: -2; radius: Theme.radiusTab + 2; color: "transparent"; border.color: Theme.gold; border.width: 1; opacity: parent.activeFocus ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } } }
    component Chip: SelButton { id: chip; size: 22; pad: 5; activeFocusOnTab: true; Keys.onPressed: function(e) { root.press(e, chip) } Ring {} }
    component Mark: Text { id: mk; textFormat: Text.PlainText
        property int cp; signal act()
        activeFocusOnTab: true; Keys.onPressed: function(e) { root.press(e, mk) } Ring {}
        text: String.fromCodePoint(cp || 32); font.family: "Material Symbols Outlined"; font.pixelSize: 16; color: mm.containsMouse ? Theme.gold : Theme.textSecondary
        MouseArea { id: mm; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.act() }
    }
    component Field: Rectangle {
        property alias input: fi; property string ghost
        property bool wrong: false         // what was typed cannot be read; the next letter forgives it
        signal done()
        width: parent.width; height: 32; radius: 9; color: Theme.tint(Theme.void_, 0.6); border.color: wrong ? Theme.rose : fi.activeFocus ? Theme.gold : Theme.panelBorder; border.width: 1
        TextInput { id: fi; activeFocusOnTab: true; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; clip: true; color: Theme.moonstone; selectionColor: Theme.tint(Theme.gold, 0.5); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); maximumLength: 120
            onAccepted: parent.done(); onTextEdited: parent.wrong = false }
        Text { textFormat: Text.PlainText; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } visible: fi.text === ""; text: parent.ghost; color: Theme.tint(Theme.moonstone, 0.4); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
        MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onClicked: fi.forceActiveFocus() }
    }

    // ── left: the hourglass ──
    Leaf {
        shown: root.open; x: Math.round(root.width / 2 - root.reach - width); height: lc.implicitHeight + 32
        Keys.onEscapePressed: { tmField.input.text = ""; tmField.wrong = false; root.released() }
        Column {
            id: lc
            x: 16; y: 16; width: parent.width - 32; spacing: 10
            Item { width: parent.width; height: 22; Head { text: Config.t("almanac.hourglass"); width: parent.width; anchors.verticalCenter: parent.verticalCenter } }
            Field { id: tmField; ghost: Config.t("almanac.timerGhost")
                onDone: { if (input.text.trim() === "") { root.released(); return } wrong = !AlmanacState.startText(input.text); if (!wrong) { input.text = ""; root.released() } } }
            Column {
                width: parent.width
                Item { width: parent.width; height: quick.height
                    Flow { id: quick; width: parent.width; spacing: 6; visible: !tmField.wrong
                        Repeater { model: [5, 10, 20, 45]; Chip { required property int modelData; label: modelData + " min"; onAct: AlmanacState.startText(String(modelData)) } } }
                    Small { visible: tmField.wrong; width: parent.width; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; color: Theme.rose; text: Config.t("almanac.timerWrong") }      // says what it takes, in the same room
                }
                Room {
                    want: tmList.count ? 10 + tmList.want : 0
                    Rows {
                        id: tmList
                        y: 10; most: 264; spacing: 10
                        property real col: widest.implicitWidth + 10       // where all their names begin
                        Behavior on col { enabled: Motion.on && root.awake; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.InOutSine } }
                        model: ScriptModel { values: AlmanacState.timers; objectProp: "id" }
                        delegate: Item {
                            id: tr
                            required property var modelData
                            required property int index
                            ListView.onRemove: if (tm1.activeFocus || tm2.activeFocus) root.released()
                            function show() { tmList.positionViewAtIndex(index, ListView.Contain) }
                            readonly property bool session: modelData.kind === "focus" || modelData.kind === "break"
                            readonly property bool alarm: modelData.kind === "alarm"
                            width: tmList.width; height: Math.max(34, tl.implicitHeight + 8)
                            Item {
                            anchors.fill: parent; opacity: tmList.within(tr)
                            Rectangle { width: parent.width; height: 2; y: parent.height - 2; radius: 1; color: Theme.tint(Theme.gold, 0.18)
                                        Rectangle { height: 2; radius: 1; width: parent.width * Math.min(1, AlmanacState.left(tr.modelData) / tr.modelData.total); color: tr.modelData.kind === "break" ? Theme.aurora : tr.session ? Theme.rose : Theme.gold } }
                            Digits { id: tc; anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: AlmanacState.clock(AlmanacState.left(tr.modelData)); color: tr.modelData.left ? Theme.textSecondary : Theme.moonstone; font.pixelSize: Theme.textCard }
                            Small { id: tl; anchors { left: parent.left; leftMargin: tmList.col; right: tm1.left; rightMargin: 6; verticalCenter: parent.verticalCenter } wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                    text: tr.session ? Config.t("almanac." + tr.modelData.kind) + " " + tr.modelData.round : (tr.alarm ? Config.hm(tr.modelData.end) + " " : "") + tr.modelData.label }
                            Mark { id: tm1; visible: !tr.alarm; anchors { right: tm2.left; rightMargin: 10; verticalCenter: parent.verticalCenter } cp: tr.modelData.left ? 0xe037 : 0xe034; onAct: AlmanacState.pause(tr.modelData); onActiveFocusChanged: if (activeFocus) tr.show() }
                            Mark { id: tm2; anchors { right: parent.right; verticalCenter: parent.verticalCenter } cp: 0xe5cd; onAct: AlmanacState.cancel(tr.modelData); onActiveFocusChanged: if (activeFocus) tr.show() }
                            }
                        }
                    }
                    Digits { id: widest; visible: false; font.pixelSize: Theme.textCard; text: AlmanacState.timers.reduce(function(a, t) { var c = AlmanacState.clock(t.total); return c.length > a.length ? c : a }, "0:00:00") }
                    Small { visible: tmList.foot > 0; y: tmList.y + tmList.height + 8; text: tmList.more }
                }
            }
            Rule {}
            Item { id: focusRow; width: parent.width; height: 26
                readonly property real col: Math.max(fl.implicitWidth, sl.implicitWidth) + 14
                Text { id: fl; anchors.verticalCenter: parent.verticalCenter; text: Config.t("almanac.focus"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                Small { x: focusRow.col; anchors.verticalCenter: parent.verticalCenter; text: Config.focusMin + " · " + Config.focusBreakMin + " min" }
                Chip { anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: !!AlmanacState.session; tint: Theme.rose; label: Config.t(on ? "almanac.stop" : "almanac.start"); onAct: AlmanacState.toggleFocus() } }
            Item { width: parent.width; height: 26
                Text { id: sl; anchors.verticalCenter: parent.verticalCenter; text: Config.t("almanac.stopwatch"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                Digits { x: focusRow.col; anchors.verticalCenter: parent.verticalCenter; text: AlmanacState.watchMs > 0 ? AlmanacState.clock(Math.floor(AlmanacState.watchMs / 1000) * 1000) : "0:00"; color: AlmanacState.watching ? Theme.gold : Theme.textSecondary }
                Mark { visible: AlmanacState.watchMs > 0; anchors { right: wb.left; rightMargin: 8; verticalCenter: parent.verticalCenter } cp: 0xe042; onAct: { if (activeFocus) wb.forceActiveFocus(); AlmanacState.resetWatch() } }
                Chip { id: wb; anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: AlmanacState.watching; label: Config.t(on ? "almanac.stop" : "almanac.start"); onAct: AlmanacState.toggleWatch() } }
        }
    }

    // ── right: the day ──
    Leaf {
        shown: root.dayOpen; x: Math.round(root.width / 2 + root.reach); height: rc.implicitHeight + 32
        Keys.onEscapePressed: root.cancel()
        Column {
            id: rc
            x: 16; y: 16; width: parent.width - 32
            Item { width: parent.width; height: 22
                Head { text: root.dayName(root.seen); width: parent.width - 28; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 11; anchors.verticalCenter: parent.verticalCenter; opacity: dayTurn.p; transform: Translate { x: dayTurn.way } }
                Mark { cp: 0xe145; font.pixelSize: 20; anchors { right: parent.right; verticalCenter: parent.verticalCenter } onAct: root.begin(null)
                       enabled: !root.draft && !AlmanacState.broken; opacity: enabled ? 1 : 0; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } } } }
            Small { visible: AlmanacState.broken; width: parent.width; topPadding: 9; wrapMode: Text.WordWrap; color: Theme.rose; text: Config.t("almanac.broken") }
            // the list, or the event being written, in the same place
            Room {
                want: 9 + (root.form ? form.implicitHeight : evList.count ? evList.want : AlmanacState.broken ? 0 : none.implicitHeight)
                Item {
                    anchors.fill: parent; enabled: !root.draft; opacity: root.form ? 0 : formTurn.p * dayTurn.p; transform: Translate { x: dayTurn.way }
                    Rows {
                        id: evList
                        y: 9; most: 232; spacing: 6; live: !dayTurn.busy && !root.form
                        activeFocusOnTab: count > 0; onActiveFocusChanged: currentIndex = activeFocus ? at(contentY + 4) : -1; currentIndex: -1
                        highlight: Rectangle { visible: evList.activeFocus; radius: 8; color: Theme.tint(Theme.gold, 0.1); border.color: Theme.gold; border.width: 1 }
                        highlightMoveDuration: Motion.on ? 160 : 0; highlightMoveVelocity: -1; highlightResizeDuration: highlightMoveDuration; highlightResizeVelocity: -1
                        function act() { if (currentItem) root.begin(currentItem.modelData) }
                        Keys.onPressed: function(e) { var n = e.modifiers ? 0 : e.key === Qt.Key_Down ? 1 : e.key === Qt.Key_Up ? -1 : 0; if (n && currentIndex + n >= 0 && currentIndex + n < count) { currentIndex += n; e.accepted = true } else root.press(e, evList) }
                        model: ScriptModel { values: AlmanacState.on(root.seen); objectProp: "id" }
                        delegate: Rectangle {
                            id: er
                            required property var modelData
                            width: evList.width; height: Math.max(28, title.implicitHeight + 8); radius: 8; color: Theme.tint(Theme.gold, em.containsMouse ? 0.1 : 0)
                            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } }
                            Item {
                            anchors.fill: parent; opacity: evList.within(er)
                            Rectangle { id: dot; x: 4; width: 7; height: 7; radius: 3.5; color: root.catColor(er.modelData.category); anchors.verticalCenter: et.verticalCenter }
                            Digits { id: et; anchors { left: dot.right; leftMargin: 8; baseline: title.baseline } text: er.modelData.time ? Config.hm(er.modelData.time) : ""; width: text ? implicitWidth + 8 : 0; color: Theme.starlight; font.pixelSize: Theme.cfs(11) }
                            Text { id: title; anchors { left: et.right; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } text: er.modelData.title || ""; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            }
                            MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.begin(er.modelData) }
                        }
                    }
                    Small { visible: evList.foot > 0; y: evList.y + evList.height + 8; text: evList.more }
                    Small { id: none; y: 9; text: Config.t("almanac.empty"); opacity: evList.count || AlmanacState.broken ? 0 : 1; Behavior on opacity { enabled: Motion.on && evList.live; NumberAnimation { duration: 140 } } }
                }
                // writing one
                Column {
                    id: form
                    y: 9; width: parent.width; spacing: 8; opacity: root.form ? formTurn.p : 0; visible: !!root.draft || opacity > 0; enabled: !!root.draft
                    Field { id: evField; ghost: Config.t("almanac.eventGhost"); onDone: root.commit() }
                    Item { width: parent.width; height: kinds.height
                        Flow { id: kinds; width: parent.width; spacing: 4; visible: !evField.wrong
                            Repeater { model: root.cats; Chip { required property string modelData; label: Config.t("almanac.cat-" + modelData); tint: root.catColor(modelData); on: root.page.category === modelData; onAct: root.set("category", modelData) } } }
                        Small { visible: evField.wrong; width: parent.width; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; color: Theme.rose; text: Config.t("almanac.eventWrong") } }
                    Small { text: Config.t("almanac.repeat") }
                    Flow { width: parent.width; spacing: 4; Repeater { model: root.repeats; Chip { required property string modelData; label: Config.t("almanac.repeat-" + (modelData || "never")); on: (root.page.repeat || "") === modelData; onAct: root.set("repeat", modelData) } } }
                    Small { text: Config.t("almanac.remind") }
                    Flow { width: parent.width; spacing: 4; Repeater { model: root.reminds; Chip { required property int modelData; label: modelData < 0 ? Config.t("almanac.remind-never") : modelData === 0 ? Config.t("almanac.remind-then") : AlmanacState.span(modelData); on: root.page.remind === modelData; onAct: root.set("remind", modelData) } } }
                    Small { visible: root.series; width: parent.width; wrapMode: Text.WordWrap; text: Config.t("almanac.series") }
                    Flow { width: parent.width; spacing: 6; topPadding: 4
                        Chip { label: Config.t("almanac.save"); on: true; onAct: root.commit() }
                        Chip { label: Config.t("almanac.cancel"); onAct: root.cancel() }
                        Chip { visible: !!root.page.title; label: Config.t(root.series ? "almanac.deleteAll" : "almanac.delete"); tint: Theme.rose; onAct: { AlmanacState.remove(root.draft); root.cancel() } } }
                }
            }
            Room {
                want: root.skyNext.length ? sky.implicitHeight : 0
                Column {
                    id: sky
                    width: parent.width; spacing: 9; topPadding: 9
                    Rule {}
                    Small { text: Config.t("almanac.sky"); color: Theme.tint(Theme.gold, 0.8); font.weight: Font.Bold; font.letterSpacing: 1.5 }
                    Repeater {
                        model: root.skyNext
                        Column {
                            id: sr
                            required property var modelData
                            readonly property var d: new Date(modelData.ms)
                            width: parent.width; spacing: 1; opacity: skyTurn.p; transform: Translate { x: skyTurn.way }
                            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: (sr.modelData.kind === "meteors" ? "☄ " : sr.modelData.kind === "solar" ? "☀ " : "☾ ") + AlmanacState.skyName(sr.modelData); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                            Small { width: parent.width; elide: Text.ElideRight
                                    text: sr.d.getDate() + " " + Config.t("calendar.month" + sr.d.getMonth()) + (sr.d.getFullYear() !== new Date().getFullYear() ? " " + sr.d.getFullYear() : "")
                                          + (sr.modelData.kind === "meteors" ? "  ·  ~" + sr.modelData.rate + "/h" : "  ·  " + (sr.modelData.here ? Config.hm(sr.d) : Config.t("sky.notHere"))) }
                        }
                    }
                }
            }
        }
    }
}
