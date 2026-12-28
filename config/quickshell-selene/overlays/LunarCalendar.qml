import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import "../almanac-logic.js" as Logic

// Lunar Calendar — Almanach Lunaire (lunar-calendar-redesign, supersedes §4.13 + the month
// grid). Sibling of the orrery: day-moons orbit the rim at their real astronomical phase,
// a centre alidade shows the selected day's agenda + next celestial event. Phase 3.
// Not done: CalDAV source, Console→Calendar geometry hand-off.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:calendar"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler {
        target: "calendar"
        function toggle(): void { root.toggle() }
        function showDay(d: string): void { root.open(); var t = Logic.parseDay(d); if (t) root.go(t) }        // "2026-12-30"
    }

    Connections {
        target: ModalState
        function onCall(name) { if (name === "calendar") root.open() }
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "calendar" && root.visible) root.close() }
    }

    // ── state ──
    property var displayedMonth: firstOf(new Date())   // the month asked for
    property var shownMonth: firstOf(new Date())       // the one on the ring: it follows when the old moons are gone
    property var selectedDay: new Date()
    property var today: new Date()

    function open() {
        var back = visible                              // called back while it closes: it turns round, everything on it stays as it was
        closeAnim.stop(); eclipseGlow = 0
        if (!back) {
            ringTurn.stop(); today = new Date(); selectedDay = today; displayedMonth = shownMonth = firstOf(today); ringP = bandP = wave = 1
            leaves.reset(); AlmanacState.readSky()
        }
        ModalState.requestOpen("calendar"); if (CarouselManager.styled) prog = 1
        if (!back) { story = Motion.clockStory; tale = Motion.on && !CarouselManager.transitioning ? 0 : 1 }
        visible = true; anim.restart(); tell(Motion.clockStory ? 1 : 0.6); if (leaves.draft) leaves.write(); else keySink.forceActiveFocus()
    }
    function close()  { if (closeAnim.running) return; anim.stop(); teller.stop(); ModalState.released("calendar"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    function daysInMonth(d) { return new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate() }
    function dateFor(day)   { return new Date(shownMonth.getFullYear(), shownMonth.getMonth(), day) }
    function firstOf(d)     { return new Date(d.getFullYear(), d.getMonth(), 1) }
    function sameDay(a, b)  { return a && b && a.getFullYear()===b.getFullYear() && a.getMonth()===b.getMonth() && a.getDate()===b.getDate() }
    // choose a day; in another month the ring turns to that one
    function go(day) {
        if (sameDay(day, selectedDay)) return
        dir = day > selectedDay ? 1 : -1; selectedDay = day
        if (firstOf(day).getTime() === displayedMonth.getTime()) return
        displayedMonth = firstOf(day)
        if (Motion.on && visible) ringTurn.restart(); else { ringTurn.stop(); shownMonth = displayedMonth; ringP = bandP = wave = 1 }
    }
    function shiftMonth(n)  { var v = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth() + n, 1); go(v.getTime() === firstOf(today).getTime() ? today : v) }
    function selectDayNum(day) { go(dateFor(day)) }
    function stepDay(n)     { var s = new Date(selectedDay); s.setDate(s.getDate() + n); go(s) }
    // open over midnight
    Timer { interval: 20000; repeat: true; running: root.visible; onTriggered: { var now = new Date(); if (!root.sameDay(now, root.today)) { root.today = now; AlmanacState.readSky() } } }

    // ── the month changes ── the moons there fade where they stand, then the new ones roll in along the rim, in one wave
    // from the first day to the last. Pressed again meanwhile: they wait until the keys rest, only the name of the month counts on
    property int dir: 1                    // the way one goes: 1 on, -1 back
    property real ringP: 1                 // moons on the ring
    property real bandP: 1                 // the places for their numbers in the band
    property real wave: 1
    SequentialAnimation {
        id: ringTurn
        NumberAnimation { target: root; properties: "ringP,bandP"; to: 0; duration: 140; easing.type: Easing.OutSine }
        ScriptAction { script: { root.shownMonth = root.displayedMonth; root.wave = 0; root.ringP = 1 } }
        ParallelAnimation {
            NumberAnimation { target: root; property: "wave"; to: 1; duration: root.waveDur }
            NumberAnimation { target: root; property: "bandP"; to: 1; duration: Motion.pace(320); easing.type: Easing.OutCubic }
        }
    }
    AlmanacPanels.Turn { id: nameTurn; want: root.displayedMonth.getTime(); dir: root.dir; calm: root.visible }
    readonly property var nameOf: new Date(nameTurn.seen || displayedMonth)

    // ── it opens in turn ── the clock draws itself; meanwhile the moons roll in on its glass, then come the words in the middle, the leaves
    // beside it, the numbers with the enamel they stand on, last the keys. `tale` runs as long as the clock's own story (Motion.clockStory)
    property real tale: 1
    property int story: 0                  // Motion.clockStory of this opening
    readonly property real span: story === 1 ? 1.2 : 1      // after an eclipse the day's leaf still follows: the shadow leaves over its place
    NumberAnimation { id: teller; target: root; property: "tale"; to: 1 }
    function tell(k) { if (tale < 1) { teller.stop(); teller.duration = Math.max(1, (1 - tale) * span * Motion.clockStoryDur * k); teller.start() } }
    function ease(t) { t = Math.max(0, Math.min(1, t)); return 1 - Math.pow(1 - t, 3) }
    function part(a, b) { return ease((tale * span - a) / (b - a)) }
    readonly property int waveDur: Motion.riseDur + 31 * 12
    function entry(day) { return Math.min(part(0.12 + day * 0.006, 0.34 + day * 0.006), ease((wave * waveDur - day * 12) / Motion.riseDur)) }

    property real prog: 0
    NumberAnimation { id: anim; target: root; property: "prog"; to: 1; duration: Motion.summonDur; easing.type: Motion.easeOpen }
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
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

    readonly property var monthsFr: [Config.t("calendar.month0"),Config.t("calendar.month1"),Config.t("calendar.month2"),Config.t("calendar.month3"),Config.t("calendar.month4"),Config.t("calendar.month5"),Config.t("calendar.month6"),Config.t("calendar.month7"),Config.t("calendar.month8"),Config.t("calendar.month9"),Config.t("calendar.month10"),Config.t("calendar.month11")]
    readonly property var daysFr: [Config.t("calendar.weekday0"),Config.t("calendar.weekday1"),Config.t("calendar.weekday2"),Config.t("calendar.weekday3"),Config.t("calendar.weekday4"),Config.t("calendar.weekday5"),Config.t("calendar.weekday6")]
    function monthName(d) { var m = monthsFr[d.getMonth()]; return m.charAt(0).toUpperCase()+m.slice(1) }
    function catColor(c) { return c==="work"?Theme.crystal : c==="personal"?Theme.rose : c==="celestial"?Theme.gold : c==="project"?Theme.aurora : Theme.starlight }

    function dayName(d) { var w = daysFr[d.getDay()]; return w.charAt(0).toUpperCase() + w.slice(1) + " " + d.getDate() + " " + monthsFr[d.getMonth()] }

    // the timers that have a ring: the focus first, then the others
    readonly property var rings: { var f = function(t) { return t.kind === "focus" || t.kind === "break" }, l = AlmanacState.timers; return l.filter(f).concat(l.filter(function(t) { return !f(t) })).slice(0, 3) }

    // ── the moon ── (almanac-logic.js) today as it is now; on the day of one of its four faces (new, first quarter, full, last quarter)
    // that one, else as at noon. Between the faces it is a crescent or gibbous
    readonly property var faces: Logic.facesIn(shownMonth)
    readonly property int faceSeen: { var f = Logic.facesIn(leaves.seen)[leaves.seen.getDate()]; return f === undefined ? -1 : f }
    readonly property real moonSeen: moonOf(leaves.seen, faceSeen)
    function moonOf(d, face) { return sameDay(d, today) ? Logic.phaseAt(today.getTime()) : face >= 0 ? face / 4 : Logic.phaseAt(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 12).getTime()) }
    function moonName(p, face) { return LunarConsoleState.phaseName(face >= 0 ? face / 4 : (Math.floor(p * 4) * 2 + 1) / 8) }
    // the next face after the chosen day
    AlmanacPanels.Turn { id: faceTurn; want: Logic.nextFace(new Date(root.selectedDay.getFullYear(), root.selectedDay.getMonth(), root.selectedDay.getDate() + 1).getTime() - 1); dir: root.dir; calm: root.visible }
    readonly property var nextFace: Logic.moonFace(faceTurn.seen || 0)
    readonly property var faceNames: [Config.t("calendar.eventNewMoon"), Config.t("calendar.eventFirstQuarter"), Config.t("calendar.eventFullMoon"), Config.t("calendar.eventLastQuarter")]
    // it turns on from what is seen: from the last crescent to the first over the new moon, not back over the full one
    component Moon: MoonWidget { property real at; onAtChanged: phase += ((at - phase) % 1 + 1.5) % 1 - 0.5; autoPhase: false; glow: false }

    MouseArea { anchors.fill: parent; onClicked: root.close() }
    HoverHandler { id: parHover; enabled: root.visible && Motion.on }
    Binding { target: ModalState; property: "parX"; value: parHover.hovered ? (parHover.point.position.x / root.width - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: parHover.hovered ? (parHover.point.position.y / root.height - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Item { id: keySink; focus: true; activeFocusOnTab: true; Keys.onPressed: function(e) { root.press(e) } }
    function press(e) {
        var k = e.key, n = k === Qt.Key_Left || k === Qt.Key_Up ? -1 : 1
        e.accepted = true
        if (k === Qt.Key_Escape) close()
        else if (k === Qt.Key_Left || k === Qt.Key_Right) { if (e.modifiers & Qt.ControlModifier) CarouselManager.navigate(n); else if (e.modifiers & Qt.ShiftModifier) shiftMonth(n); else stepDay(n) }
        else if (k === Qt.Key_Up || k === Qt.Key_Down) stepDay(7 * n)
        else if (k === Qt.Key_T) { today = new Date(); go(today) }
        else if (k === Qt.Key_N && !e.modifiers) { tell(0.15); leaves.begin(null) }        // still opening: the leaf comes sooner
        else if (k === Qt.Key_M && !e.modifiers) { tell(0.15); leaves.beginTimer() }
        else e.accepted = false
    }

    // everything below scales together as one unit (per-menu scale)
    DiscVeil {
        id: veil; menu: "calendar"; shown: root.visible; prog: root.prog; closing: closeAnim.running; zoom: Theme.discScale("calendar", root.height)
        DiscCrown { id: crown; host: veil; plate: 156; marks: false; letters: root.daysInMonth(root.shownMonth); lettersUp: root.bandP; clockHand: false }
    Item {
        id: scaleWrap
        anchors.fill: parent; scale: veil.zoom
        opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

    // ── title ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 294 - height   // sits on the rim, whatever the text size
        spacing: 2; opacity: root.prog * root.part(0.36, 0.50) * veil.clear(0)
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("calendar.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight }
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; opacity: nameTurn.p; text: (root.monthName(root.nameOf) + " " + root.nameOf.getFullYear() + " · " + root.daysInMonth(root.nameOf) + Config.t("calendar.daysSuffix")).toUpperCase(); color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2; SoftShade {} }
    }

    // ── month nav chevrons ──
    Repeater {
        model: [ {d:-1, cp:0x276e, dx:-330}, {d:1, cp:0x276f, dx:330} ]
        Text { textFormat: Text.PlainText
            x: parent.width/2 + modelData.dx - width/2; y: parent.height/2 - height/2
            text: String.fromCharCode(modelData.cp)
            color: ch.hovered ? Theme.gold : Theme.tint(Theme.gold, 0.55)
            font.pixelSize: 26; opacity: root.prog * root.part(0.50, 0.64) * (veil.opening ? Math.max(0, veil.k * 2.5 - 1.5) * (1 - veil.away) : 1)
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } }
            HoverHandler { id: ch }
            MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(modelData.d) }
        }
    }

    AlmanacPanels {
        id: leaves
        anchors.fill: parent
        open: root.visible && !closeAnim.running && root.tale * root.span >= 0.44
        dayOpen: open && (root.story !== 1 || root.tale * root.span >= 1)
        zoom: veil.zoom
        reach: Math.min(366, parent.width / scaleWrap.scale / 2 - wide - 12)
        day: root.selectedDay; dir: root.dir; awake: root.visible
        dayName: root.dayName
        onReleased: keySink.forceActiveFocus()
        onKey: function(e) { root.press(e) }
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
        DiscSurge { anchors.fill: parent; own: true; trigger: root.visible && root.tale > (root.story === 2 ? 0.74 : 0); z: 60 }
        anchors.centerIn: parent
        width: 520; height: 520
        // open: gentle settle · close: collapse toward the centre (eclipse)
        scale: (0.94 + root.prog*0.06) * Motion.grow(root.prog, closeAnim.running)
        opacity: root.prog
        // the wheel over the disc turns to another month (like the arrows beside it and Shift + arrows): one per notch, a touchpad adds up
        MouseArea {
            anchors.fill: parent; z: -1
            acceptedButtons: Qt.NoButton
            property real turned: 0
            onWheel: function(w) { if (w.angleDelta.y * turned < 0) turned = 0; turned += w.angleDelta.y; if (Math.abs(turned) >= 120) { root.shiftMonth(turned > 0 ? -1 : 1); turned = 0 } }
        }
        // pointer-depth parallax — the disc drifts a touch opposite the cursor
        transform: [
            Translate { x: Dial.leanX; y: Dial.leanY },
            // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
            Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
        ]
        function px(r, deg) { return 260 + r * Math.sin(deg*Math.PI/180) }
        function py(r, deg) { return 260 - r * Math.cos(deg*Math.PI/180) }

        // decorative guide rings
        Repeater {
            model: [105, 165, 210]
            Rectangle { anchors.centerIn: parent; width: modelData*2; height: width; radius: width/2; color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
        }
        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor; visible: !crown.lake }
        // outer gold rim + rotating ticks
        Rectangle { visible: !crown.lake && decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            visible: !crown.lake
            RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
            Repeater {
                model: 72
                Rectangle { width: 1; height: index%6===0?6:3; color: Theme.tint(Theme.gold, index%6===0?0.5:0.25); x: 258-width/2; y: 0; transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } }
            }
        }

        // running timers: one ring each, emptying (three at most, the focus first). One that ends goes out, the others close up
        Repeater {
            model: 3
            Shape {
                id: tring
                required property int index
                readonly property var now: root.rings[index] || null
                property var timer: null
                onNowChanged: { if (!now) return; if (timer && timer.id !== now.id && opacity > 0 && Motion.on) { from = sweep; mix = 0; other.restart() } timer = now }
                property real from: 0
                property real mix: 1
                NumberAnimation { id: other; target: tring; property: "mix"; to: 1; duration: Motion.pace(260); easing.type: Easing.InOutSine }
                readonly property real goal: timer ? Math.max(0.5, 360 * Math.min(1, AlmanacState.left(timer) / timer.total)) : 0
                readonly property real sweep: from + (goal - from) * mix
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                opacity: now ? root.part(0.36, 0.50) : 0; visible: opacity > 0
                Behavior on opacity { enabled: Motion.on && root.tale === 1; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.InOutSine } }
                ShapePath {
                    strokeColor: !tring.timer ? "transparent" : tring.timer.kind === "focus" ? Theme.rose : tring.timer.kind === "break" ? Theme.aurora : Theme.gold; strokeWidth: crown.lake ? 1.6 : 2.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 260; centerY: 260; radiusX: crown.lake ? 172 + tring.index * 5 : 176 - tring.index * 9; radiusY: radiusX; startAngle: -90; sweepAngle: tring.sweep }
                }
            }
        }

        // ── the ring round the chosen day ── it goes along the rim to the next one, the shorter way; today has its own, in which it goes out
        Rectangle {
            readonly property int day: root.selectedDay.getDate()
            readonly property bool here: root.selectedDay.getMonth() === root.shownMonth.getMonth() && root.selectedDay.getFullYear() === root.shownMonth.getFullYear()
            readonly property bool home: root.sameDay(root.selectedDay, root.today)
            readonly property real goal: (day - 1) / root.daysInMonth(root.shownMonth) * 360
            function point() { if (!here) return; glide.enabled = Motion.on && root.visible && root.ringP > 0.01; a += ((goal - a) % 360 + 540) % 360 - 180; r = disc.orbit(home); width = disc.moonR(day, home) * 2 + 12 }
            onGoalChanged: point()
            onHereChanged: point()
            onHomeChanged: point()
            Component.onCompleted: point()
            property real a: 0
            property real r: 215
            width: 28
            Behavior on a { id: glide; SmoothedAnimation { velocity: -1; duration: 180 } }
            Behavior on r { enabled: glide.enabled; NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
            Behavior on width { enabled: glide.enabled; NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
            property real lit: here && !home ? 1 : 0
            Behavior on lit { enabled: Motion.on && root.visible; NumberAnimation { duration: 140; easing.type: Easing.InOutSine } }
            x: disc.px(r, a) - width / 2; y: disc.py(r, a) - width / 2; height: width; radius: width / 2
            color: "transparent"; border.color: Theme.moonstone; border.width: 1.5; opacity: 0.9 * lit * root.ringP * root.entry(day)
        }
        // today is larger and pulled inward; larger too on the day of one of the moon's faces
        function orbit(today) { return (today ? 216 : 222) - (crown.lake ? 7 : 0) }
        function moonR(day, today) { return today ? 12 : root.faces[day] !== undefined ? 9 : 8 }

        // ── day moons orbit (r=222) ──
        Repeater {
            model: 31
            Item {
                id: dm
                property int day: index + 1
                visible: day <= root.daysInMonth(root.shownMonth)
                property var date: root.dateFor(day)
                readonly property int face: root.faces[day] === undefined ? -1 : root.faces[day]
                property bool isToday: root.sameDay(date, root.today)
                property bool isSel: root.sameDay(date, root.selectedDay)
                property real ang: (day - 1) / root.daysInMonth(root.shownMonth) * 360
                property real moonR: disc.moonR(day, isToday)
                // levitation (deterministic per day); a moon in a ring holds still
                property real lift: 0
                SequentialAnimation on lift {
                    running: root.visible; loops: Animation.Infinite
                    NumberAnimation { to: 4; duration: 2100 + (dm.day*137)%1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -4; duration: 2100 + (dm.day*137)%1600; easing.type: Easing.InOutSine }
                }
                property real free: isToday || isSel ? 0 : 1
                Behavior on free { enabled: Motion.on && root.visible; NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
                readonly property real entry: root.entry(day)
                opacity: entry * root.ringP
                property real r: disc.orbit(isToday) + lift * free + (crown.lake ? 0 : (1 - entry) * 70)       // on the lake they roll in along the rim, not over the numbers
                property real dang: ang - (1 - entry) * 14 * root.dir
                x: disc.px(r, dang); y: disc.py(r, dang)

                // gold halo for today
                Rectangle {
                    visible: dm.isToday
                    anchors.centerIn: moonImg
                    width: dm.moonR*2 + 12; height: width; radius: width/2
                    color: "transparent"; border.color: Theme.gold; border.width: 1.5
                    opacity: 0.9
                    SequentialAnimation on scale {
                        running: dm.isToday && root.visible; loops: Animation.Infinite
                        NumberAnimation { to: 1.06; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0;  duration: 1800; easing.type: Easing.InOutSine }
                    }
                }
                HoverHandler { id: dmHov }
                // phase moon (painted surface + phase shader)
                Moon {
                    id: moonImg
                    size: dm.moonR*2
                    x: -dm.moonR; y: -dm.moonR
                    scale: 0.7 + 0.3 * dm.entry
                    at: root.moonOf(dm.date, dm.face)
                    Rectangle { visible: dm.face >= 0; anchors.fill: parent; radius: width/2; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.8); border.width: 1 }
                }
                // day number — just outside the moon, toward the rim, so the ring
                // reads as an actual calendar. Chosen or today it is gold, under the pointer it lights up
                Text { textFormat: Text.PlainText
                    property real nr: crown.lake ? 246 : dm.r + dm.moonR + 10     // on the lake in the enamel band
                    x: disc.px(nr, dm.ang) - dm.x - width / 2
                    y: disc.py(nr, dm.ang) - dm.y - height / 2
                    text: dm.day; opacity: root.story === 2 ? root.part(0.75, 0.83) : 1
                    color: (dm.isToday || dm.isSel) ? Theme.gold : dmHov.hovered ? Theme.moonstone : Theme.textSecondary
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } }
                    font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                    font.weight: (dm.isToday || dm.isSel) ? Font.Bold : Font.Normal
                }
                // small lights in a row along the rim, inside the moon and its ring: its events (three at most), then an eclipse or meteor shower
                Repeater {
                    id: lights
                    readonly property int events: Math.min(3, AlmanacState.on(dm.date).length)
                    readonly property bool sky: AlmanacState.skyOn(dm.date).length > 0
                    model: events + (sky ? 1 : 0)
                    Rectangle {
                        readonly property bool star: index === lights.events
                        readonly property real a: dm.dang + (index - (lights.count - 1) / 2) * 2.2
                        width: 5; height: 5; radius: star ? 0 : 2.5; rotation: star ? 45 : 0; color: star ? Theme.crystalGlow : Theme.gold
                        x: disc.px(dm.r - dm.moonR - 10.5, a) - dm.x - 2.5; y: disc.py(dm.r - dm.moonR - 10.5, a) - dm.y - 2.5
                    }
                }
                MouseArea {
                    anchors.centerIn: moonImg; width: dm.moonR*2 + 10; height: width; enabled: dm.entry > 0.5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectDayNum(dm.day)
                }
            }
        }

        // ── the middle ── every part has its place, whatever the day holds: the day above, room for four events, the moon's next face below
        Item {
        anchors.fill: parent; opacity: root.part(0.36, 0.50)
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: evRoom.top; bottomMargin: 5 }
            width: 200; spacing: 4
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, 214); fontSizeMode: Text.HorizontalFit; minimumPixelSize: Theme.cfs(14)
                text: root.monthName(root.nameOf) + " " + root.nameOf.getFullYear(); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(24); font.weight: Theme.serifTitleWeight
                opacity: nameTurn.p; transform: Translate { x: nameTurn.way }
            }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: root.dayName(leaves.seen); color: Theme.gold; font.family: Theme.fontSerif; font.pixelSize: Theme.textMD; font.weight: Theme.serifTitleWeight; opacity: leaves.turn.p; transform: Translate { x: leaves.turn.way } }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 6; opacity: leaves.turn.p; transform: Translate { x: leaves.turn.way }
                Moon { size: 16; anchors.verticalCenter: parent.verticalCenter; at: root.moonSeen }
                Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: root.moonName(root.moonSeen, root.faceSeen) + " · " + Math.round((1 - Math.cos(2 * Math.PI * root.moonSeen)) * 50) + "%"; color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
            }
            Rectangle { width: 150; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
        }
        Item {
            id: evRoom
            anchors.horizontalCenter: parent.horizontalCenter; y: 260 + 12 - height / 2
            width: 200; height: Math.ceil(Theme.textXS * 1.35) * 4 + 9
            opacity: leaves.turn.p; transform: Translate { x: leaves.turn.way }
            Column {
                id: evs
                readonly property var all: AlmanacState.on(leaves.seen)
                readonly property int shown: all.length > 4 ? 3 : all.length        // four lines at most, the last one then says how many more
                readonly property bool live: Motion.on && root.visible && !leaves.turn.busy         // the same day: a new row comes calmly, the others make room
                x: (parent.width - width) / 2; y: (parent.height - height) / 2; spacing: 3
                Behavior on x { enabled: evs.live; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.InOutSine } }
                Behavior on y { enabled: evs.live; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.InOutSine } }
                add: Transition { enabled: evs.live; AlmanacPanels.Late {} }
                move: Transition { enabled: evs.live; NumberAnimation { properties: "x,y"; duration: Motion.pace(220); easing.type: Easing.InOutSine } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
                Repeater {
                    model: ScriptModel { values: evs.all.slice(0, evs.shown); objectProp: "id" }
                    Row {
                        required property var modelData
                        spacing: 6
                        Rectangle { width: 6; height: 6; radius: 3; color: root.catColor(parent.modelData.category); anchors.verticalCenter: parent.verticalCenter }
                        Text { textFormat: Text.PlainText; text: parent.modelData.time ? Config.hm(parent.modelData.time) : "—"; color: Theme.starlight; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; anchors.verticalCenter: parent.verticalCenter }
                        Text { textFormat: Text.PlainText; text: parent.modelData.title || ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; width: Math.min(implicitWidth, 130); elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
                Text { textFormat: Text.PlainText
                    visible: evs.all.length > evs.shown
                    text: visible ? Config.t("calendar.more").arg(evs.all.length - evs.shown) : ""; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    visible: evs.all.length === 0 && !AlmanacState.broken       // unreadable: the leaf beside says so
                    text: Config.t("calendar.noEvents"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; top: evRoom.bottom; topMargin: 5 }
            width: 200; spacing: 4
            Rectangle { width: 150; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
            // next celestial event
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("calendar.nextPrefix") + root.faceNames[root.nextFace.face]; color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: Font.Bold; opacity: faceTurn.p; transform: Translate { x: faceTurn.way } }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter
                text: { var d = new Date(root.nextFace.ms), t = root.today, n = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000)
                        return d.getDate() + " " + root.monthsFr[d.getMonth()] + (d.getFullYear() !== t.getFullYear() ? " " + d.getFullYear() : "")
                             + (n > 0 && n <= 60 ? Config.t("calendar.inDays") + n + Config.t("calendar.dayUnit") + (n > 1 ? Config.t("calendar.pluralS") : "") : "") }
                color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; opacity: faceTurn.p; transform: Translate { x: faceTurn.way } }
        }
        }
    }

    // ── footer ──
    HintLine {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 320; opacity: root.prog * root.part(0.70, 0.84) * veil.clear(180)
        text: Config.t("calendar.footerHints")
    }
    } }  // scaleWrap, veil
}
