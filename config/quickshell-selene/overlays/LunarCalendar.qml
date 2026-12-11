import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Lunar Calendar — Almanach Lunaire (lunar-calendar-redesign, supersedes §4.13 + the month
// grid). Sibling of the orrery: day-moons orbit the rim at their real astronomical phase,
// a centre alidade shows the selected day's agenda + next celestial event. Phase 3.
// Deferred: CalDAV source, Console→Calendar geometry hand-off, month fly-out animation.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:calendar"

    IpcHandler {
        target: "calendar"
        function toggle(): void { root.toggle() }
        function showDay(d: string): void { root.open() }
    }
    GlobalShortcut { name: "calendarToggle"; onPressed: root.toggle() }

    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "calendar" && root.visible) root.close() }
    }

    // ── state ──
    property var displayedMonth: new Date()    // any date in the shown month
    property var selectedDay: new Date()
    property var today: new Date()

    function open()   { closeAnim.stop(); eclipseGlow = 0; today = new Date(); displayedMonth = new Date(); selectedDay = new Date(); loadEvents(); ModalState.requestOpen("calendar"); visible = true; anim.restart(); keySink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; anim.stop(); ModalState.released("calendar"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    function daysInMonth(d) { return new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate() }
    function dateFor(day)   { return new Date(displayedMonth.getFullYear(), displayedMonth.getMonth(), day) }
    function sameDay(a, b)  { return a && b && a.getFullYear()===b.getFullYear() && a.getMonth()===b.getMonth() && a.getDate()===b.getDate() }
    function shiftMonth(n)  { _flyMonth(n > 0 ? 1 : -1); var v = new Date(displayedMonth); v.setDate(1); v.setMonth(v.getMonth()+n); displayedMonth = v; selectedDay = new Date(v.getFullYear(), v.getMonth(), 1) }
    function selectDayNum(day) { selectedDay = dateFor(day) }
    function stepDay(n) {
        var s = new Date(selectedDay); s.setDate(s.getDate()+n)
        if (s.getMonth() !== displayedMonth.getMonth() || s.getFullYear() !== displayedMonth.getFullYear()) { _flyMonth(n > 0 ? 1 : -1); var v=new Date(s); v.setDate(1); displayedMonth=v }
        selectedDay = s
    }

    // ── month fly-out — the outgoing month's moons spiral away as ghosts while
    // the new month's moons spiral in on staggered Motion beats. Snapshot is
    // pure data (no shader instances), so mashing Shift+←/→ just replaces it.
    property int monthDir: 1
    property int monthSeq: 0
    property var ghosts: []
    property real ghostP: 0
    NumberAnimation { id: ghostAnim; target: root; property: "ghostP"; from: 0; to: 1; duration: Motion.eclipseDur + 140; easing.type: Easing.InCubic
        onFinished: root.ghosts = [] }
    function _flyMonth(dir) {
        monthDir = dir
        monthSeq++
        if (!Motion.on || !visible) return
        var n = daysInMonth(displayedMonth), g = []
        for (var day = 1; day <= n; day++) {
            var date = dateFor(day)
            g.push({ ang: (day - 1) / n * 360,
                     r: sameDay(date, today) ? 216 : 222,
                     sz: sameDay(date, today) ? 12 : 8 })
        }
        ghosts = g
        ghostP = 0
        ghostAnim.restart()
    }

    property real prog: 0
    NumberAnimation { id: anim; target: root; property: "prog"; from: 0; to: 1; duration: Motion.summonDur; easing.type: Easing.OutCubic }
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        ScriptAction { script: root.visible = false }
    }

    readonly property var monthsFr: [Config.t("calendar.month0"),Config.t("calendar.month1"),Config.t("calendar.month2"),Config.t("calendar.month3"),Config.t("calendar.month4"),Config.t("calendar.month5"),Config.t("calendar.month6"),Config.t("calendar.month7"),Config.t("calendar.month8"),Config.t("calendar.month9"),Config.t("calendar.month10"),Config.t("calendar.month11")]
    readonly property var daysFr: [Config.t("calendar.weekday0"),Config.t("calendar.weekday1"),Config.t("calendar.weekday2"),Config.t("calendar.weekday3"),Config.t("calendar.weekday4"),Config.t("calendar.weekday5"),Config.t("calendar.weekday6")]
    function monthName(d) { var m = monthsFr[d.getMonth()]; return m.charAt(0).toUpperCase()+m.slice(1) }
    function catColor(c) { return c==="work"?Theme.crystal : c==="personal"?Theme.rose : c==="celestial"?Theme.gold : c==="project"?Theme.aurora : Theme.starlight }

    // ── events (local JSON: ~/.config/selene/calendar-local.json) ──
    property var events: []
    Process {
        id: evProc
        command: ["sh","-c","cat \"$HOME/.config/selene/calendar-local.json\" 2>/dev/null || echo '[]'"]
        property string _buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ evProc._buf += t } }
        onExited: function(){ try { root.events = JSON.parse(evProc._buf) || [] } catch(e) { root.events = [] } evProc._buf = "" }
    }
    function loadEvents() { evProc.running = true }
    function eventsForSel() {
        var out = []
        for (var i=0;i<events.length;i++){ var e=events[i]; var d=new Date(e.date); if (sameDay(d, selectedDay)) out.push(e) }
        out.sort(function(a,b){ return (a.time||"").localeCompare(b.time||"") })
        return out
    }
    function dayHasEvents(day) {
        var dt = dateFor(day)
        for (var i=0;i<events.length;i++) if (sameDay(new Date(events[i].date), dt)) return true
        return false
    }
    function eventsCountFor(day) {
        var dt = dateFor(day), n = 0
        for (var i=0;i<events.length;i++) if (sameDay(new Date(events[i].date), dt)) n++
        return n
    }

    // ── next celestial event (nearest of new/q1/full/q3 from today) ──
    function nextCelestial() {
        var p = LunarConsoleState.phaseAt(today)
        var syn = 29.530588
        var targets = [ {name:Config.t("calendar.eventNewMoon"), p:0.0}, {name:Config.t("calendar.eventFirstQuarter"), p:0.25}, {name:Config.t("calendar.eventFullMoon"), p:0.5}, {name:Config.t("calendar.eventLastQuarter"), p:0.75} ]
        var best = null
        for (var i=0;i<targets.length;i++){
            var dp = ((targets[i].p - p) % 1 + 1) % 1
            var days = dp * syn
            if (days < 0.5) days += syn   // already there → next cycle
            if (!best || days < best.days) best = { name: targets[i].name, days: days }
        }
        var d = new Date(today.getTime() + best.days*86400000)
        return { name: best.name, date: d, days: Math.round(best.days) }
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
            else if (e.modifiers & Qt.ShiftModifier && e.key === Qt.Key_Left)  { root.shiftMonth(-1); e.accepted = true }
            else if (e.modifiers & Qt.ShiftModifier && e.key === Qt.Key_Right) { root.shiftMonth(1);  e.accepted = true }
            else if (e.key === Qt.Key_Left)  { root.stepDay(-1); e.accepted = true }
            else if (e.key === Qt.Key_Right) { root.stepDay(1);  e.accepted = true }
            else if (e.key === Qt.Key_Up)    { root.stepDay(-7); e.accepted = true }
            else if (e.key === Qt.Key_Down)  { root.stepDay(7);  e.accepted = true }
            else if (e.key === Qt.Key_T)     { root.today = new Date(); root.displayedMonth = new Date(); root.selectedDay = new Date(); e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("calendar")

    // ── title ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 345
        spacing: 2; opacity: root.prog
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("calendar.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 22; font.weight: Theme.serifTitleWeight }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: (root.monthName(root.displayedMonth) + " " + root.displayedMonth.getFullYear() + " · " + root.daysInMonth(root.displayedMonth) + Config.t("calendar.daysSuffix")).toUpperCase(); color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2 }
    }

    // ── month nav chevrons ──
    Repeater {
        model: [ {d:-1, cp:0x276e, dx:-330}, {d:1, cp:0x276f, dx:330} ]
        Text {
            x: parent.width/2 + modelData.dx; y: parent.height/2 - 12
            text: String.fromCharCode(modelData.cp)
            color: ch.hovered ? Theme.gold : Theme.tint(Theme.gold, 0.55)
            font.pixelSize: 26; opacity: root.prog
            HoverHandler { id: ch }
            MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(modelData.d) }
        }
    }

    // eclipse flash — gold ring riding the collapsing rim as the disc closes
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        z: 80
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    // ════════════════════ the disc ════════════════════
    Item {
        id: disc
        // opening surge — a gold flare laps the rim as the disc summons (card-life)
        DiscSurge { anchors.fill: parent; trigger: root.visible; z: 60 }
        anchors.centerIn: parent
        width: 520; height: 520
        // open: gentle settle · close: collapse toward the centre (eclipse)
        scale: (0.94 + root.prog*0.06) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
        opacity: root.prog
        // wheel over the disc flips months (same as the chevrons / Shift+arrows)
        MouseArea {
            anchors.fill: parent; z: -1
            acceptedButtons: Qt.NoButton
            onWheel: function(w) { root.shiftMonth(w.angleDelta.y > 0 ? -1 : 1) }
        }
        // pointer-depth parallax — the disc drifts a touch opposite the cursor
        transform: [
            Translate {
                x: -ModalState.parX * 3
                y: -ModalState.parY * 3
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 120 } }
                Behavior on y { enabled: Motion.on; NumberAnimation { duration: 120 } }
            },
            // orrery-page tilt during a carousel swap (outgoing tilts away, incoming settles)
            Rotation {
                origin.x: 260; origin.y: 260
                axis { x: 0; y: 1; z: 0 }
                angle: CarouselManager.tiltFor("calendar")
            }
        ]
        function px(r, deg) { return 260 + r * Math.sin(deg*Math.PI/180) }
        function py(r, deg) { return 260 - r * Math.cos(deg*Math.PI/180) }

        // decorative guide rings
        Repeater {
            model: [105, 165, 210]
            Rectangle { anchors.centerIn: parent; width: modelData*2; height: width; radius: width/2; color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
        }
        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor }
        DiscCrown { discSize: 520; prog: root.prog; hourIndex: CarouselManager.indexOf("calendar"); z: -1 }
        // outer gold rim + rotating ticks
        Rectangle { visible: decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
            Repeater {
                model: 72
                Rectangle { width: 1; height: index%6===0?6:3; color: Theme.tint(Theme.gold, index%6===0?0.5:0.25); x: 258-width/2; y: 0; transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } }
            }
        }

        // ghost layer — the outgoing month's moons spiralling away (plain discs,
        // no shader instances; cleared when the fly-out completes)
        Repeater {
            model: root.ghosts
            Rectangle {
                property real gr: modelData.r + root.ghostP * 70
                property real ga: modelData.ang + root.ghostP * 14 * root.monthDir
                x: disc.px(gr, ga) - modelData.sz
                y: disc.py(gr, ga) - modelData.sz
                width: modelData.sz * 2; height: width; radius: width / 2
                color: Theme.tint(Theme.moonstone, 0.5)
                opacity: (1 - root.ghostP) * 0.8
            }
        }

        // ── day moons orbit (r=222) ──
        Repeater {
            model: root.daysInMonth(root.displayedMonth)
            Item {
                id: dm
                property int day: index + 1
                property var date: root.dateFor(day)
                property real ph: LunarConsoleState.phaseAt(date)
                property bool isToday: root.sameDay(date, root.today)
                property bool isSel: root.sameDay(date, root.selectedDay)
                property bool milestone: { var m = ph % 0.25; return (m < 0.02 || m > 0.23) }   // near new/q1/full/q3
                property real ang: (day - 1) / root.daysInMonth(root.displayedMonth) * 360
                property real baseR: isToday ? 216 : 222     // today pulled inward
                property real moonR: isToday ? 12 : (milestone ? 9 : 8)
                // levitation (deterministic per day)
                property real lift: 0
                SequentialAnimation on lift {
                    running: root.visible; loops: Animation.Infinite
                    NumberAnimation { to: 4; duration: 2100 + (dm.day*137)%1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -4; duration: 2100 + (dm.day*137)%1600; easing.type: Easing.InOutSine }
                }
                // entrance — each moon spirals in on its beat (wave chases the ring);
                // re-fires on every month shift, incl. equal-day-count months where
                // Qt reuses the delegates instead of recreating them
                property real entry: Motion.on ? 0 : 1
                SequentialAnimation {
                    id: entryAnim
                    PauseAnimation { duration: Motion.reveal(dm.day % 10) + Math.floor(dm.day / 10) * Motion.beat }
                    NumberAnimation { target: dm; property: "entry"; to: 1; duration: Motion.riseDur; easing.type: Motion.easeRise }
                }
                Component.onCompleted: { if (Motion.on && root.visible) entryAnim.restart(); else entry = 1 }
                Connections {
                    target: root
                    function onMonthSeqChanged() { if (Motion.on && root.visible) { dm.entry = 0; entryAnim.restart() } }
                }
                opacity: entry
                property real r: baseR + lift + (1 - entry) * 70
                property real dang: ang - (1 - entry) * 14 * root.monthDir
                x: disc.px(r, dang); y: disc.py(r, dang)

                // gold halo for today
                Rectangle {
                    visible: dm.isToday || dm.isSel
                    anchors.centerIn: moonImg
                    width: dm.moonR*2 + 12; height: width; radius: width/2
                    color: "transparent"; border.color: Theme.gold; border.width: 1.5
                    opacity: dm.isToday ? 0.9 : 0.5
                    scale: dm.isToday ? breath : 1
                    property real breath: 1
                    SequentialAnimation on breath {
                        running: dm.isToday && root.visible; loops: Animation.Infinite
                        NumberAnimation { to: 1.06; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0;  duration: 1800; easing.type: Easing.InOutSine }
                    }
                }
                // selection pop — the chosen moon swells for a beat
                property real selPulse: 1
                onIsSelChanged: if (isSel && Motion.on) selPop.restart()
                SequentialAnimation {
                    id: selPop
                    NumberAnimation { target: dm; property: "selPulse"; from: 1; to: 1.3; duration: 110; easing.type: Easing.OutCubic }
                    NumberAnimation { target: dm; property: "selPulse"; to: 1.0; duration: 240; easing.type: Easing.OutBack }
                }
                // hover lift — the moon under the pointer rises slightly
                property real hovLift: dmHov.hovered ? 1.08 : 1.0
                Behavior on hovLift { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                HoverHandler { id: dmHov }
                // phase moon (painted surface + phase shader)
                MoonWidget {
                    id: moonImg
                    size: dm.moonR*2
                    x: -dm.moonR; y: -dm.moonR
                    scale: (0.7 + 0.3 * dm.entry) * dm.selPulse * dm.hovLift
                    autoPhase: false; phase: dm.ph
                    glow: false; sparkle: false
                    Rectangle { visible: dm.milestone; anchors.fill: parent; radius: width/2; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.8); border.width: 1 }
                }
                // day number — just outside the moon, toward the rim, so the ring
                // reads as an actual calendar
                Text {
                    property real nr: dm.r + dm.moonR + 10
                    x: disc.px(nr, dm.ang) - dm.x - width / 2
                    y: disc.py(nr, dm.ang) - dm.y - height / 2
                    text: dm.day
                    color: (dm.isToday || dm.isSel) ? Theme.gold : Theme.textSecondary
                    font.family: Theme.fontMono; font.pixelSize: Theme.cfs(Theme.textXS)
                    font.weight: (dm.isToday || dm.isSel) ? Font.Bold : Font.Normal
                }
                // event satellite dots (inward of the moon)
                Row {
                    spacing: 2
                    x: disc.px(dm.r - dm.moonR - 9, dm.ang) - width/2 - dm.x + dm.moonR
                    y: disc.py(dm.r - dm.moonR - 9, dm.ang) - dm.y + dm.moonR
                    Repeater {
                        model: Math.min(3, root.eventsCountFor(dm.day))
                        Rectangle { width: 5; height: 5; radius: 2.5; color: Theme.gold }
                    }
                }
                // day number (r=244)
                Text {
                    text: dm.day
                    color: dm.isToday ? Theme.gold : (dm.isSel ? Theme.moonstone : Theme.textSecondary)
                    font.family: Theme.fontSans; font.pixelSize: dm.isToday ? 11 : 9; font.weight: dm.isToday ? Font.Bold : Font.Normal
                    x: disc.px(244, dm.ang) - width/2 - dm.x + dm.moonR
                    y: disc.py(244, dm.ang) - height/2 - dm.y + dm.moonR
                }
                MouseArea {
                    anchors.centerIn: moonImg; width: dm.moonR*2 + 10; height: width
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectDayNum(dm.day)
                }
            }
        }

        // ── centre alidade (r ≤ 100) ──
        Column {
            anchors.centerIn: parent
            width: 200; spacing: 4
            Text {
                id: monthTitle
                anchors.horizontalCenter: parent.horizontalCenter; text: root.monthName(root.displayedMonth) + " " + root.displayedMonth.getFullYear(); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 24; font.weight: Theme.serifTitleWeight
                // directional hand-off: the title slides out toward the old month and
                // back in from the new one (monthDir: +1 next, -1 prev)
                transform: Translate { id: mtTr }
                Connections { target: root; function onMonthSeqChanged() { if (Motion.on) titleDip.restart() } }
                SequentialAnimation {
                    id: titleDip
                    ParallelAnimation {
                        NumberAnimation { target: monthTitle; property: "opacity"; to: 0.1; duration: 90 }
                        NumberAnimation { target: mtTr; property: "x"; from: 0; to: -14 * root.monthDir; duration: 90; easing.type: Easing.InCubic }
                    }
                    ScriptAction { script: mtTr.x = 14 * root.monthDir }
                    ParallelAnimation {
                        NumberAnimation { target: monthTitle; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: mtTr; property: "x"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                    }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.daysFr[root.selectedDay.getDay()].charAt(0).toUpperCase()+root.daysFr[root.selectedDay.getDay()].slice(1) + " " + root.selectedDay.getDate() + " " + root.monthsFr[root.selectedDay.getMonth()]; color: Theme.gold; font.family: Theme.fontSerif; font.pixelSize: Theme.textMD; font.weight: Theme.serifTitleWeight }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                MoonWidget {
                    size: 16; anchors.verticalCenter: parent.verticalCenter
                    autoPhase: false; phase: LunarConsoleState.phaseAt(root.selectedDay)
                    glow: false; sparkle: false
                }
                Text { anchors.verticalCenter: parent.verticalCenter; text: LunarConsoleState.phaseName(LunarConsoleState.phaseAt(root.selectedDay)) + " · " + Math.round(LunarConsoleState.illumAt(root.selectedDay)*100) + "%"; color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
            }
            Rectangle { width: 150; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
            // events
            Column {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 3
                Repeater {
                    model: root.eventsForSel().slice(0,4)
                    Row {
                        id: evRow
                        spacing: 6
                        // rows rebuild on day selection → brief staggered slide-in
                        opacity: 0
                        transform: Translate { id: evTr; x: -8 }
                        Component.onCompleted: if (Motion.on && root.visible) evRise.restart(); else { opacity = 1; evTr.x = 0 }
                        SequentialAnimation {
                            id: evRise
                            PauseAnimation { duration: index * 50 }
                            ParallelAnimation {
                                NumberAnimation { target: evRow; property: "opacity"; to: 1; duration: 170; easing.type: Easing.OutCubic }
                                NumberAnimation { target: evTr; property: "x"; to: 0; duration: 170; easing.type: Easing.OutCubic }
                            }
                        }
                        Rectangle { width: 6; height: 6; radius: 3; color: root.catColor(modelData.category); anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.time || "—"; color: Theme.starlight; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.title || ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; width: 120; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
                Text {
                    visible: root.eventsForSel().length === 0
                    text: Config.t("calendar.noEvents"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
            Rectangle { width: 150; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
            // next celestial event
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("calendar.nextPrefix") + root.nextCelestial().name; color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: Font.Bold }
            Text { anchors.horizontalCenter: parent.horizontalCenter
                text: { var n = root.nextCelestial(); return n.date.getDate() + " " + root.monthsFr[n.date.getMonth()] + Config.t("calendar.inDays") + n.days + Config.t("calendar.dayUnit") + (n.days>1?Config.t("calendar.pluralS"):"") }
                color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
        }
    }

    // ── footer ──
    // eclipse flash — gold ring riding the collapsing rim (close only)
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 320; opacity: root.prog
        text: Config.t("calendar.footerHints")
        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
    }
    }  // scaleWrap
}
