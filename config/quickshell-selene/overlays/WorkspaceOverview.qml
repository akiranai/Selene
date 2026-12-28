import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import "../seats-logic.js" as Seats

// Workspace selector — Espaces de travail (workspace-selector-redesign, supersedes §4.7 +
// the cluster overview). Orrery-style disc: workspace shards orbit the rim, the centre
// alidade shows the selected workspace's window list. Active (gold) vs selected (starlight)
// are distinct. Shows the FOCUSED monitor's workspaces (pinned per-monitor here).
// Windows can be dragged onto a shard; the centre shows live previews. Not done: shard reorder.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !visible || closeAnim.running ? WlrKeyboardFocus.None : lend ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:overview"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler { target: "overview"; function toggle(): void { root.toggle() } }
    Connections {
        target: ModalState
        function onCall(name) { if (name === "overview") root.open() }
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "overview" && root.visible) root.close() }
    }

    property string mon: ""                // focused monitor (set on open)
    property int activeWs: -1
    property int selectedWs: -1
    property var clientsByWs: ({})          // wsId -> [{cls,title,addr,fhid}]
    property int clientsRev: 0
    property bool known: false             // the list is from this opening

    readonly property var spacesNow: {
        var l = Workspaces.byMon[mon] || []
        var ids = []; for (var i=0;i<l.length;i++) ids.push(l[i].id)
        ids.sort(function(a,b){ return a-b }); return ids
    }
    property var wsList: []                 // the same, but it holds still while the menu goes
    function take() { if (!closeAnim.running) wsList = spacesNow }
    onSpacesNowChanged: take()
    onWsListChanged: if (visible && wsList.length && wsList.indexOf(selectedWs) < 0) pick(wsList.indexOf(activeWs) < 0 ? wsList[0] : activeWs)      // the chosen one is gone
    function wsObj(id) { var l = Workspaces.byMon[mon] || []; for (var i=0;i<l.length;i++) if (l[i].id===id) return l[i]; return null }
    function winsFor(id) { return clientsByWs[id] || [] }
    // hyprctl client address → Wayland Toplevel (for ScreencopyView thumbnails)
    function toplevelFor(addr) {
        if (!addr) return null
        var a = ("" + addr).replace("0x", "")
        var hts = Hyprland.toplevels ? Hyprland.toplevels.values : []
        for (var i = 0; i < hts.length; i++)
            if (("" + hts[i].address).replace("0x", "") === a) return hts[i].wayland
        return null
    }
    function roman(n) { var m=[[10,"X"],[9,"IX"],[5,"V"],[4,"IV"],[1,"I"]],r=""; for(var i=0;i<m.length;i++) while(n>=m[i][0]){r+=m[i][1];n-=m[i][0]} return r||"·" }
    function sigil(cls) { var h=0x811c9dc5; cls=cls||""; for(var i=0;i<cls.length;i++){h^=cls.charCodeAt(i);h=(h*0x01000193)>>>0} return "sigil-0"+((h%6)+1)+".svg" }

    function open() {
        // Workspaces is reactive (self-updates from Hyprland's event socket) — no refresh needed.
        closeAnim.stop(); eclipseGlow = 0; lend = false
        var m = Hyprland.focusedMonitor
        if (m) { mon = m.name; activeWs = m.activeWorkspace ? m.activeWorkspace.id : -1 }
        take(); pick(activeWs)      // always from where one is, not from what was chosen last
        if (!visible) known = false      // only called back while it goes: the pictures stay
        ask()
        ModalState.requestOpen("overview"); if (CarouselManager.styled) prog = 1; visible = true; anim.restart(); keySink.forceActiveFocus()
    }
    function close() { if (closeAnim.running) return; dropWindow(true); anim.stop(); ModalState.released("overview"); closeAnim.start() }
    function toggle(){ (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed
    function step(d) { var n = wsList.length; if (n) pick(wsList[(Math.max(0, wsList.indexOf(selectedWs)) + d + n) % n], d) }
    // another space in the middle: the old words leave, the new ones come from the side one went to
    property int shownWs: -1               // whose things stand there
    property int way: 1
    property real turnP: 1
    property real aside: 0
    property bool swapping: false
    function pick(id, d) {
        way = d || (wsList.indexOf(id) < wsList.indexOf(selectedWs) ? -1 : 1); selectedWs = id
        turnOut.stop(); turnIn.stop()
        if (!Motion.on || !visible) { turnP = 1; aside = 0; show() }
        else if (shownWs !== id) turnOut.start(); else turnIn.start()
    }
    function show() { swapping = true; shownWs = selectedWs; winFrom = 0; swapping = false }
    SequentialAnimation { id: turnOut
        NumberAnimation { target: root; property: "turnP"; to: 0; duration: 90; easing.type: Easing.InCubic }
        ScriptAction { script: { root.show(); root.aside = 14 * root.way; turnIn.start() } }
    }
    ParallelAnimation { id: turnIn
        NumberAnimation { target: root; property: "turnP"; to: 1; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "aside"; to: 0; duration: 180; easing.type: Easing.OutCubic }
    }
    // Lua Hyprland: `dispatch workspace N` is parsed as Lua and errors; the working form is
    // hl.dsp.focus({workspace="N"}) (also creates N on demand, pinned to its monitor by rule).
    function gotoWs(id) { leaveFor("hl.dsp.focus({workspace=\"" + id + "\"})") }
    // When this surface lets go of the keyboard, Hyprland gives it back to the window that had it before, and goes to that
    // window's space. So: close first, and ask for the new place just after (the switcher does the same)
    property string _goto: ""
    Timer { id: gotoTimer; interval: 40; onTriggered: Quickshell.execDetached(["hyprctl", "dispatch", root._goto]) }
    function leaveFor(what) { close(); _goto = what; gotoTimer.restart() }
    function commit() { if (selectedWs > 0) gotoWs(selectedWs); else close() }
    // next free workspace id in this monitor's block of ten (1-10, 11-20, …); an id open on ANY
    // monitor is taken, or "new workspace" would just jump to the other screen
    function nextFreeWs() {
        var used = {}, bm = Workspaces.byMon
        for (var m in bm) for (var k = 0; k < bm[m].length; k++) used[bm[m][k].id] = true
        var base = Math.floor((Math.max(activeWs, 1) - 1) / 10) * 10 + 1
        for (var i = base; i < base + 10; i++) if (!used[i]) return i
        return -1
    }
    // one place more than there are spaces, for a new one; none when all ten are there
    readonly property var seatIds: wsList.concat(nextFreeWs() > 0 ? [-2] : [])
    readonly property int seats: Math.max(1, seatIds.length)
    readonly property var nameRoom: crown.lake ? Seats.widths(seats, crown.plate, 124) : []
    function nameOf(id) { var o = wsObj(id); return o && o.name && o.name !== String(id) ? o.name : "" }      // a space without a name of its own is called by its number
    function focusWin(addr) { leaveFor("hl.dsp.focus({window=\"address:" + addr + "\"})") }
    function createWs() { var n = nextFreeWs(); if (n > 0) gotoWs(n); else close() }

    // ── drag-window-to-shard ──
    property var dragWin: null            // {cls,title,addr} being dragged
    property real dragX: 0                // cursor in disc coords
    property real dragY: 0
    property int dropWs: -1               // shard under cursor; -1 none · -2 = add-shard
    function moveWinToWs(addr, wsId) {
        // Lua-Hyprland: classic `movetoworkspacesilent` is parsed as Lua and errors; the working
        // form is the friendly dispatch API with a window selector. `follow=false` keeps the view
        // put (don't yank the user to the target workspace) — verified live (silent=true is ignored).
        moving.what = "hl.dsp.window.move({workspace=\"" + wsId + "\", window=\"address:" + addr + "\", follow=false})"
        // here at once; the list from Hyprland follows when it has moved
        var by = {}, w = null
        for (var k in clientsByWs) by[k] = clientsByWs[k].filter(function(c) { if (c.addr === addr) w = c; return c.addr !== addr })
        lend = w !== null && w.fhid === 0; moving.interval = lend ? 40 : 0; moving.restart(); moved.restart()
        if (w) { by[wsId] = [w].concat(by[wsId] || []); clientsByWs = by; clientsRev++ }
    }
    // The window that had the keyboard leaves while this menu does not hold on to it: only then Hyprland chooses another one
    // of this space. Else it goes after that window as soon as the menu closes.
    property bool lend: false
    Timer { id: moving; property string what: ""; onTriggered: Quickshell.execDetached(["hyprctl", "dispatch", what]) }
    Timer { id: moved; interval: 400; onTriggered: { root.lend = false; root.askAgain() } }      // whatever became of it
    signal winDropped(int ws, real dx, real dy)   // a window actually landed on a shard
    function dropWindow(off) {
        if (!dragWin) return
        var to = off ? -1 : dropWs === -2 ? nextFreeWs() : dropWs === shownWs ? -1 : dropWs
        if (to > 0) { moveWinToWs(dragWin.addr, to); winDropped(dropWs, dragX, dragY) } else if (Motion.on) home.restart()
        dragWin = null; dropWs = -1; dragVX = 0
    }
    // let go on nothing: it goes back to where it was taken
    property point homeAt
    ParallelAnimation { id: home
        NumberAnimation { target: root; property: "dragX"; to: root.homeAt.x; duration: 180; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "dragY"; to: root.homeAt.y; duration: 180; easing.type: Easing.InOutSine }
    }
    property real dragVX: 0               // horizontal drag velocity → ghost tilt
    // nearest shard centre (r=210) to a point in disc coords → wsId, -2 for add-shard, or -1
    function shardAt(dx, dy) {
        var n = wsList.length, best = -1, bestD = 42*42
        for (var i=0; i<seats; i++) {
            var ang = (i / seats) * 360
            var sxp = 260 + (crown.lake ? 194 : 210) * Math.sin(ang*Math.PI/180)
            var syp = 260 - (crown.lake ? 194 : 210) * Math.cos(ang*Math.PI/180)
            var ddx = dx - sxp, ddy = dy - syp, d2 = ddx*ddx + ddy*ddy
            if (d2 < bestD) { bestD = d2; best = (i === n) ? -2 : wsList[i] }
        }
        return best
    }

    Process {
        id: meta
        command: ["sh","-c","echo \"{\\\"m\\\":$(hyprctl -j monitors),\\\"c\\\":$(hyprctl -j clients)}\""]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ meta.buf += t } }
        onExited: function() {
            try {
                var d = JSON.parse(meta.buf)
                for (var i=0;i<d.m.length;i++) if (root.mon ? d.m[i].name === root.mon : d.m[i].focused) { root.mon = d.m[i].name; root.activeWs = d.m[i].activeWorkspace.id; break }      // the screen stays the one it was opened on
                var by = {}
                for (var j=0;j<d.c.length;j++){ var c=d.c[j]; var w=c.workspace?c.workspace.id:-1; if(!(w>0)) continue; if(!by[w]) by[w]=[]; by[w].push({cls:c.class||c.initialClass||"?", title:c.title||"", addr:c.address, fhid:c.focusHistoryID}) }
                for (var k in by) by[k].sort(function(a,b){ return a.fhid - b.fhid })
                root.clientsByWs = by; root.clientsRev++; root.known = true
                if (root.dragWin && !d.c.some(function(c) { return c.address === root.dragWin.addr })) root.dropWindow(true)      // closed in the hand
                if (root.wsList.indexOf(root.selectedWs) < 0) root.pick(root.activeWs)
            } catch(e) {}
            meta.buf = ""
        }
    }

    // windows that come, go, move or get another title while the menu is open
    Connections {
        target: Hyprland; enabled: root.visible && !closeAnim.running
        function onRawEvent(e) {
            if (e.name === "movewindowv2") root.lend = false
            if (/^(openwindow|closewindow|movewindowv2|createworkspacev2|destroyworkspacev2)$/.test(e.name)) root.askAgain()
            else if (e.name === "windowtitlev2" && !again.running) { again.interval = 300; again.start() }      // some change ten times a second
        }
    }
    function ask() { Hyprland.refreshToplevels(); meta.running = true }      // sizes: see ArcanumPreview
    function askAgain() { again.interval = 50; again.restart() }
    Timer { id: again; onTriggered: if (root.visible) { if (meta.running) restart(); else root.ask() } }

    property real prog: 0
    readonly property real words: Math.max(0, (10 * prog - 1) / 9)      // above and below the clock: not before the lake is there
    // disc-family duration (was a short 300ms) — gives the shard cascade room to breathe
    NumberAnimation { id: anim; target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Motion.easeOpen }
    // window-list cascade clock — runs when the disc opens
    property real winReveal: 1
    // the plate in the middle holds three windows, or four in short rows; the wheel goes through the rest
    readonly property var winList: { clientsRev; return winsFor(shownWs) }
    readonly property int winCount: winList.length
    readonly property bool shortRows: crown.lake && winCount > 3
    readonly property int winShown: Math.min(crown.lake ? (winCount > 3 ? 4 : 3) : 7, winCount)
    property int winFrom: 0
    onWinCountChanged: winFrom = Math.max(0, Math.min(winFrom, winCount - winShown))
    property real scroll: winFrom            // the whole list moves as one sheet, so rows never come closer to each other
    Glide on scroll {}
    property bool rolling: false
    function rollWins(d) { if (dragWin) return; rolling = true; winFrom = Math.max(0, Math.min(winFrom + d, winCount - winShown)); rolling = false }
    // what comes and goes while one looks: it fades, and the others make room
    readonly property bool glide: Motion.on && prog === 1 && !swapping
    component Glide: Behavior { enabled: root.glide; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.InOutSine } }
    component Kept: QtObject {             // a list whose lost ones stay for the time of their fading
        id: kept
        property var now: []
        property var all: []
        onNowChanged: {
            var l = now.slice()
            if (root.glide) { for (var i = 0; i < all.length; i++) if (now.indexOf(all[i]) < 0) l.push(all[i]); sweep.restart() }
            all = l
        }
        property Timer sweep: Timer { interval: 260; onTriggered: kept.all = kept.now }
    }
    property real tight: shortRows ? 1 : 0           // 0 a high row with the program over the title, 1 a short one
    property real rowsN: winShown
    property real moreP: winCount > winShown ? 1 : 0
    property real noneP: winCount ? 0 : 1
    Glide on tight {}
    Glide on rowsN {}
    Glide on moreP {}
    Glide on noneP {}
    readonly property real rowH: 40 - 17 * tight
    readonly property real rowStep: rowH + 5 - 2 * tight
    onProgChanged: if (prog === 0) winReveal = 0
    onVisibleChanged: if (visible) bumpWinReveal()
    function bumpWinReveal() { if (!Motion.on) { winReveal = 1; return } winReveal = 0; winRevealAnim.restart() }
    NumberAnimation { id: winRevealAnim; target: root; property: "winReveal"; from: 0; to: 1; duration: Motion.summonDur; easing.type: Easing.Linear }
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    // shared phase clock for the card-life shader (0 -> 200 pi wraps seamlessly)
    property real lifeTime: 0
    NumberAnimation on lifeTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: root.visible && Motion.on
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : 1; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0 } }
    }

    MouseArea { anchors.fill: parent; onClicked: root.close() }
    HoverHandler { id: parHover; enabled: root.visible && Motion.on }
    Binding { target: ModalState; property: "parX"; value: parHover.hovered ? (parHover.point.position.x / root.width - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: parHover.hovered ? (parHover.point.position.y / root.height - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) {
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Right) { CarouselManager.next(); e.accepted = true; return }
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Left)  { CarouselManager.prev(); e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
            else if (root.dragWin) e.accepted = true         // its row has to stay as long as it is held
            else if (e.key === Qt.Key_Left)  { root.step(-1); e.accepted = true }
            else if (e.key === Qt.Key_Right) { root.step(1);  e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.commit(); e.accepted = true }
            else if (e.key === Qt.Key_Home) { if (root.wsList.length) root.pick(root.wsList[0]); e.accepted = true }
            else if (e.key === Qt.Key_End)  { if (root.wsList.length) root.pick(root.wsList[root.wsList.length-1]); e.accepted = true }
            else if (e.key >= Qt.Key_0 && e.key <= Qt.Key_9) {      // the first to the tenth of this screen
                var n = Math.floor((Math.max(root.activeWs, 1) - 1) / 10) * 10 + (e.key - Qt.Key_0 || 10)
                if (root.wsList.indexOf(n) >= 0) root.pick(n)
                e.accepted = true
            }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    DiscVeil {
        id: veil; menu: "overview"; shown: root.visible; prog: root.prog; closing: closeAnim.running; zoom: Theme.discScale("workspaces", root.height)
        DiscCrown { id: crown; host: veil; plate: 130; choice: { var i = root.wsList.indexOf(root.selectedWs); return i < 0 ? -1 : i / root.seats * 360 } }
    Item {
        id: scaleWrap
        anchors.fill: parent; scale: veil.zoom
        opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

    // ── title + status ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 294 - height   // sits on the rim, whatever the text size
        spacing: 2; opacity: root.words * veil.clear(0)
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("workspaces.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight }
        Text { textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            property int occ: { var n=0; for(var i=0;i<root.wsList.length;i++) if (root.winsFor(root.wsList[i]).length>0) n++; return n }
            property int tot: { root.clientsRev; var n=0; for(var i=0;i<root.wsList.length;i++) n+=root.winsFor(root.wsList[i]).length; return n }
            text: (occ + "/" + root.wsList.length + Config.t("workspaces.status_spaces") + tot + Config.t(tot === 1 ? "workspaces.status_window_active" : "workspaces.status_windows_active") + root.roman(root.activeWs))
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2
            SoftShade {}
        }
    }

    // ════════════════════ disc ════════════════════
    Item {
        id: disc
        // opening surge — a gold flare laps the rim as the disc summons (card-life)
        DiscSurge { anchors.fill: parent; trigger: root.visible; z: 60 }
        anchors.centerIn: parent
        width: 520; height: 520
        // open: gentle settle · close: collapse toward the centre (eclipse)
        scale: (0.94 + root.prog*0.06) * Motion.grow(root.prog, closeAnim.running)
        opacity: root.prog
        // pointer-depth parallax — the disc drifts a touch opposite the cursor
        transform: [
            Translate { x: Dial.leanX; y: Dial.leanY },
            // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
            Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
        ]
        function px(r, deg) { return 260 + r * Math.sin(deg*Math.PI/180) }
        function py(r, deg) { return 260 - r * Math.cos(deg*Math.PI/180) }

        Repeater {
            model: [105, 165, 210]
            Rectangle { visible: !crown.lake; anchors.centerIn: parent; width: modelData*2; height: width; radius: width/2; color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
        }
        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor; visible: !crown.lake }
        Rectangle { visible: !crown.lake && decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            visible: !crown.lake
            RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
            Repeater { model: 72; Rectangle { width: 1; height: index%6===0?6:3; color: Theme.tint(Theme.gold, index%6===0?0.5:0.25); x: 258-width/2; y: 0; transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } } }
        }

        // ── workspace shards (orbit r=210) ──
        Kept { id: seatsKept; now: root.seatIds }
        Repeater {
            model: ScriptModel { values: seatsKept.all }      // the last one: a new space
            Item {
                id: shard
                required property int modelData
                required property int index
                readonly property bool isAdd: modelData === -2
                readonly property int wsId: isAdd ? -1 : modelData
                readonly property int at: root.seatIds.indexOf(modelData)
                readonly property real goal: { var l = root.seatIds, i = l.indexOf(modelData); return i < 0 ? -1 : i / l.length * 360 }
                onGoalChanged: if (goal >= 0) ang = goal            // its space is gone: it fades where it stands
                property bool born: false
                Component.onCompleted: { ang = Math.max(0, goal); born = true }
                property real here: born && goal >= 0 ? 1 : 0
                Behavior on here { enabled: root.glide; NumberAnimation { duration: 200; easing.type: Easing.InOutSine } }
                property bool isActive: !isAdd && wsId === root.activeWs
                property bool isSelected: !isAdd && wsId === root.selectedWs
                property bool dropTarget: root.dragWin !== null && (isAdd ? root.dropWs === -2 : root.dropWs === wsId)
                property int winCount: { root.clientsRev; return isAdd ? 0 : root.winsFor(wsId).length }
                property real ang: 0
                Behavior on ang { enabled: shard.born && root.glide; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutSine } }      // one more, one less: they make room
                property real lift: 0
                SequentialAnimation on lift {
                    running: root.visible; loops: Animation.Infinite
                    NumberAnimation { to: 3; duration: 2200 + (index*131)%1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -3; duration: 2200 + (index*131)%1600; easing.type: Easing.InOutSine }
                }
                // landing pop when a window is dropped onto this shard
                property real dropPop: 1
                Connections {
                    target: root
                    function onWinDropped(ws, dx, dy) {
                        if (Motion.on && ((shard.isAdd && ws === -2) || ws === shard.wsId)) dropPopAnim.restart()
                    }
                }
                SequentialAnimation { id: dropPopAnim
                    NumberAnimation { target: shard; property: "dropPop"; to: 1.28; duration: 110; easing.type: Easing.OutCubic }
                    NumberAnimation { target: shard; property: "dropPop"; to: 1.0; duration: Motion.pace(260); easing.type: Easing.OutBack }
                }
                // constellation-forming entrance — each shard sweeps into orbit on its beat
                Cascade { id: shCas; index: Math.max(0, shard.at); progress: root.prog; lead: 0.15; beat: Math.min(0.06, 0.35 / root.seats); span: 0.5 }
                readonly property real come: shCas.p * here
                opacity: come
                property real sc: (isActive ? (crown.lake ? 1.12 : 1.2) : dropTarget ? 1.12 : hov.hovered ? 1.04 : 1.0) * (0.7 + 0.3 * come)
                Behavior on sc { enabled: Motion.on; NumberAnimation { duration: 140 } }
                x: disc.px(((crown.lake ? 194 : isActive ? 205 : 210) + lift) * (0.88 + 0.12 * come), ang); y: disc.py(((crown.lake ? 194 : isActive ? 205 : 210) + lift) * (0.88 + 0.12 * come), ang)

                Rectangle {
                    visible: shard.isActive
                    anchors.centerIn: hex; width: 80; height: 80; radius: 40
                    color: Theme.tint(Theme.gold, 0.16); z: -1
                    scale: breath
                    property real breath: 1
                    SequentialAnimation on breath { running: shard.isActive && root.visible; loops: Animation.Infinite
                        NumberAnimation { to: 1.06; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0;  duration: 1800; easing.type: Easing.InOutSine } }
                }

                Item {
                    id: hex
                    width: 46; height: 64; x: -23; y: -32
                    scale: shard.sc * shard.dropPop
                    HoverHalo { hovered: hov.hovered; tint: shard.isActive ? Theme.gold : Theme.crystal; pad: 7; strength: 0.30 }

                    // living rim (card-life): the ACTIVE workspace's crystal burns
                    // gently; a flare laps the hex when a window is dropped on it
                    // or the selection steps onto it
                    property real surgeP: 1
                    NumberAnimation { id: shardSurge; target: hex; property: "surgeP"; from: 0; to: 1
                                      duration: Motion.pace(600); easing.type: Easing.OutQuad }
                    Connections {
                        target: shard
                        function onIsSelectedChanged() { if (shard.isSelected && root.visible && Motion.on) shardSurge.restart() }
                    }
                    Connections {
                        target: root
                        function onWinDropped(ws, dx, dy) {
                            if (Motion.on && ws === shard.wsId) shardSurge.restart()
                        }
                    }
                    property real fireOn: shard.isActive ? 0.55 : 0
                    Behavior on fireOn { enabled: Motion.on; NumberAnimation { duration: Motion.pace(300) } }
                    Image { id: shardRimSrc;  visible: false; anchors.fill: shardLife
                            source: Config.assetUrl("ui/shard-rim.png");  sourceSize: Qt.size(94, 112); asynchronous: true }
                    Image { id: shardMaskSrc; visible: false; anchors.fill: shardLife
                            source: Config.assetUrl("ui/shard-mask.png"); sourceSize: Qt.size(94, 112); asynchronous: true }
                    ShaderEffect {
                        id: shardLife
                        anchors.centerIn: parent
                        width: 94; height: 112
                        visible: hex.fireOn > 0.01 || shardSurge.running
                        z: 2
                        fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
                        blending: true
                        property real time: root.lifeTime
                        property real seed: shard.wsId
                        property real boost: 0.3
                        property real smokeAmp: 0
                        property real flash: 0
                        property real topExt: 0
                        property real surge: hex.surgeP
                        property real fireAmp: hex.fireOn
                        property real plumeAmp: 0.3 * hex.fireOn
                        property color goldC: Theme.gold
                        property color starC: Theme.starlight
                        property color astralC: Theme.astral
                        property color crystalC: Theme.crystal
                        property var rimTex: shardRimSrc
                        property var maskTex: shardMaskSrc
                    }
                    Shape {
                        anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: shard.isAdd ? Theme.tint(Qt.darker(Theme.indigo, 1.25), 0.86)
                                     : shard.isActive ? Theme.tint(Qt.lighter(Theme.indigo, 1.35), 0.92)
                                     : shard.winCount===0 ? Theme.tint(Qt.darker(Theme.indigo, 1.25), 0.65) : Theme.tint(Theme.indigo, 0.86)
                            strokeColor: shard.dropTarget ? Theme.gold
                                       : shard.isAdd ? Theme.tint(Theme.gold, 0.55)
                                       : shard.isActive ? Theme.gold : shard.isSelected ? Theme.starlight
                                       : shard.winCount===0 ? Theme.tint(Theme.cyan, 0.32) : Theme.tint(Theme.cyan, 0.65)
                            strokeWidth: (shard.isActive || shard.isSelected || shard.dropTarget) ? 2 : 1
                            // the width not: animated, the whole shape is no longer drawn (Qt 6.12)
                            Behavior on fillColor { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                            Behavior on strokeColor { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                            startX: 23; startY: 0
                            PathLine { x: 46; y: 16 }
                            PathLine { x: 46; y: 48 }
                            PathLine { x: 23; y: 64 }
                            PathLine { x: 0;  y: 48 }
                            PathLine { x: 0;  y: 16 }
                            PathLine { x: 23; y: 0 }
                        }
                    }
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: shard.isAdd ? "+" : root.roman(shard.wsId)
                            color: shard.isAdd ? Theme.tint(Theme.gold, 0.8)
                                 : shard.isActive ? Theme.gold : (shard.winCount===0 ? Theme.tint(Theme.moonstone, 0.6) : Theme.moonstone)
                            font.family: Theme.fontSerif; font.pixelSize: shard.isAdd ? 20 : 15; font.weight: Theme.serifTitleWeight
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 2
                            Repeater {
                                model: shard.winCount > 4 ? 0 : shard.winCount
                                Rectangle { width: 3; height: 3; radius: 1.5; color: shard.isActive ? Theme.gold : Theme.crystal; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { textFormat: Text.PlainText
                                visible: shard.winCount > 4
                                text: shard.winCount; color: shard.isActive ? Theme.gold : Theme.crystal
                                font.family: Theme.fontMono; font.pixelSize: Theme.textXS; anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
                HoverHandler { id: hov }
                Text { textFormat: Text.PlainText
                    property string nm: shard.isAdd ? Config.t("workspaces.new_space") : root.nameOf(shard.wsId).toUpperCase()
                    visible: nm !== ""
                    text: nm
                    WordPlate {}
                    color: shard.isActive ? Theme.gold : (shard.isSelected || crown.lake ? Theme.starlight : Theme.textSecondary)
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1
                    // on the inner side of its crystal, clear of it at every angle: outside is the gold ring
                    readonly property real rad: shard.ang * Math.PI / 180
                    readonly property real r: (crown.lake ? 194 : 205) - 40 * Math.abs(Math.cos(rad)) - 28 * Math.abs(Math.sin(rad))
                                              - height / 2 * Math.abs(Math.cos(rad)) - width / 2 * Math.abs(Math.sin(rad)) - 3
                    // on the lake: between its crystal and the plate in the middle, only as wide as no other seat is touched
                    readonly property var spot: Seats.spot(shard.ang, width, crown.plate)
                    width: Math.min(implicitWidth, crown.lake ? root.nameRoom[shard.at] || 78 : 130); elide: Text.ElideRight
                    x: (crown.lake ? 260 + spot.x : disc.px(r, shard.ang)) - width/2 - shard.x
                    y: (crown.lake ? 260 + spot.y : disc.py(r, shard.ang)) - height/2 - shard.y
                    // the chosen one's name stands in the middle, whole; here is the star that points at it
                    opacity: crown.lake && shard.isSelected ? 0 : 1
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
                }
                MouseArea {
                    anchors.centerIn: hex; width: 54; height: 70; enabled: shard.goal >= 0
                    acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                    onClicked: function(e) {
                        if (shard.isAdd) { root.createWs(); return }
                        if (e.button === Qt.RightButton) root.pick(shard.wsId); else root.gotoWs(shard.wsId)
                    }
                }
            }
        }

        // ── centre alidade ──
        Column {
            anchors { centerIn: parent; horizontalCenterOffset: root.aside }
            width: 250; spacing: 5; opacity: root.turnP
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("workspaces.space_label") + root.roman(root.shownWs); color: Theme.tint(Theme.gold, 0.85); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 2; font.weight: Font.Bold }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                width: crown.lake ? 200 : parent.width; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: Theme.cfs(13); elide: Text.ElideRight
                text: root.nameOf(root.shownWs) || (Config.t("workspaces.space_prefix") + root.shownWs)
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(24); font.weight: Theme.serifTitleWeight
            }
            Rectangle { width: 160; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.35) }

            // the windows of the space, each in a row of its own as long as it is there
            Item {
                id: winCol; anchors.horizontalCenter: parent.horizontalCenter; width: crown.lake ? 204 : 230
                readonly property real rows: Math.max(0, root.rowsN * root.rowStep - (root.rowStep - root.rowH))
                height: rows + root.moreP * (moreText.height + 3) + root.noneP * noneText.height
                Text {
                    id: noneText
                    visible: opacity > 0; opacity: root.noneP
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Config.t("workspaces.empty_space"); color: Theme.tint(Theme.cyan, 0.78); font.family: Theme.fontSerif; font.pixelSize: Theme.textMD
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real sum: 0
                    onWheel: function(e) { sum += e.angleDelta.y; var d = Math.trunc(sum / 120); if (d) { sum -= d * 120; root.rollWins(-d) } }
                }
                Kept { id: rowsKept; now: root.winList.slice(root.winFrom, root.winFrom + root.winShown).map(function(w) { return w.addr }) }
                Repeater {
                    model: ScriptModel { values: rowsKept.all }
                    Item {
                        id: winRow
                        required property string modelData
                        readonly property int nth: root.winList.findIndex(function(w) { return w.addr === winRow.modelData })
                        readonly property var now: nth < 0 ? null : root.winList[nth] || null
                        onNowChanged: if (now) win = now
                        property var win: ({})
                        // its place on the sheet; a window that is gone fades where it stood, one that is rolled away fades at the edge
                        property real seat: 0
                        onNthChanged: if (nth >= 0) seat = nth
                        Glide on seat { enabled: winRow.born && root.glide }
                        readonly property real at: seat - root.scroll
                        readonly property real edge: Math.max(0, Math.min(1, 1 + Math.min(at, root.rowsN - 1 - at) / 0.35))
                        property bool born: false
                        Component.onCompleted: { if (now) win = now; seat = nth; born = true }
                        Component.onDestruction: if (root && dragging) root.dropWindow(true)
                        readonly property bool there: born && nth >= 0
                        property real here: 0
                        onThereChanged: { comes.stop(); goes.stop(); if (!root.glide || root.rolling) here = there ? 1 : 0; else if (there) comes.start(); else goes.start() }
                        SequentialAnimation { id: comes
                            PauseAnimation { duration: 120 }         // the others make room first
                            NumberAnimation { target: winRow; property: "here"; to: 1; duration: 140; easing.type: Easing.OutCubic }
                        }
                        NumberAnimation { id: goes; target: winRow; property: "here"; to: 0; duration: 140; easing.type: Easing.InOutSine }
                        y: at * root.rowStep
                        width: winCol.width; height: root.rowH
                        property bool focused: win.fhid === 0
                        property bool dragging: root.dragWin !== null && root.dragWin.addr === win.addr
                        property real held: dragging ? 0.35 : 1
                        Behavior on held { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                        Cascade { id: winCas; index: Math.max(0, winRow.nth - root.winFrom); progress: root.winReveal; beat: 0.06 }
                        visible: here * edge > 0
                        opacity: held * winCas.p * here * edge
                        transform: Translate { x: (1 - winCas.p) * -8 }
                        Rectangle { anchors.fill: parent; anchors.margins: -3; radius: 8; color: Theme.tint(Theme.gold, 0.12); opacity: rowMouse.containsMouse && !root.dragWin ? 1 : 0
                            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } } }
                        Row {
                            anchors.fill: parent; spacing: 8
                            // window thumbnail (frozen; live while hovered) — sigil fallback
                            Item {
                                width: 60 - 23 * root.tight; height: 34 - 13 * root.tight; anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    anchors.fill: parent; radius: 6; color: Theme.tint(Theme.midnight, 0.6)
                                    border.color: winRow.focused ? Theme.tint(Theme.gold, 0.7) : Theme.tint(Theme.crystal, 0.35)
                                    border.width: 1
                                }
                                Loader {
                                    id: thumbLoader
                                    anchors.fill: parent; anchors.margins: 1
                                    active: root.visible
                                    source: Qt.resolvedUrl("ArcanumPreview.qml")
                                }
                                Binding { target: thumbLoader.item; property: "win"; value: root.toplevelFor(winRow.win.addr); when: thumbLoader.status === Loader.Ready }
                                Binding { target: thumbLoader.item; property: "sel"; value: rowMouse.containsMouse && winRow.now !== null; when: thumbLoader.status === Loader.Ready }
                                Binding { target: thumbLoader.item; property: "revealed"; value: root.known; when: thumbLoader.status === Loader.Ready }
                                Binding { target: thumbLoader.item; property: "rectRadius"; value: 5; when: thumbLoader.status === Loader.Ready }
                                Image {
                                    anchors.centerIn: parent
                                    width: 22 - 8 * root.tight; height: width
                                    visible: winRow.now !== null && !(thumbLoader.item && thumbLoader.item.showing)
                                    source: Qt.resolvedUrl("../assets/" + root.sigil(winRow.win.cls)); smooth: true; mipmap: true
                                    opacity: winRow.focused ? 1 : 0.7
                                }
                            }
                            Column {
                                width: winCol.width - 68 + 23 * root.tight; spacing: 0; anchors.verticalCenter: parent.verticalCenter
                                Text { opacity: Math.max(0, 1 - 3 * root.tight); height: implicitHeight * (1 - root.tight); textFormat: Text.PlainText; text: winRow.win.cls || "?"; color: winRow.focused ? Theme.moonstone : Theme.tint(Theme.cyan, 0.85); font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Bold; width: parent.width; elide: Text.ElideRight }
                                Text { textFormat: Text.PlainText; text: winRow.win.title || ""; color: winRow.focused ? Theme.gold : Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; width: parent.width; elide: Text.ElideRight }
                            }
                        }
                        // a click goes to the window; dragged onto a space it moves there
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            property bool armed: false
                            property point from
                            onPressed: function(e) { armed = true; from = Qt.point(e.x, e.y); e.accepted = true }
                            onPositionChanged: function(e) {
                                if (!armed || !winRow.win.addr || !root.dragWin && Math.abs(e.x - from.x) + Math.abs(e.y - from.y) < 8) return
                                var p = mapToItem(disc, e.x, e.y)
                                if (!root.dragWin) { home.stop(); root.homeAt = p; root.dragX = p.x; root.dragY = p.y; root.dragWin = winRow.win }
                                root.dragVX = p.x - root.dragX
                                root.dragX = p.x; root.dragY = p.y
                                root.dropWs = root.shardAt(p.x, p.y)
                            }
                            onReleased: function(e) { if (root.dragWin) root.dropWindow(); else if (armed && containsMouse && winRow.win.addr) root.focusWin(winRow.win.addr); armed = false }
                            onCanceled: function(e) { armed = false; root.dropWindow(true) }
                        }
                    }
                }
                Text { textFormat: Text.PlainText
                    id: moreText
                    visible: opacity > 0; opacity: root.moreP
                    y: winCol.rows + 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (root.winFrom + 1) + "–" + (root.winFrom + root.winShown) + " / " + root.winCount
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                }
            }
            Rectangle { width: 160; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.35); visible: !crown.lake && root.winCount > 0 }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                // the plate is narrow down there, and the line below the clock says it already
                visible: opacity > 0; opacity: crown.lake ? root.noneP : 1; height: implicitHeight * opacity
                text: { var n = root.winCount; return n>0 ? (n + Config.t(n === 1 ? "workspaces.window_join_hint" : "workspaces.windows_join_hint")) : Config.t("workspaces.activate_hint") }
                color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1
            }
        }

        // ── drag ghost — chip following the cursor while dragging a window ──
        Item {
            id: ghost
            property string cls: ""              // stays while it fades
            Connections { target: root; function onDragWinChanged() { if (root.dragWin) ghost.cls = root.dragWin.cls || "?" } }
            opacity: root.dragWin ? 1 : 0; visible: opacity > 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.InOutSine } }
            x: root.dragX; y: root.dragY; z: 100
            // lean into the motion, settle upright when the pointer rests
            rotation: Math.max(-9, Math.min(9, root.dragVX * 1.4))
            Behavior on rotation { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Rectangle {
                x: 8; y: -12; width: ghostRow.width + 16; height: 24; radius: 12
                color: Theme.tint(Theme.indigo, 0.95); border.color: Theme.gold; border.width: 1
                Row {
                    id: ghostRow; anchors.centerIn: parent; spacing: 6
                    Image {
                        width: 19; height: 19; anchors.verticalCenter: parent.verticalCenter; smooth: true; mipmap: true
                        source: ghost.cls ? Qt.resolvedUrl("../assets/" + root.sigil(ghost.cls)) : ""
                    }
                    Text { textFormat: Text.PlainText; text: ghost.cls; color: Theme.moonstone
                        font.family: Theme.fontSans; font.pixelSize: Theme.textXS; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }

        // ── drop flourish — sparks where the window landed ──
        Stardust { id: dropDust; count: 10; travel: 42; life: 320; sparkSize: 11; z: 99 }
        Connections {
            target: root
            function onWinDropped(ws, dx, dy) {
                dropDust.x = dx; dropDust.y = dy
                if (Motion.on) dropDust.burst()
            }
        }
    }

    // eclipse flash — gold ring riding the collapsing rim (close only)
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    HintLine {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 320; opacity: root.words * veil.clear(180)
        text: Config.t("workspaces.footer_hint")
    }
    } }  // scaleWrap, veil
}
