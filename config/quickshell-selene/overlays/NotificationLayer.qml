import "."
import ".."   // shell-root module — resolves the singletons from any subdir
import "../notif-logic.js" as Logic
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import QtQuick

// Notifications (§4.11): the cards at the upper right (NoteCard) and the line under them that leads to the journal. Every notification
// goes into the journal (JournalState); whether a card shows it is for Do Not Disturb, fullscreen windows and the user's rules to say
// (notif-logic.js). Four cards at most, one for each program.
//
// A card never lies under something: when a menu opens it closes, its time stands still, and it comes back when the menu has gone, unless
// it was read meanwhile. One that arrives while a menu is open shows itself above it; over a fullscreen window or a window of the bar only
// an urgent one does.
PanelWindow {
    id: root
    color: "transparent"
    screen: place
    visible: !anew
    anchors { top: true; right: true; bottom: true }
    implicitWidth: 398
    exclusiveZone: 0
    WlrLayershell.layer: raised ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "selene:notif"
    // the keyboard comes here only while an answer is being typed
    property string replyTo: ""       // the card that is answered
    WlrLayershell.keyboardFocus: replyTo !== "" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    HyprlandFocusGrab { windows: [root]; active: root.replyTo !== ""; onCleared: root.replyTo = "" }
    mask: Region { item: zone }       // all beside the cards is for the windows under it

    IpcHandler { target: "notifications"; function dismiss(): void { root.clearAll() } }

    // ── what they are ──────────────────────────────────────────────────────
    readonly property var times: ({ info: 6000, celestial: 8000, critical: 0, message: 12000, update: 10000 })
    function categorize(n) {
        if (n.urgency === NotificationUrgency.Critical) return "critical"
        var c = (n.hints && n.hints["category"]) ? String(n.hints["category"]) : ""
        var app = (n.appName || "").toLowerCase()
        if (c.indexOf("im") === 0 || c.indexOf("email") === 0 || /chat|messag|mail|thunder|discord|telegram|signal|whatsapp/.test(app)) return "message"
        if (/update|pacman|paru|upgrad|software/.test(app) || c.indexOf("transfer") === 0) return "update"
        if (/calendar|lunar|moon|selene/.test(app) || c.indexOf("x-selene") === 0) return "celestial"
        return "info"
    }
    // the words of a notification, on their own: the sender may take it back while its card is still going
    function read(n) {
        var h = n.hints || {}, v = h["value"], own = String(h["category"] || ""), chips = [], cat = categorize(n)
        for (var i = 0; n.actions && i < n.actions.length; i++) {
            var a = n.actions[i]       // a click on the card is "default", an answer has its own button
            if (a.identifier !== "default" && a.identifier !== "inline-reply" && chips.length < 4) chips.push({ id: a.identifier, text: a.text || "" })
        }
        // an urgent one, or a reminder of the user's own, waits to be read
        var base = cat === "critical" || own === "x-selene.reminder" ? 0 : n.expireTimeout > 0 ? Math.max(1000, n.expireTimeout) : times[cat]
        return { cat: cat, app: n.appName || "", title: n.summary || (n.body ? "" : Config.t("notif.blank")), body: n.body || "", picture: "" + (n.image || ""),
                 desk: n.desktopEntry || "", icon: n.appIcon || "", chips: chips, reply: !!n.hasInlineReply, hint: n.inlineReplyPlaceholder || "",
                 done: v === undefined || v === null || isNaN(Number(v)) ? -1 : Math.max(0, Math.min(1, Number(v) / 100)),
                 time: Logic.duration(Logic.ruleFor(Config.notifRules, n.appName), base, Config.notifScale), at: Date.now(),
                 loud: cat === "critical" || own === "x-selene.reminder" || own === "x-selene.note",
                 sound: h["suppress-sound"] === true ? "" : cat === "critical" ? "urgent" : own === "x-selene.reminder" ? "reminder" : "message" }
    }

    // ── the cards ──────────────────────────────────────────────────────────
    ListModel { id: cards }           // { key, going, held }, from the top
    property var piles: ({})          // key → { list: [{ n, uid, note }] newest first, born, late }
    property var byKey: ({})          // key → what its card says
    property int nextId: 0
    readonly property int maxVisible: 4
    property double now: Date.now()
    readonly property PointerSense hand: PointerSense {}
    // lines of an urgent one: four of them have to fit on the screen
    readonly property int roomy: Math.max(2, Math.min(8, Math.floor(((height - 160) / maxVisible - 90) / (Theme.textSM * 1.35))))

    function at(key) { for (var i = 0; i < cards.count; i++) if (cards.get(i).key === key) return i; return -1 }
    function tell(key) { var b = Object.assign({}, byKey), l = piles[key].list; b[key] = Object.assign({ count: l.length }, l[0].note); byKey = b }

    NotificationServer {
        keepOnReload: true
        actionsSupported: true
        imageSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        inlineReplySupported: true
        onNotification: function(n) { root.arrive(n) }
    }
    property double rang: 0
    property double alarmed: 0
    function log(note) { return { appName: note.app, desk: note.desk, icon: note.icon, summary: note.title, body: note.body, category: note.cat, image: note.picture, time: note.at, read: false } }
    function arrive(n) {
        var rule = Logic.ruleFor(Config.notifRules, n.appName), note = read(n), uid = 0
        note.id = nextId++
        // one that is only for now (volume, a new keyboard layout) has said so; one from before a restart of the shell is written down already
        if (rule.keep && !n.transient && !(n.lastGeneration && Config.notifHistoryDays > 0)) uid = JournalState.put(log(note), 0, note.done)
        if (!Logic.showToast(rule, note.loud, LunarConsoleState.dndEffective, full)) return
        n.tracked = true
        var m = { n: n, uid: uid, note: note, gone: false }
        if (n.closed && n.closed.connect) n.closed.connect(function() { root.lost(m) })
        // the sender changes it (a download that goes on): the same card, the same line in the journal
        var again = function() { root.changed(m) }
        ;["summary", "body", "image", "appIcon", "actions", "urgency", "hints", "expireTimeout"].forEach(function(p) { var s = n[p + "Changed"]; if (s && s.connect) s.connect(again) })

        now = Date.now()
        var key = ""
        if (note.time > 0 && Config.notifGroup) for (var i = 0; i < cards.count; i++) {
            var c = cards.get(i), top = piles[c.key].list[0]
            if (!c.going && c.key !== replyTo && top && top.note.time > 0 && Logic.key(top.note.app) === Logic.key(note.app)) key = c.key
        }
        if (key !== "") { piles[key].list.unshift(m); piles[key].born = menus; tell(key); settle() }
        else {
            key = "n" + note.id
            piles[key] = { list: [m], born: menus, late: taking }; tell(key)
            if (!showing) hand.reset()
            cards.insert(0, { key: key, going: false, held: holds(key) })
            thin(key); settle(); arrange()
        }
        if (note.sound && now - (note.sound === "message" ? rang : alarmed) > 400) { rang = now; if (note.sound !== "message") alarmed = now; Sounds.play(note.sound) }      // several at once: one sound, but an urgent one is always heard
    }
    // four at most: the oldest that would leave by itself goes (it stays in the journal); one that waits only when all of them do
    function thin(fresh) {
        var all = []
        for (var i = 0; i < cards.count; i++) { var c = cards.get(i); if (!c.going) all.push(c.key) }
        if (all.length <= maxVisible) return
        var can = all.filter(function(k) { return k !== fresh && k !== replyTo }), soon = can.filter(function(k) { return byKey[k].time > 0 })
        send((soon.length ? soon : can).reduce(function(a, b) { return byKey[b].at < byKey[a].at ? b : a }), true)
    }
    property var late: []             // changed messages; several signals come for one change
    function changed(m) { if (late.indexOf(m) < 0) late.push(m); Qt.callLater(renew) }
    function renew() {
        var list = late; late = []
        list.forEach(function(m) {
            if (m.gone || !m.n) return
            var note = read(m.n); note.id = m.note.id
            if (JSON.stringify(Object.assign({}, note, { at: 0 })) === JSON.stringify(Object.assign({}, m.note, { at: 0 }))) return
            m.note = note; now = note.at
            if (m.uid) m.uid = JournalState.put(log(note), m.uid, note.done)
            for (var k in piles) if (piles[k].list[0] === m) { piles[k].born = menus; tell(k) }
        })
        settle()
    }
    function lost(m) {                // the sender took it back
        if (m.gone) return
        m.gone = true
        for (var k in piles) {
            var l = piles[k].list, i = l.indexOf(m); if (i < 0) continue
            if (l.length === 1) send(k, true); else { l.splice(i, 1); tell(k) }
        }
    }
    // a card goes. over: its time has run out, or there are too many; else the user has seen it and put it away
    function send(key, over) {
        var i = at(key); if (i < 0 || cards.get(i).going) return
        var list = piles[key].list; piles[key].list = []
        cards.setProperty(i, "going", true)
        if (replyTo === key) replyTo = ""
        if (!over) JournalState.markRead(list.map(function(m) { return m.uid }))
        list.forEach(function(m) { if (m.gone) return; m.gone = true; try { over ? m.n.expire() : m.n.dismiss() } catch (e) {} })
        settle(); arrange()
    }
    function clearAll() { for (var i = 0; i < cards.count; i++) send(cards.get(i).key, false) }

    function away(key) { Qt.callLater(clean) }        // its closing is over (or it waits, unseen)
    function clean() {
        var b = Object.assign({}, byKey), fewer = false
        for (var i = cards.count - 1; i >= 0; i--) {
            var c = cards.get(i), s = slots.itemAt(i)
            if (c.going && (!s || s.here <= 0)) { delete piles[c.key]; delete b[c.key]; cards.remove(i); fewer = true }
        }
        if (fewer) byKey = b
        if (moving && !visibleOnes()) { place = wished; moving = false; settle() }
        arrange()
    }
    function visibleOnes() { for (var i = 0; i < cards.count; i++) { var s = slots.itemAt(i); if (s && s.here > 0) return true } return false }

    // ── what the user does ─────────────────────────────────────────────────
    function newest(key) { var l = piles[key] ? piles[key].list : []; return l.length ? l[0] : null }
    // an answer closes the message at once. That is not the sender taking it back (`lost`): the card goes as a read one
    function act(m, f) { m.gone = true; f(); m.gone = !m.n.tracked }
    function open(key) {              // a click on the card: what the program does on a click, else its window
        var m = newest(key); if (!m) return
        var a = m.n && m.n.actions ? Array.prototype.find.call(m.n.actions, function(x) { return x.identifier === "default" }) : null
        if (a) act(m, function() { a.invoke() }); else focusApp(m.note)
        send(key, false)
    }
    function press(key, id) {
        var m = newest(key), a = m && m.n && m.n.actions ? Array.prototype.find.call(m.n.actions, function(x) { return x.identifier === id }) : null
        var stays = m && m.n && m.n.resident        // buttons of something that goes on (a player): the card stays
        if (a) act(m, function() { a.invoke() })
        if (!stays) send(key, false)
    }
    function answer(key, text) { var m = newest(key); replyTo = ""; if (m && m.n) act(m, function() { m.n.sendInlineReply(text) }); send(key, false) }
    // the window a notification came from. Most give no "default" action: matched by name
    function focusApp(note) {
        if (!ToplevelManager.toplevels) return
        var key = (note.desk || note.app).toLowerCase().replace(/\.desktop$/, ""); if (key === "") return
        var tls = ToplevelManager.toplevels.values
        for (var i = 0; i < tls.length; i++) {
            var aid = ((tls[i].appId || "") + "").toLowerCase()
            if (aid === "" || aid !== key && aid.indexOf(key) < 0 && key.indexOf(aid) < 0) continue
            // real focus dispatch so the view follows across workspaces (activate() does not with focus_on_activate off)
            var hts = Hyprland.toplevels ? Hyprland.toplevels.values : []
            for (var j = 0; j < hts.length; j++) if (hts[j].wayland === tls[i] && hts[j].address) {
                Workspaces.goWindow(hts[j].address); return
            }
            tls[i].activate(); return
        }
    }

    // ── what lies above them ───────────────────────────────────────────────
    property int menus: 0             // how many menus (and windows of the bar) have opened so far
    property string menu: ""          // the open one, until it has nearly gone
    readonly property bool taking: ModalState.active === "capture"        // the cards may be what is wanted on the picture: they stay as they are
    readonly property bool full: !!(ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen)
    // what hangs from the bar where the cards stand: a window or the menu of a tray icon (ordinary cards wait, an urgent one stands
    // below it), or a slider (all move below it). `foot` is its lower edge
    readonly property var hangs: PopoverManager.active !== "" ? PopoverManager : TrayMenuState.open ? TrayMenuState : FlyoutManager.active !== "" ? FlyoutManager : null
    readonly property bool near: hangs !== null && hangs.anchorX > (screen ? screen.width : width) - 540 && (!hangs.screen || hangs.screen === screen)
    readonly property bool beside: near && hangs !== FlyoutManager
    readonly property real wantDrop: near ? Math.max(0, (hangs.foot || 0) + 18 - cardsTop) : 0
    readonly property int cardsTop: 56
    property real drop: 0
    onWantDropChanged: {
        dropAnim.stop(); if (!Motion.on) { drop = wantDrop; return }
        dropWait.duration = near && !beside ? 0 : gone.interval; dropAnim.start()        // the ones that wait go first, and what closes goes first
    }
    SequentialAnimation { id: dropAnim
        PauseAnimation { id: dropWait }
        NumberAnimation { target: root; property: "drop"; to: root.wantDrop; duration: Motion.pace(260); easing.type: Easing.InOutSine }
    }
    readonly property bool asleep: Motion.covered         // locked, or the screensaver: nobody sees them
    property bool bar: false          // the same, until it has nearly gone
    readonly property bool under: menu !== "" || full || bar
    property bool showing: false      // there is a card to be seen
    property bool counting: false
    property bool raised: false
    property bool anew: false
    onTakingChanged: settle()
    onFullChanged: settle()
    onBesideChanged: if (beside) { past.stop(); menus++; bar = true; settle() } else past.restart()
    onAsleepChanged: settle()
    onUnderChanged: settle()
    Connections {
        target: ModalState
        function onActiveChanged() {
            var a = ModalState.active
            if (a === "" || a === "capture") { if (root.menu !== "") gone.restart(); return }
            gone.stop(); root.menus++; root.menu = a; root.replyTo = ""; root.settle()
        }
    }
    Timer { id: gone; interval: Motion.on ? Math.round(Motion.shutDur * 0.6) : 1; onTriggered: { root.pick(); root.menu = ""; root.settle() } }
    Timer { id: past; interval: gone.interval; onTriggered: { root.bar = false; root.settle() } }
    Timer { interval: Motion.pace(700); running: root.raised && !root.under; onTriggered: root.raised = false }
    function pick() {                 // what the journal has shown does not come back
        for (var i = 0; i < cards.count; i++) {
            var c = cards.get(i), l = piles[c.key].list
            if (c.held && !c.going && l.every(function(m) { return m.uid > 0 && JournalState.isRead(m.uid) })) send(c.key, true)
        }
    }
    function holds(key) {
        var g = piles[key], loud = byKey[key].loud
        return moving || asleep || menu === "journal" || (menu !== "" || bar) && g.born < menus || g.late && taking || !loud && (full || bar)
    }
    function settle() {
        var any = false, count = false
        for (var i = 0; i < cards.count; i++) {
            var c = cards.get(i); if (c.going) continue
            var h = holds(c.key); if (c.held !== h) cards.setProperty(i, "held", h)
            if (!h) { any = true; if (byKey[c.key].time > 0) count = true }
        }
        if (any && under && !raised) {
            raised = true
            // another layer counts from the next picture on, and behind a fullscreen window there is none: it becomes a new window
            if (full && !showing) { anew = true; anew = false }
        }
        if (any && !showing) now = Date.now()
        showing = any; counting = count
    }

    // the screen with the keyboard. Cards that stand on another one close there and open here, once it is clear that the user stays
    property var place: null
    property bool moving: false
    readonly property var wished: {
        var name = Hyprland.focusedMonitor?.name ?? "", all = Quickshell.screens
        for (var i = 0; i < all.length; i++) if (all[i].name === name) return all[i]
        return null
    }
    function follow() {
        if (!wished || wished === place) return
        var all = Quickshell.screens, known = false
        for (var i = 0; i < all.length; i++) if (all[i] === place) known = true
        if (known && visibleOnes()) { moving = true; settle(); clean() } else { place = wished; moving = false; settle() }
    }
    onWishedChanged: if (showing) stay.restart(); else follow()
    onShowingChanged: if (!showing && !moving) follow()
    Timer { id: stay; interval: 600; onTriggered: root.follow() }
    Component.onCompleted: follow()

    // ── time ───────────────────────────────────────────────────────────────
    signal tick(real ms)
    Timer {
        property double last: 0
        interval: Motion.on ? 40 : 500; repeat: true; running: root.counting && !root.taking
        onRunningChanged: last = Date.now()
        onTriggered: { var t = Date.now(), ms = Math.max(0, Math.min(t - last, 4 * interval)); last = t; root.tick(ms) }
    }
    Timer { interval: 15000; repeat: true; running: root.showing; onTriggered: root.now = Date.now() }

    // ── where they stand ───────────────────────────────────────────────────
    property real foot: 0
    function arrange() {
        var y = 0
        for (var i = 0; i < cards.count; i++) {
            var s = slots.itemAt(i); if (!s) continue
            if (!s.going && !s.held) s.put(y); else if (s.here > 0) s.put(Math.max(s.want, y))       // one that goes is not pulled about
            if (!s.gap) y = s.want + s.height + 12
        }
        foot = y
    }
    Item {
        id: zone

        x: 24; y: root.cardsTop + root.drop; width: 350; height: root.showing ? root.foot + line.height : 0
        Repeater { id: slots; model: cards; NoteCard { home: root } }

        // the way to the journal, only while cards are there
        Text { textFormat: Text.PlainText
            id: line
            readonly property bool on: root.showing && !root.under && JournalState.unread > 0
            property int count: 0             // does not run down to 0 while it goes
            Binding on count { when: line.on; value: JournalState.unread; restoreMode: Binding.RestoreNone }
            anchors.right: parent.right; anchors.rightMargin: 10
            y: root.foot + 2 + (on ? 0 : 6)
            opacity: on ? 1 : 0; visible: opacity > 0
            text: Config.t("notif.journal_cta") + " · " + count + Config.t("notif.unread_suffix") + " →"
            color: way.containsMouse ? Theme.gold : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            Behavior on y { enabled: Motion.on && line.visible; SmoothedAnimation { duration: Motion.pace(260); velocity: -1 } }
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.InOutSine } }
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } }
            WordPlate {}
            MouseArea { id: way; anchors { fill: parent; margins: -6 } enabled: line.on; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: JournalState.show() }
        }
    }
}
