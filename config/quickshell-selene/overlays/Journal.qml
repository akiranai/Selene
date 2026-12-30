import "."
import ".."   // shell-root module — resolves the singletons from any subdir
import "../notif-logic.js" as Logic
import "../note-blossoms.js" as Flowers
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// The journal of notifications (§4.11), at the right side: all that JournalState has kept, newest first, day by day. Its list is changed in
// place: a new one comes in at the top, one that is thrown away closes up, and what is on the screen stays where it is.
PanelWindow {
    id: root
    property bool shown: false
    property bool gave: false                // made room for another window
    property var spot: null                  // the screen in use when it opened: for this window and for the night under the bar
    screen: spot
    visible: there
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: alone ? -1 : 0        // over a fullscreen window it goes up to the edge of the screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:journal"
    onVisibleChanged: if (!visible) { rows = []; places.clear() }

    IpcHandler { target: "journal"; function toggle(): void { JournalState.toggle() } }
    Connections {
        target: JournalState
        function onOpenChanged() {
            if (JournalState.open) {
                PopoverManager.close(); ModalState.requestOpen("journal")
                root.gave = false; root.filter = "all"; root.touched = ({}); root.wide = ""; ptr.reset(); field.text = ""; root.now = Date.now()
                turn.stop(); stage.opacity = 1; stage.x = 0
                if (!root.there) root.spot = Quickshell.screens.find(function(s) { return Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name }) || Quickshell.screens[0]
                root.alone = root.full && !(ToplevelManager.activeToplevel && !ToplevelManager.activeToplevel.fullscreen)
                root.refresh(true); root.shown = true; field.forceActiveFocus()
            } else { root.shown = false; ModalState.released("journal") }
        }
        function onEntriesChanged() { root.refresh(false) }
    }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "journal" && JournalState.open) { root.gave = true; JournalState.hide() } } }

    // ── what is listed ─────────────────────────────────────────────────────
    readonly property var filters: ["all", "unread", "today"]
    property string filter: "all"
    property var touched: ({})               // read since "unread" was chosen: they stay until something else is
    property string wide: ""                 // the one that shows its whole text
    property var rows: []                    // { uid, day } or { uid, e: entry }
    ListModel { id: places }                 // their uids: the list on the screen, changed in place
    property var rowOf: ({})                 // uid → row, also of those that are just going
    property int unread: 0
    property int count: 0                    // entries among the rows
    property int all: 0
    property bool still: false               // the rows change without a movement
    property double now: Date.now()
    Timer { interval: 15000; repeat: true; running: root.shown; onTriggered: { var d = new Date(root.now).getDate(); root.now = Date.now(); if (new Date().getDate() !== d) root.refresh(false) } }
    // a message as one reads it, for the search: "AT&amp;T" is AT&T, and a word stays one when half of it is bold
    function plain(t) {
        return !/[<&]/.test(t) ? t || "" : Logic.safeBody(t).replace(/<br\s*\/?>/gi, "\n").replace(/<\/?[biu]>/gi, "")
            .replace(/&(lt|gt|quot|apos|#39|nbsp|amp);/g, function(m, n) { return ({ lt: "<", gt: ">", quot: '"', nbsp: " ", amp: "&" })[n] || "'" })
    }
    // fresh: another list, from its top. Nothing changes any more once it closes
    function refresh(fresh) {
        if (!JournalState.open) return
        var q = field.text.trim().toLowerCase(), out = [], day = "", t = Date.now()
        JournalState.entries.forEach(function(e) {
            if (root.filter === "unread" && e.read && !root.touched[e.uid]) return
            var ago = JournalState.daysAgo(e.time, t)
            if (root.filter === "today" && ago > 0) return
            if (q !== "" && (e.appName + "\n" + e.summary + "\n" + root.plain(e.body)).toLowerCase().indexOf(q) < 0) return
            var d = new Date(e.time).toDateString()
            if (d !== day && !out.some(function(r) { return r.uid === d }))
                out.push({ uid: d, day: ago < 1 ? Config.t("journal.filter_today") : ago === 1 ? Config.t("journal.yesterday") : new Date(e.time).toLocaleDateString(JournalState.tongue, "dddd d MMMM"), at: e.time })
            day = d; out.push({ uid: "e" + e.uid, e: e })
        })
        still = fresh
        count = out.reduce(function(n, r) { return r.e ? n + 1 : n }, 0); unread = JournalState.unread; all = JournalState.entries.length
        var of = fresh ? {} : Object.assign({}, rowOf), stays = {}, i
        out.forEach(function(r) { of[r.uid] = r; stays[r.uid] = true })
        if (fresh) { places.clear(); list.currentIndex = -1; wide = "" }
        rowOf = of; rows = out
        if (!out.length && !fresh) { places.clear(); return }              // an empty list that is asked for anything more throws its last rows away in the middle of their fading
        for (i = places.count - 1; i >= 0; i--) if (!stays[places.get(i).uid]) places.remove(i)
        for (i = 0; i < out.length; i++) if (i >= places.count || places.get(i).uid !== out[i].uid) places.insert(i, { uid: out[i].uid })      // what stays keeps its order
        if (list.currentIndex >= 0 && !(out[list.currentIndex] || {}).e) list.currentIndex = -1       // a day is never the chosen one (an empty list chooses its first row by itself)
        list.forceLayout(); if (fresh) list.positionViewAtBeginning()
        still = false
    }
    // the old list leaves, the new one comes from the side one goes to
    function choose(f) {
        if (f === filter) return
        var way = filters.indexOf(f) > filters.indexOf(filter) ? 1 : -1
        filter = f; touched = ({})
        if (Motion.on) { turn.way = way; turn.restart() } else refresh(true)
    }
    SequentialAnimation {
        id: turn
        property int way: 1
        NumberAnimation { target: stage; property: "opacity"; to: 0; duration: Motion.pace(170); easing.type: Easing.InOutSine }
        ScriptAction { script: { root.refresh(true); stage.x = 22 * turn.way } }
        ParallelAnimation {
            NumberAnimation { target: stage; property: "opacity"; to: 1; duration: Motion.pace(380); easing.type: Easing.InOutSine }
            NumberAnimation { target: stage; property: "x"; to: 0; duration: Motion.pace(480); easing.type: Easing.OutCubic }
        }
    }

    // ── keys ───────────────────────────────────────────────────────────────
    PointerSense { id: ptr }
    readonly property var chosen: list.currentIndex >= 0 && list.currentIndex < rows.length ? rows[list.currentIndex].e || null : null
    function near(y) { for (var k = 0; k < 9; k += 3) { var i = list.indexAt(9, y + k); if (i >= 0) return i } return -1 }
    function step(d) {
        var i = list.currentIndex, c = list.currentItem, s = d > 0 ? 1 : -1, to = -1
        if (!c || c.y + c.height < list.contentY || c.y > list.contentY + list.height) {      // none, or out of sight: from what is seen
            i = near(d > 0 ? list.contentY + 12 : list.contentY + list.height - 12); if (i < 0) i = d > 0 ? 0 : rows.length - 1
            i -= s
        }
        for (var n = Math.abs(d), k = i; n > 0; n--) {      // days are not chosen
            do k += s; while (k >= 0 && k < rows.length && !rows[k].e)
            if (k < 0 || k >= rows.length) break
            to = k
        }
        if (to < 0) return
        list.currentIndex = to; reveal()
    }
    function reveal() {                      // the chosen one, clear of the soft edges; the first one with its day
        glide.stop(); var from = list.contentY
        list.positionViewAtIndex(list.currentIndex, ListView.Contain); list.forceLayout()
        var c = list.currentItem, to = list.contentY
        if (c) to = Math.max(c.y + c.height + 22 - list.height, Math.min(to, c.y - (list.currentIndex === 1 ? 60 : 22)))
        to = Math.max(list.originY, Math.min(to, list.originY + list.contentHeight - list.height))
        if (Motion.on) { list.contentY = from; glide.to = to; glide.start() } else list.contentY = to
    }
    NumberAnimation { id: glide; target: list; property: "contentY"; duration: Motion.pace(340); easing.type: Easing.OutCubic }
    function touch(e) {                      // whole text, or as before; and it is read
        if (!e) return
        if (!e.read) { touched[e.uid] = true; JournalState.markRead([e.uid]) }
        wide = wide === "e" + e.uid ? "" : "e" + e.uid
    }
    function drop(e) {
        if (!e) return
        var i = list.currentIndex; JournalState.clear([e.uid])
        if (i >= 0 && rows.length) { list.currentIndex = Math.min(i, rows.length - 1); if (!chosen) step(list.currentIndex < rows.length - 1 ? 1 : -1) }
    }

    // ── how it comes ───────────────────────────────────────────────────────
    // The clock runs from 0 to `whole` seconds, and back when the journal goes. A light leaves the bar's twig under the bell, bends down and goes on
    // beside the list; the branch is drawn behind it, and what hangs on it has its turn as the light goes by (`due`: when that is).
    readonly property real large: Theme.menuScale("journal")
    readonly property real lower: alone ? head : 0     // everything hangs as far down as under the bar
    readonly property real tall: (height - lower) / large
    readonly property bool there: shown || clock > 0
    property real clock: 0
    property real words: 1                   // they go first
    readonly property real path: Flowers.length + page.stemLong + 20
    readonly property real grow: 1.3 * (0.55 + 0.45 * Math.min(1, path / 1500))
    readonly property real whole: grow + 1.9
    readonly property bool ready: clock >= grow
    readonly property bool settled: clock >= whole
    function due(s) { return grow * Math.asin(Math.max(0, Math.min(1, s / path))) * 2 / Math.PI }
    function ease(a, b, x) { x = Math.max(0, Math.min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x) }
    onShownChanged: {
        way.stop(); fade.stop(); var to = shown ? whole : 0
        if (!Motion.on || gave && !shown) { clock = to; words = 1; return }
        if (shown && clock === 0) words = 1; else { fade.to = shown ? 1 : 0; fade.restart() }
        way.to = to; way.duration = Math.max(1, Motion.pace(shown ? 1000 * (whole - clock) : 350 + 750 * clock / whole)); way.easing.type = shown ? Easing.Linear : Easing.OutSine; way.start()
    }
    NumberAnimation { id: way; target: root; property: "clock" }
    NumberAnimation { id: fade; target: root; property: "words"; duration: Motion.pace(300); easing.type: Easing.InOutSine }
    property real time: 0
    Connections { target: Motion; enabled: root.there; function onAmbientTick(dt) { root.time += dt } }
    function line(y) { var a = 2 * Math.PI * y / 880; return 3.4 * Math.sin(2 * a + 0.6) + 2.2 * Math.sin(5 * a + 2) + 0.9 * Math.sin(13 * a + 4) }      // scripts/build-note-branch.py

    MouseArea { anchors.fill: parent; onClicked: JournalState.hide() }

    // The night behind the words, without a frame and without blur: that ends with a hard edge wherever it ends, and over a wallpaper one saw it as a
    // cut under the bar and a ragged corner. It lies UNDER the twig of the bar and its blossoms, so it is a window of its own on the bar's layer
    // (`order` in hyprland.lua). Behind a fullscreen window that layer is not seen: then it is drawn in this one.
    readonly property var desk: spot && Hyprland.monitors.values.find(function(m) { return m.name === root.spot.name }) || null
    readonly property bool full: !!(desk && desk.activeWorkspace && desk.activeWorkspace.hasFullscreen)      // also a window that is only as large as can be: see onOpenChanged
    property bool alone: false
    onFullChanged: if (shown) alone = full
    readonly property real wing: 380         // so far it goes out to the left of the stem
    component Night: ShaderEffect {
        blending: true
        fragmentShader: Quickshell.shellPath("shaders/note-night.frag.qsb")
        property var greys: Image { visible: false; source: Quickshell.shellPath("assets/painted/noise.png") }
        property size res: Qt.size(width, height)
        property real foot: (page.stemTop + page.stemLong + 10) * root.large + root.head
        property real side: root.wing - 6 * root.large
        property real p: Math.sin(Math.min(1, root.clock / (0.92 * root.grow)) * Math.PI / 2)
        property real time: root.time
        property real full: 0.968
        property color glass: Painted.sky[0]
        property color low: Painted.sky[1]
        property color haze: Painted.sky[2]
        property color light: Painted.tones[2]
    }
    readonly property real head: Theme.barHeight
    Night { visible: root.there && root.alone; x: root.width - width; width: under.implicitWidth; height: root.height }
    MouseArea { x: page.x + (page.stem - 32) * root.large; width: root.width - x; height: Math.min(root.height, root.lower + (page.stemTop + page.stemLong + 70) * root.large); acceptedButtons: Qt.AllButtons; enabled: root.there; onWheel: function(w) { w.accepted = true } }
    // there the bar and its twig are not seen either: the end of the twig comes along, for the branch to grow out of
    ShaderEffect {
        id: end
        visible: root.there && root.alone; width: 380; height: 60; x: root.width - width; y: root.head - 26; blending: true
        fragmentShader: Quickshell.shellPath("shaders/bar-twig.frag.qsb")
        property var source: Image { source: end.visible ? Quickshell.shellPath("assets/painted/bar-twig-end.png") : ""; mipmap: true }
        property size res: Qt.size(width, height)
        property real from: root.width / 2 - width
        property real dir: -1
        property real root: 0
        property real time: 200 + page.time
        property real flash: 0
        property real far: 9000
        property real grown: page.wood; property real tip: 338
        property color shade: Painted.tones[0]
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color gold: Theme.gold
        property color ink: Painted.ink
        property color news: Theme.gold
    }
    PanelWindow {
        id: under
        screen: root.spot
        visible: root.there && !root.alone
        color: "transparent"
        anchors { top: true; bottom: true; right: true }
        implicitWidth: Math.ceil((page.width - page.stem) * root.large + root.wing)
        exclusiveZone: -1
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "selene:journalnight"
        Night { anchors.fill: parent }
    }

    component Branch: ShaderEffect {
        property var source
        property size res: Qt.size(width, height)
        property real long_: 0
        property real scroll: 0
        property real lod: 0.15
        property real time: root.time
        property real clock: root.clock
        property real grow: root.grow
        property real path: root.path
        property real start: 0
        property real more: 0
        property vector4d part: Qt.vector4d(0, 0, 1, 1)
        property color shade: Painted.tones[0]
        property color light: Painted.tones[2]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color gold: Theme.gold
        property color ink: Painted.ink
        fragmentShader: Quickshell.shellPath("shaders/note-branch.frag.qsb")
    }
    component Blooms: NoteBlooms { time: root.time; clock: root.clock; grow: root.grow; path: root.path; dust: Motion.on && !root.settled ? 1 : 0 }
    Image { id: boughPic; visible: false; mipmap: true; source: Quickshell.shellPath("assets/painted/note-bough.png") }
    Image { id: stemPic; visible: false; mipmap: true; source: Quickshell.shellPath("assets/painted/note-stem.png") }
    Image { id: sidePic; visible: false; mipmap: true; source: Quickshell.shellPath("assets/painted/note-side.png") }

    Item {
        id: page
        visible: root.there
        width: 600; height: root.tall; x: root.width - width * root.large; y: root.lower; scale: root.large; transformOrigin: Item.TopLeft
        readonly property real stem: 44                                     // the line on which the branch hangs
        readonly property real stemTop: 159
        readonly property real seat: stem + 44                              // the middle of the round glasses
        readonly property real lead: 118                                    // where words begin
        readonly property real edge: 28                                     // at the right
        readonly property real listTop: tabs.y + tabs.height + 12
        readonly property real room: 0.78 * root.tall - listTop
        property real held: Math.min(room, Math.max(90, list.contentHeight + 6))
        Behavior on held { enabled: Motion.on && root.ready; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutCubic } }
        readonly property real stemLong: listTop - stemTop + held + (more ? 0 : 26)
        readonly property bool more: list.contentHeight > room + 8 && list.contentY < list.originY + list.contentHeight - list.height - 4
        property real goesOn: more ? 1 : 0; Behavior on goesOn { enabled: Motion.on; NumberAnimation { duration: 260; easing.type: Easing.InOutSine } }
        readonly property real footY: listTop + held + 38
        readonly property real said: root.words * root.ease(0.20, 0.85, root.clock)      // the first words
        readonly property real time: root.time
        readonly property real wood: root.ease(0, 0.7, root.clock)

        // the stem, and the bough from which it hangs
        Branch { x: page.stem - 70; y: page.stemTop; width: 124; height: page.stemLong + 2; source: stemPic; long_: page.stemLong; scroll: list.contentY; start: Flowers.length; more: page.goesOn }
        Blooms { x: page.stem - 70; y: page.stemTop; width: 124; height: page.stemLong + 2; kind: 1; flowers: Flowers.stem; again: page.stemLong > 850 ? 3 : 2; long_: page.stemLong; scroll: list.contentY; start: Flowers.length; more: page.goesOn }
        Branch { x: page.stem - 56; y: page.stemTop - 158; width: 600; height: 170; source: boughPic }
        Blooms { x: page.stem - 56; y: page.stemTop - 158; width: 600; height: 170; kind: 0; flowers: Flowers.bough }

        Text { textFormat: Text.PlainText
            id: title
            x: page.lead; y: 50; opacity: page.said
            text: Config.t("journal.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight
        }
        component Word: Text {
            property bool live: true
            property color tint: Theme.gold
            signal act()
            textFormat: Text.PlainText; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
            color: Qt.tint(Theme.tint(Theme.moonstone, 0.72), Theme.tint(tint, near)); property real near: on.containsMouse && live ? 1 : 0
            Behavior on near { enabled: Motion.on; NumberAnimation { duration: 180 } }
            opacity: live ? 1 : 0.35; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 260 } }
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.bottom; topMargin: 1 } height: 1; color: parent.tint; opacity: 0.7 * parent.near }
            MouseArea { id: on; anchors.fill: parent; anchors.margins: -7; enabled: parent.live; hoverEnabled: true; cursorShape: parent.live ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: parent.act() }
        }
        Row {
            anchors { right: parent.right; rightMargin: page.edge }
            y: title.y + title.baselineOffset - allRead.baselineOffset; spacing: 18; opacity: page.said
            Word { id: allRead; live: root.unread > 0; text: Config.t("journal.mark_all_read"); onAct: { root.touched = ({}); JournalState.markRead(null) } }
            Word { tint: Theme.rose; live: root.count > 0; text: Config.t(root.count < root.all ? "journal.clear_these" : "journal.clear_all")
                   onAct: JournalState.clear(root.count < root.all ? root.rows.filter(function(r) { return r.e }).map(function(r) { return r.e.uid }) : null) }
        }
        Item {
            id: search
            anchors { top: title.bottom; topMargin: 10; left: parent.left; right: parent.right; leftMargin: page.lead; rightMargin: page.edge }
            height: 34; opacity: page.said
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: field.forceActiveFocus() }
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: "\ue8b6"; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(14); color: Theme.textSecondary }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; opacity: 0.8
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.tint(Theme.accent, 0.9) } GradientStop { position: 0.6; color: Theme.tint(Theme.accent, 0.45) } GradientStop { position: 1; color: Theme.tint(Theme.accent, 0) } } }
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 26; rightMargin: 4 }
                verticalAlignment: TextInput.AlignVCenter; clip: true
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
                onTextChanged: if (root.shown) { root.refresh(true); if (Motion.on) { turn.stop(); stage.x = 0; sift.restart() } }
                Keys.onPressed: function(e) {
                    var k = e.key, end = cursorPosition === length && selectedText === ""
                    if (k === Qt.Key_Escape) { if (text !== "") text = ""; else JournalState.hide() }      // first the search, then the journal
                    else if (k === Qt.Key_Down) root.step(1); else if (k === Qt.Key_Up) root.step(-1)
                    else if (k === Qt.Key_PageDown) root.step(6); else if (k === Qt.Key_PageUp) root.step(-6)
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.touch(root.chosen)
                    else if (k === Qt.Key_Delete && end) root.drop(root.chosen)
                    else if (k === Qt.Key_Tab) root.choose(root.filters[(root.filters.indexOf(root.filter) + 1) % 3])
                    else if (k === Qt.Key_Backtab) root.choose(root.filters[(root.filters.indexOf(root.filter) + 2) % 3])
                    else return
                    e.accepted = true
                }
            }
            Text { textFormat: Text.PlainText
                anchors { fill: field } verticalAlignment: Text.AlignVCenter; visible: field.text === ""
                text: Config.t("journal.search_placeholder"); color: Theme.textSecondary; font: field.font
            }
        }
        Row {
            id: tabs
            anchors { top: search.bottom; topMargin: 8; left: parent.left; leftMargin: page.lead }
            spacing: 24; opacity: page.said
            Repeater { model: root.filters
                Item {
                    id: tab
                    required property string modelData
                    required property int index
                    readonly property bool on: root.filter === modelData
                    width: name.width + 20; height: 26
                    NoteBloom { x: 7; y: 13; size: 15; open: tab.on ? 1 : 0; turn: tab.index * 24 + 11; falls: false; show: root.settled ? 1 : Math.max(0, Math.min(1, (root.clock - 0.45) / 1.0)); time: root.time }
                    Text { id: name; textFormat: Text.PlainText; x: 20; anchors.verticalCenter: parent.verticalCenter
                           text: Config.t("journal.filter_" + tab.modelData); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.Medium
                           color: Qt.tint(Theme.textSecondary, Theme.tint(Theme.moonstone, lit)); property real lit: tab.on ? 1 : hov.containsMouse ? 0.6 : 0; Behavior on lit { enabled: Motion.on; NumberAnimation { duration: 260 } } }
                    MouseArea { id: hov; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.choose(tab.modelData) }
                }
            }
        }

        Item {
            id: hold
            y: page.listTop; width: parent.width; height: page.held
            clip: true
            layer.enabled: above > 0 || below > 0
            layer.textureSize: Qt.size(Math.round(width * root.large), Math.round(height * root.large))
            property real above: list.contentY > list.originY + 2 ? 1 : 0
            property real below: list.contentY < list.originY + list.contentHeight - list.height - 2 ? 1 : 0
            Behavior on above { enabled: Motion.on; NumberAnimation { duration: 180 } }
            Behavior on below { enabled: Motion.on && root.ready; NumberAnimation { duration: 180 } }
            layer.effect: ShaderEffect { fragmentShader: Quickshell.shellPath("shaders/soft-ends.frag.qsb"); property real tall: hold.height; property real soft: 40; property real above: hold.above; property real below: hold.below }
            Item {
                id: stage
                width: parent.width; height: parent.height
                NumberAnimation { id: sift; target: stage; property: "opacity"; from: 0.35; to: 1; duration: Motion.pace(280); easing.type: Easing.OutCubic }
                Text { textFormat: Text.PlainText
                    x: page.lead; width: parent.width - x - page.edge; y: (parent.height - height) / 2; wrapMode: Text.WordWrap
                    opacity: none * page.said; visible: opacity > 0
                    property real none: root.count === 0 ? 1 : 0
                    Behavior on none { enabled: Motion.on && !root.still && root.ready; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutSine } }
                    // while it fades it says what it said
                    readonly property string now: root.count ? "" : Config.t(root.all === 0 ? "journal.none" : field.text.trim() !== "" ? "misc.noMatch" : root.filter === "unread" ? "journal.noneUnread" : "journal.noneToday")
                    onNowChanged: if (now) text = now
                    color: Theme.textSecondary; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(16)
                }
                ListView {
                    id: list
                    anchors.fill: parent
                    spacing: 6; currentIndex: -1
                    model: places
                    highlightFollowsCurrentItem: false
                    onCurrentItemChanged: mark.go(currentItem)
                    Item {                // the chosen one: it glides from row to row, and goes with a row that is moved
                        id: mark
                        parent: list.contentItem; z: -1
                        property Item on: null
                        property real off: 0
                        property real more: 0
                        property real lastY: 0           // it fades where it was
                        property real lastH: 0
                        function go(item) {
                            var had = opacity > 0.1, y0 = y, h0 = height
                            run.stop(); off = more = 0; lastY = y0; lastH = h0; on = item
                            if (item && had && Motion.on && Math.abs(y0 - item.y) < list.height) { off = y0 - item.y; more = h0 - item.height; run.start() }
                        }
                        NumberAnimation { id: run; target: mark; properties: "off,more"; to: 0; duration: Motion.pace(260); easing.type: Easing.OutCubic }
                        opacity: on ? 1 : 0; visible: opacity > 0; width: list.width; y: on ? on.y + off : lastY; height: on ? on.height + more : lastH
                        Behavior on opacity { enabled: Motion.on && !root.still; NumberAnimation { duration: 220 } }
                        ShaderEffect { x: page.seat - 40; width: parent.width - x - 8; height: parent.height; opacity: root.words; fragmentShader: Quickshell.shellPath("shaders/note-glow.frag.qsb"); property size res: Qt.size(width, height); property real at: page.seat - x; property color light: Qt.tint(Painted.tones[1], Qt.alpha(Painted.tones[2], 0.55)) }
                    }
                    // a new one grows out of the stem; one that is thrown away draws back into it, and the others close up
                    add: Transition { enabled: Motion.on && !root.still; NumberAnimation { property: "fresh"; from: 0; to: 2; duration: Motion.pace(2000) } }
                    remove: Transition { enabled: Motion.on && !root.still; NumberAnimation { property: "fresh"; from: 1.5; to: 0; duration: Motion.pace(460); easing.type: Easing.OutSine } }
                    displaced: Transition { enabled: Motion.on && !root.still
                        SequentialAnimation { PauseAnimation { duration: Motion.pace(120) } NumberAnimation { property: "y"; duration: Motion.pace(440); easing.type: Easing.InOutCubic } }
                        NumberAnimation { property: "fresh"; to: 2; duration: Motion.pace(900) } }       // one that was still coming in
                    delegate: Item {
                        id: row
                        required property string uid
                        required property int index
                        readonly property var it: root.rowOf[uid] || ({})
                        readonly property var none: ({ uid: 0, appName: "", desk: "", icon: "", summary: "", body: "", category: "info", image: "", time: 0, read: true })
                        readonly property var e: it.e || none
                        readonly property bool wide: root.wide === uid
                        readonly property bool marked: index === list.currentIndex
                        readonly property color hue: Theme.hue(JournalState.hues[e.category] || "aurora")
                        readonly property int kind: !it.e ? 4 : uid.length ? (uid.charCodeAt(uid.length - 1) + uid.length) % 4 : 0
                        property bool long_: false
                        Component.onCompleted: long_ = true
                        width: list.width; height: it.e ? Math.max(60, words.implicitHeight + 20) : 46
                        clip: grow.running
                        Behavior on height { enabled: Motion.on && row.long_; NumberAnimation { id: grow; duration: Motion.pace(360); easing.type: Easing.InOutCubic } }
                        // seconds since the tip of the branch went by, or since it came into the list
                        property real fresh: 1000
                        readonly property real at: page.listTop - page.stemTop + y + (it.e ? 30 : 28)
                        readonly property real come: Math.min(fresh, root.settled ? 1000 : root.clock - root.due(Flowers.length + at - list.contentY))
                        readonly property real said: root.words * root.ease(0.14, 0.72, come)
                        readonly property real slip: 9 * (1 - root.ease(0.14, 0.95, come))

                        // the twig that holds it
                        Branch { id: twig; readonly property real off: root.line(row.at - 14)
                            x: page.stem - 8 * width / 100 + off; y: (row.it.e ? 30 : 28) - 30; width: 100 * (page.seat - page.stem - off) / 44; height: 64; source: sidePic; long_: -1; lod: 0.1
                            part: Qt.vector4d(row.kind / 5, 0, 0.2, 1); clock: row.come; visible: row.come > 0 }
                        Blooms { x: twig.x; y: twig.y; width: twig.width; height: twig.height; kind: 2; flowers: Flowers.sides[row.kind]; clock: row.come; visible: row.come > 0; dust: row.come < 2.4 ? 1 : 0 }

                        // a day, with its moon
                        MoonWidget { visible: !row.it.e; size: 20; autoPhase: false; glow: false; phase: row.it.at ? Ornaments.phaseFrac(new Date(row.it.at)) : 0
                            x: page.seat - width / 2; y: 30 - height / 2; opacity: row.said; scale: 0.7 + 0.3 * root.ease(0.14, 0.95, row.come) }
                        Text { textFormat: Text.PlainText
                            visible: !row.it.e; x: page.seat + 30 + row.slip; y: 30 - height / 2; opacity: row.said
                            text: row.it.day || ""; color: Theme.tint(Theme.gold, 0.90); font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(13)
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: !!row.it.e; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onEntered: if (ptr.moved(this, mouseX, mouseY)) list.currentIndex = row.index
                            onPositionChanged: function(m) { if (ptr.moved(this, m.x, m.y)) list.currentIndex = row.index }
                            onClicked: { list.currentIndex = row.index; root.touch(row.e) }
                        }
                        NoteSeat {
                            visible: !!row.it.e
                            x: page.seat - width / 2; y: 30 - height / 2; radius: 14.5
                            kind: row.e.category; picture: row.e.image; app: row.e.appName; desk: row.e.desk; icon: row.e.icon
                            property real worth: row.e.read ? 0.78 : 1
                            Behavior on worth { enabled: Motion.on && row.long_; NumberAnimation { duration: Motion.pace(420) } }
                            opacity: worth * root.words * root.ease(0.10, 0.62, row.come); scale: 0.78 + 0.22 * root.ease(0.10, 0.90, row.come)
                        }
                        NoteBloom { visible: !!row.it.e; opacity: root.words; x: page.seat - 14; y: 16; size: 19; open: row.e.read ? 0 : 1; turn: (row.kind * 37 + row.index * 13) % 72; show: Math.max(0, Math.min(1, (row.come - 0.30) / 1.1)); time: root.time }
                        Column {
                            id: words
                            visible: !!row.it.e; opacity: row.said
                            x: page.seat + 30 + row.slip; y: 10; width: parent.width - page.seat - 30 - page.edge; spacing: 1
                            Item {
                                width: parent.width; height: age.implicitHeight
                                Text { textFormat: Text.PlainText
                                    width: tools.x - 8; elide: Text.ElideRight
                                    text: row.e.appName; color: Qt.tint(Theme.moonstone, Theme.tint(row.hue, 0.70)); opacity: row.e.read ? 0.8 : 1
                                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.DemiBold; font.letterSpacing: 0.3
                                }
                                Row {
                                    id: tools
                                    anchors { right: age.left; rightMargin: 12; verticalCenter: age.verticalCenter }
                                    spacing: 12
                                    component Tool: Text {
                                        property bool on: false
                                        signal act()
                                        anchors.verticalCenter: parent.verticalCenter
                                        textFormat: Text.PlainText; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(13)
                                        color: over.containsMouse ? Theme.gold : Theme.textSecondary
                                        opacity: on ? 1 : 0; visible: opacity > 0
                                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 200 } }
                                        MouseArea { id: over; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.act() }
                                    }
                                    Tool {      // no cards of this program any more
                                        readonly property bool quiet: { Config.notifRules; return JournalState.rule(row.e.appName).mode === "quiet" }
                                        on: row.e.appName !== "" && (row.marked || quiet); text: quiet ? "\ue7f6" : "\ue7f4"
                                        onAct: JournalState.setRule(row.e.appName, "mode", quiet ? "" : "quiet")
                                    }
                                    Tool { on: row.marked; text: "\ue5cd"; onAct: root.drop(row.e) }
                                }
                                Text { textFormat: Text.PlainText
                                    id: age; anchors.right: parent.right
                                    text: JournalState.ageText(row.e.time, root.now, true); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                                }
                            }
                            Text { textFormat: Text.PlainText
                                visible: text !== ""; width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: row.wide ? 20 : 1
                                text: row.e.summary; color: row.e.read ? Theme.tint(Theme.moonstone, 0.82) : Theme.moonstone
                                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.weight: row.e.read ? Font.Normal : Font.DemiBold
                            }
                            Text { textFormat: Text.StyledText
                                visible: text !== ""; width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: row.wide ? 400 : 2
                                text: Logic.inLines(row.e.body); color: Theme.tint(Theme.moonstone, row.e.read ? 0.66 : 0.78); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                            }
                        }
                    }
                }
            }
        }
        Text { textFormat: Text.PlainText
            x: page.lead; y: page.footY; opacity: 0.85 * root.words * root.ease(0.75 * root.grow, 0.75 * root.grow + 0.7, root.clock)
            text: Config.t("journal.hints"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
        }
    }
}
