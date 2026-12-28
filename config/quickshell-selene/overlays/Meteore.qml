import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Météore — Weather (meteore, carousel #8). The 520px disc is TIME, not space: ring1 = next
// 24h hourly (colour=condition, size=precip) · ring2 = sun/moon rise·set at their real times ·
// ring3 = 7-day forecast · outer 240° arc = tonight's photo conditions. Centre = big temp +
// wind/humidity/pressure dossier. Data from [[WeatherData]] (Open-Meteo) + [[SkyData]] (moon).
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:meteore"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler {
        target: "meteore"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
    }

    Connections {
        target: ModalState
        function onCall(name) { if (name === "meteore") root.open() }
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "meteore" && root.visible) root.close() }
    }

    // called back while it closes: as it was
    function open()   { closeAnim.stop(); eclipseGlow = 0; if (!visible) { photoMode = false; focusRing = -1; keyDay = -1; pointed = -1 } WeatherData.fetch(); ModalState.requestOpen("meteore"); if (CarouselManager.styled) prog = 1; begin(visible); visible = true; anim.restart(); keySink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; anim.stop(); teller.stop(); ModalState.released("meteore"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    Timer { interval: 600000; running: root.visible; repeat: true; onTriggered: WeatherData.fetch() }   // refetch 10 min

    // It opens in turn: the lake, the clock, then what lies on it, its words, last the keys. `tale` runs as long as the clock's own
    // story, everything has its part of it. Closing runs it backwards; called back it goes on from what is seen
    property real tale: 1
    property int story: 0                                    // Motion.clockStory of this opening
    readonly property real span: story === 1 ? 1.2 : 1       // the shadow of an eclipse leaves over the right side: what stands there follows after it
    readonly property real leftP: part(0.44, 0.60)           // the windows beside the clock
    readonly property real rightP: story === 1 ? part(1, 1.2) : leftP
    NumberAnimation { id: teller; target: root; property: "tale"; to: 1 }
    function part(a, b) { var t = Math.max(0, Math.min(1, (tale * span - a) / (b - a))); return 1 - Math.pow(1 - t, 3) }
    function begin(back) {
        if (!back) { story = Motion.clockStory; tale = CarouselManager.styled || !Motion.on ? 1 : 0 }
        teller.duration = Math.max(1, Math.round((1 - tale) * span * Motion.clockStoryDur * (story ? 1 : 0.6))); teller.restart()
    }
    property real prog: 0
    NumberAnimation { id: anim; target: root; property: "prog"; to: 1; duration: Motion.summonDur; easing.type: Motion.easeOpen }
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            NumberAnimation { target: root; property: "tale"; to: Motion.shutTo * root.tale; duration: Motion.shutDur }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : 1; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0 } }
    }

    readonly property var dec: WeatherData.decode(knownCode)

    function azName(az) { return Config.t("skychart.dir_" + ["n","ne","e","se","s","so","o","no"][Math.round(az/45) % 8]) }
    function kpColor(k) { return k >= 7 ? Theme.magenta : k >= 5 ? Theme.gold : k >= 4 ? Theme.crystal : Theme.aurora }

    // ── photography mode + ring-focus navigation ──
    property bool photoMode: false                  // P: emphasise the photo-conditions arc, dim the rest
    property int  focusRing: -1                      // ↑/↓: 0 hourly · 1 astro · 2 daily · 3 photo (-1 none)
    // the day whose hours stand beside the clock: the one under the pointer, else the one chosen with ←→ or the wheel
    property int pointed: -1
    property int keyDay: -1
    readonly property int day: pointed >= 0 ? pointed : keyDay
    function stepDay(d) { var n = WeatherData.daily.length; if (n) { keyDay = day < 0 ? (d > 0 ? 0 : n - 1) : (day + d + n) % n; pointed = -1 } }
    property int shownDay: 0              // its words stay while the strip goes
    property real stripReveal: 1
    onDayChanged: {
        if (day < 0) return
        stripTurn.stop()
        if (!Motion.on || !visible) { shownDay = day; stripReveal = 1 } else if (hourStrip.opacity < 0.1) { shownDay = day; stripIn.restart() } else stripTurn.restart()
    }
    NumberAnimation { id: stripIn; target: root; property: "stripReveal"; from: 0; to: 1; duration: Motion.pace(320) }
    SequentialAnimation { id: stripTurn
        ScriptAction { script: stripIn.stop() }
        NumberAnimation { target: root; property: "stripReveal"; to: 0; duration: 90 }
        ScriptAction { script: { root.shownDay = root.day; stripIn.restart() } }
    }
    readonly property var ringRadii: [94, 138, Config.menuScene !== "nebula" ? 230 : 200, 245]
    readonly property var ringNames: [Config.t("meteore.ring_hourly"), Config.t("meteore.ring_riseset"), Config.t("meteore.ring_daily"), Config.t("meteore.ring_photo")]
    // One ring of the clock. The chosen one (or, for photographers, the photo arc) dims the others
    component Ring: Item {
        property int number: 0
        property real dim: root.focusRing >= 0 ? (root.focusRing === number ? 1 : 0.22) : root.photoMode ? (number === 3 ? 1 : 0.28) : 1
        anchors.fill: parent; opacity: dim * root.part(0.14 + number * 0.06, 0.36 + number * 0.06)      // from the inner one outwards
        Behavior on dim { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Easing.InOutSine } }
    }
    // One sign on it. New figures change it in place; without any it fades with those it had last
    component Sign: Item {
        property var now: null
        property var at: null
        onNowChanged: if (now) at = now
        Component.onCompleted: if (now) at = now
        opacity: now ? 1 : 0; visible: opacity > 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durMed; easing.type: Easing.InOutSine } }
    }
    // what is said below the clock and in its middle changes in the middle of a dip
    readonly property string caption: focusRing >= 0 ? "◈ " + ringNames[focusRing] : photoMode ? Config.t("meteore.photo_mode") : ""
    property string shownCaption: ""
    property real captionP: 1
    onCaptionChanged: if (Motion.on && visible && prog > 0.9) captionTurn.restart(); else { captionTurn.stop(); shownCaption = caption; captionP = 1 }
    SequentialAnimation { id: captionTurn
        NumberAnimation { target: root; property: "captionP"; to: 0; duration: 90; easing.type: Easing.InOutSine }
        ScriptAction { script: root.shownCaption = root.caption }
        NumberAnimation { target: root; property: "captionP"; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }
    // worst severity across the next 24h → a line of warning in the middle; -1: nothing is known
    readonly property int knows: WeatherData.live ? WeatherData.hourly.reduce(function(m, h) { return Math.max(m, h.sev) }, 0) : -1
    property int known: -1
    property int knownCode: -1
    property real knownP: 1
    function learn() { known = knows; if (knows >= 0) knownCode = WeatherData.code }
    onKnowsChanged: if (Motion.on && visible && prog > 0.3) knownTurn.restart(); else { knownTurn.stop(); learn(); knownP = 1 }
    Component.onCompleted: learn()
    Connections { target: WeatherData; function onCodeChanged() { if (!knownTurn.running && root.known >= 0 && WeatherData.code >= 0) root.knownCode = WeatherData.code } }
    SequentialAnimation { id: knownTurn
        NumberAnimation { target: root; property: "knownP"; to: 0; duration: 90; easing.type: Easing.InOutSine }
        ScriptAction { script: root.learn() }
        NumberAnimation { target: root; property: "knownP"; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }
    // contiguous severe-hour runs → warning arc segments on the hourly ring
    readonly property string sevText: {
        var runs = [], h = WeatherData.hourly, cur = null
        for (var i = 0; i < h.length; i++) {
            var s = h[i].sev
            if (s >= 1) {
                if (cur && i === cur.start + cur.count) { cur.count++; if (s > cur.sev) cur.sev = s }
                else { cur = { start: i, count: 1, sev: s }; runs.push(cur) }
            } else cur = null
        }
        return JSON.stringify(runs)
    }
    readonly property var sevRuns: JSON.parse(sevText)      // so they are built anew only when they are others

    MouseArea { anchors.fill: parent; onClicked: root.close() }
    HoverHandler { id: parHover; enabled: root.visible && Motion.on }
    Binding { target: ModalState; property: "parX"; value: parHover.hovered ? (parHover.point.position.x / root.width - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: parHover.hovered ? (parHover.point.position.y / root.height - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) {
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Right) { CarouselManager.next(); e.accepted = true; return }
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Left)  { CarouselManager.prev(); e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { if (root.keyDay >= 0) root.keyDay = -1; else if (root.focusRing >= 0) root.focusRing = -1; else if (root.photoMode) root.photoMode = false; else root.close(); e.accepted = true }
            else if (e.key === Qt.Key_P) { root.photoMode = !root.photoMode; root.focusRing = -1; e.accepted = true }
            else if (e.key === Qt.Key_Down) { root.focusRing = (root.focusRing + 1 + 4) % 4; e.accepted = true }
            else if (e.key === Qt.Key_Up)   { root.focusRing = (root.focusRing <= 0 ? 3 : root.focusRing - 1); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Left) { root.stepDay(e.key === Qt.Key_Right ? 1 : -1); e.accepted = true }
            else if (e.key === Qt.Key_S) { CarouselManager.go("skychart"); e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    DiscVeil {
        id: veil; menu: "meteore"; shown: root.visible; prog: root.prog; closing: closeAnim.running; zoom: Theme.discScale("meteore", root.height)
        DiscCrown { id: crown; host: veil; plate: 80; marks: false; clockHand: false; wheels: 0.32 }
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
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("meteore.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight }
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter
            text: (WeatherData.place + " · " + Math.abs(WeatherData.lat).toFixed(2) + "°" + (WeatherData.lat>=0?"N":"S") + " · " + Math.abs(WeatherData.lon).toFixed(2) + "°" + Config.t(WeatherData.lon >= 0 ? "skychart.dir_e" : "skychart.dir_o")).toUpperCase()
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2
            SoftShade {} }
    }
    Row {
        x: parent.width/2 + 180; y: parent.height/2 - 337; spacing: 5; opacity: root.prog * root.part(0.40, 0.54) * on; visible: on > 0
        property real on: WeatherData.live ? 1 : 0
        Behavior on on { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
        Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: Theme.aurora
            SequentialAnimation on opacity { running: root.visible && Motion.on; loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } } }
        Text { text: Config.t("meteore.live"); color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; SoftShade {} }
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
        function ux(deg) { return Math.sin(deg*Math.PI/180) }
        function uy(deg) { return -Math.cos(deg*Math.PI/180) }
        // the marks of the hours, four round the clock from the running one. The rings of a warning come near those at the sides, and
        // beyond them pass sun and moon: there "9 PM" stands in two lines
        readonly property var hourMarks: {
            var h0 = WeatherData.hourly[0] ? WeatherData.hourly[0].hour : new Date().getHours()
            return [0, 90, 180, 270].map(function(a) {
                var t = Config.hour((h0 + a / 15) % 24), two = a % 180 && !Config.barClock24, r = 116 + 2 * Math.abs(ux(a))
                var w = 0; if (two) t = t.replace("\u00a0", "\n"); t.split("\n").forEach(function(l) { w = Math.max(w, small.advanceWidth(l)) })
                return { text: t, x: px(r, a), y: py(r, a), w: w, h: small.height * (two ? 1.8 : 1), line: two ? 0.8 : 1 } })
        }

        WheelHandler { property int rolled: 0; onWheel: function(e) { rolled += e.angleDelta.y; var n = Math.trunc(rolled / 120); rolled -= n * 120; if (n) root.stepDay(n < 0 ? 1 : -1) } }      // from day to day

        // ring guides baked as one luminous engraving (build-ui-assets.py)
        Image {
            anchors.centerIn: parent
            width: 520; height: 520
            source: Config.assetUrl("ui/meteore-guides.png")
            sourceSize: Qt.size(1040, 1040)
            smooth: true; asynchronous: true; opacity: root.part(0.10, 0.30)
        }
        // (ring names live in the side legend next to the disc — see below)

        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor; visible: !crown.lake }
        Rectangle { visible: !crown.lake && decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            visible: !crown.lake
            RotationAnimation on rotation { running: root.visible && Motion.on; loops: Animation.Infinite; from: 0; to: 360; duration: 120000 }
            Repeater { model: 72
                Rectangle { width: 1; height: index%6===0?6:3; color: Theme.tint(Theme.gold, index%6===0?0.5:0.25); x: 258-width/2; y: 0; transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } } }
        }

        // ── focus highlight ring (drawn under the data rings) ──
        Rectangle {
            id: focusHalo
            anchors.centerIn: parent
            property int last: 0
            Connections { target: root; function onFocusRingChanged() { if (root.focusRing >= 0) focusHalo.last = root.focusRing } }
            property real rr: root.ringRadii[last]
            width: rr*2; height: width; radius: rr
            color: "transparent"; border.color: Theme.gold; border.width: 1.5
            opacity: root.focusRing >= 0 ? 0.55 : 0; visible: opacity > 0
            Behavior on rr { enabled: Motion.on && focusHalo.opacity > 0.1; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Easing.InOutSine } }
        }

        // ── outer photo-conditions arc (240°, 4 segments) ──
        Ring { number: 3
            Repeater {
                model: 4
                Sign {
                    id: arc
                    anchors.fill: parent
                    now: WeatherData.photo[index] || null
                    property color ink: WeatherData.photoCol(at ? at.q : 0)
                    property real bold: root.photoMode || root.focusRing === 3 ? 8 : 5
                    Behavior on ink { enabled: Motion.on; ColorAnimation { duration: Theme.durMed } }
                    Behavior on bold { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Shape { anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                        ShapePath { strokeColor: arc.ink; strokeWidth: arc.bold; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                            PathAngleArc { centerX: 260; centerY: 260; radiusX: 245; radiusY: 245; startAngle: 331 + index*60; sweepAngle: 58 } } }
                }
            }
        }

        // ── severe-weather arc bands — contiguous warning spans just inside the
        // hourly ring (the per-hour halos mark the exact hours; these read the span)
        Ring { Repeater {
            model: root.sevRuns
            Shape {
                anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                opacity: modelData.sev === 2 ? sevPulse.p : 0.8
                property var sevPulse: QtObject {
                    property real p: 1
                    SequentialAnimation on p {
                        running: modelData.sev === 2 && root.visible && Motion.on; loops: Animation.Infinite
                        NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0;  duration: 900; easing.type: Easing.InOutSine }
                    }
                }
                ShapePath {
                    strokeColor: modelData.sev === 2 ? WeatherData.severeAlertCol : WeatherData.severeWatchCol
                    strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 260; centerY: 260; radiusX: 86; radiusY: 86
                        startAngle: -90 + modelData.start / 24 * 360 + 1
                        sweepAngle: Math.max(2, modelData.count / 24 * 360 - 2)
                    }
                }
            }
        } }

        // ── aurora glow band on the north rim (only when a geomagnetic storm reaches ~50°N) ──
        Item {
            id: northlight
            property real on: WeatherData.kp >= 6 ? 1 : 0
            opacity: on * root.part(0.32, 0.54); visible: opacity > 0
            Behavior on on { enabled: Motion.on; NumberAnimation { duration: Theme.durSlow } }
            readonly property color ink: WeatherData.kp >= 8 ? Theme.tint(Theme.magenta, 0.11) : Theme.tint(Theme.aurora, 0.12)
            Item {
                Repeater {
                    model: 15
                    Rectangle {
                        property real deg: -42 + index*6           // deg 0 = top = North (disc.px/py convention)
                        width: 30; height: 30; radius: 15
                        x: disc.px(236, deg) - width/2
                        y: disc.py(236, deg) - height/2
                        color: northlight.ink
                    }
                }
                SequentialAnimation on opacity { running: northlight.visible && root.visible && Motion.on; loops: Animation.Infinite
                    NumberAnimation { to: 0.5; duration: 1500; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 1700; easing.type: Easing.InOutSine } }
            }
        }

        // ── ring 3 · 7-day forecast (r=200) ──
        Ring { number: 2; Repeater {
            model: 7
            Sign {
                id: dayItem
                now: WeatherData.daily[index] || null
                readonly property var dd: at || ({ dow: "", high: 0, low: 0, code: -1, precip: 0 })
                readonly property var de: WeatherData.decode(dd.code)
                readonly property real ang: index / 7 * 360
                readonly property bool today: index === 0
                x: disc.px(crown.lake ? 192 : 200, ang); y: disc.py(crown.lake ? 192 : 200, ang)
                // the pointer or the keys on a day: it lights up, and its hours stand beside the clock
                Item { anchors.centerIn: parent; width: 48; height: 56
                    HoverHandler { onHoveredChanged: if (!closeAnim.running) root.pointed = hovered && dayItem.now ? index : root.pointed === index ? -1 : root.pointed } }
                Item { anchors.centerIn: disco; width: 20; height: 20; HoverHalo { hovered: root.day === index; tint: Theme.gold; pad: 16; strength: 0.6 } }
                Rectangle { visible: dd.precip > 5; anchors.centerIn: disco; width: 30; height: 30; radius: 15; color: "transparent"; border.color: de.col; border.width: 2; opacity: 0.4 }
                Rectangle { visible: today; anchors.centerIn: disco; width: 28; height: 28; radius: 14; color: "transparent"; border.color: Theme.gold; border.width: 1.5 }
                Rectangle { id: disco; anchors.centerIn: parent; width: 20; height: 20; radius: 10; color: Theme.indigo; border.color: root.day === index ? Theme.gold : de.col; border.width: 1.5
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: de.g; font.pixelSize: Theme.textSM; color: de.col } }
                Text { textFormat: Text.PlainText; text: dd.dow; color: today || root.day === index ? Theme.gold : Theme.tint(Theme.mist, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    x: -width/2; y: -26 + (disc.uy(ang) < -0.3 ? -8 : 0) }
                Column { spacing: -1; x: -width/2; y: 13
                    Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: dd.high + "°"; color: WeatherData.tempColor(dd.high); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
                    Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: dd.low + "°"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
            }
        } }

        // where the hour of a rising or setting stands: beside its sign, wherever no day, hour or other sign is in the way
        FontMetrics { id: small; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
        readonly property var astroSpots: {
            var h = small.height, taken = [], out = [], i, k, a, r = crown.lake ? 192 : 200, E = WeatherData.astro, at = []
            function box(x, y, w, hh) { return { x: x - w / 2, y: y - hh / 2, w: w, h: hh } }
            function over(b) { var sum = 0; for (var k = 0; k < taken.length; k++) { var t = taken[k]; sum += Math.max(0, Math.min(b.x + b.w, t.x + t.w) - Math.max(b.x, t.x)) * Math.max(0, Math.min(b.y + b.h, t.y + t.h) - Math.max(b.y, t.y)) } return sum }
            // signs at nearly the same hour (a full moon rises at sunset) step aside, half each
            for (i = 0; i < E.length; i++) at.push(E[i].frac * 360)
            for (k = 0; k < 12; k++) for (i = 0; i < at.length; i++) for (var j = i + 1; j < at.length; j++) {
                var d = ((at[j] - at[i] + 540) % 360) - 180, push = (8 - Math.abs(d)) / 2
                if (push > 0.01) { var sg = d < 0 ? -1 : 1; at[j] += sg * push; at[i] -= sg * push }
            }
            for (i = 0; i < WeatherData.daily.length; i++) { a = i / WeatherData.daily.length * 360; var top = uy(a) < -0.3 ? 34 : 26, low = 13 + 2 * h; taken.push({ x: px(r, a) - 20, y: py(r, a) - top, w: 40, h: top + low }) }
            hourMarks.forEach(function(m) { taken.push(box(m.x, m.y, m.w + 4, m.h)) })
            for (i = 0; i < 24; i++) taken.push(box(px(94, i * 15), py(94, i * 15), 15, 15))
            for (i = 0; i < E.length; i++) taken.push(box(px(138, at[i]), py(138, at[i]), 18, 18))
            for (i = 0; i < E.length; i++) { a = at[i]
                var w = small.advanceWidth(Config.hm(E[i].time)) + 4, side = w / 2 + 11, best = null, least = 1e9
                var ways = [[ux(a) * 16, uy(a) * 16], [side, 0], [-side, 0], [0, 17], [0, -17], [side, 13], [-side, 13], [side, -13], [-side, -13], [side * 0.6, 17], [-side * 0.6, 17], [side * 0.6, -17], [-side * 0.6, -17]]
                for (k = 0; k < ways.length && least > 0; k++) { if (k === 0 && Math.abs(ux(a)) > 0.45) continue; var o = over(box(px(138, a) + ways[k][0], py(138, a) + ways[k][1], w, h - 2)); if (o < least) { least = o; best = ways[k] } }
                taken.push(box(px(138, a) + best[0], py(138, a) + best[1], w, h - 2)); out.push({ at: a, x: best[0], y: best[1] }) }
            return out
        }

        // ── ring 2 · astronomical events (r=138) ──
        Ring { number: 1; Repeater {
            model: 4
            Sign {
                now: WeatherData.astro[index] || null
                readonly property var ev: at || ({ kind: "sunrise", label: "", time: "", frac: 0 })
                readonly property var place: disc.astroSpots[index] || null
                property var spot: ({ at: 0, x: 0, y: 17 })
                onPlaceChanged: if (place) spot = place
                readonly property color col: ev.kind==="sunrise"?Theme.gold : ev.kind==="sunset"?Theme.rose : ev.kind==="moonrise"?Theme.moonstone : Theme.crystal
                x: disc.px(138, spot.at); y: disc.py(138, spot.at)
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: ev.label; font.pixelSize: Theme.textSM; color: col }
                Text { textFormat: Text.PlainText; text: ev.time ? Config.hm(ev.time) : ""; color: col; font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                    x: spot.x - width/2; y: spot.y - height/2 }
            }
        } }

        // ── ring 1 · hourly forecast (r=94), 24 markers, "now" at top ──
        Ring { Repeater {
            model: 24
            Sign {
                now: WeatherData.hourly[index] || null
                readonly property var hd: at || ({ code: -1, precip: 0, sev: 0 })
                readonly property var de: WeatherData.decode(hd.code)
                readonly property real ang: index / 24 * 360
                readonly property real sz: hd.precip <= 0 ? 3 : hd.precip <= 1 ? 4 : hd.precip <= 2 ? 5 : 6
                readonly property int sev: hd.sev
                x: disc.px(94, ang); y: disc.py(94, ang)
                // severe-weather band behind the hour marker (amber watch · pulsing magenta severe)
                Rectangle { visible: parent.sev > 0; anchors.centerIn: dot
                    width: dot.width + 9; height: width; radius: width/2; color: "transparent"
                    border.color: parent.sev === 2 ? WeatherData.severeAlertCol : WeatherData.severeWatchCol
                    border.width: parent.sev === 2 ? 2 : 1.5
                    SequentialAnimation on opacity { running: parent.sev === 2 && root.visible && Motion.on; loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 0.9; duration: 700; easing.type: Easing.InOutSine } } }
                Rectangle { visible: index === 0; anchors.centerIn: dot; width: dot.width+8; height: width; radius: width/2; color: "transparent"; border.color: Theme.gold; border.width: 1.5 }
                Rectangle { id: dot; anchors.centerIn: parent; width: parent.sz*2; height: width; radius: parent.sz; color: parent.de.col }
            }
        } }
        // hour orientation labels (00/06/12/18 from "now")
        Repeater {
            model: 4
            Text { required property int index; readonly property var m: disc.hourMarks[index]
                textFormat: Text.PlainText; text: m.text; horizontalAlignment: Text.AlignHCenter; lineHeight: m.line
                color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                x: m.x - width/2; y: m.y - m.h/2; opacity: root.part(0.36, 0.50) }
        }

        // ── centre alidade · current conditions dossier ──
        Rectangle { anchors.centerIn: parent; width: 168; height: 168; radius: 84
            color: Theme.tint(Theme.void_, 0.72); border.color: Theme.tint(Theme.gold, 0.18); border.width: 1; opacity: root.part(0.30, 0.44) }
        Column {
            anchors.centerIn: parent; width: 150; spacing: 1; opacity: root.knownP * root.part(0.50, 0.64)
            scale: Math.min(1, 140 / implicitHeight)   // the medallion is 168 across: larger text must still fit the circle
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 2
                Text { textFormat: Text.PlainText; text: root.known >= 0 ? Math.round(WeatherData.temp) : "--"; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 52; font.weight: Theme.serifTitleWeight }
                Text { textFormat: Text.PlainText; text: "°" + (Config.weatherUnit === "fahrenheit" ? "F" : "C"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(22); y: 6 }
            }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 5
                Text { textFormat: Text.PlainText; visible: root.known >= 0; text: root.dec.g; color: root.dec.col; font.pixelSize: Theme.cfs(14); anchors.verticalCenter: parent.verticalCenter }
                Text { textFormat: Text.PlainText; text: root.known >= 0 ? root.dec.cond : Config.t("meteore.nodata"); color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter
                       width: Math.min(implicitWidth, 140); elide: Text.ElideRight } }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; visible: root.known >= 0 || WeatherData.hourly.length > 0
                text: root.known >= 0 ? Config.t("meteore.feels") + Math.round(WeatherData.feels) + "°" : Config.t("meteore.asof") + WeatherData.asOf; color: Theme.textSecondary; font.family: Theme.fontSans; font.italic: true; font.pixelSize: Theme.textXS }
            // the medallion is a CIRCLE: down at the last row it is only ~113px wide, anything wider leaks onto
            // the rings. So the shortest row (humidity) stands last; pressure needs the room for its arrow
            Rectangle { width: 108; height: 1; visible: root.known >= 0; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
            Repeater {
                model: root.known >= 0 ? 3 : 0
                Item { id: fact; width: [128, 120, 108][index]; height: Theme.cfs(11); anchors.horizontalCenter: parent.horizontalCenter
                    readonly property var say: index === 0 ? [Config.t("meteore.wind"), WeatherData.windSpeed + " km/h" + (WeatherData.windSpeed < 100 ? " " + root.azName(WeatherData.windDir) : "")]
                        : index === 1 ? [Config.t("meteore.pressure"), WeatherData.pressure + " " + WeatherData.pressureTrend] : [Config.t("meteore.humidity"), WeatherData.humidity + "%"]
                    Text { textFormat: Text.PlainText; id: rowKey; anchors.left: parent.left; text: fact.say[0]; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
                    Text { textFormat: Text.PlainText; anchors.right: parent.right; text: fact.say[1]
                        color: fact.index === 1 && WeatherData.pressureTrend === "↗" ? Theme.gold : Theme.moonstone
                        width: Math.min(implicitWidth, parent.width - rowKey.implicitWidth - 6); elide: Text.ElideRight
                        font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                }
            }
            Item { width: 108; height: 4; visible: root.known > 0; anchors.horizontalCenter: parent.horizontalCenter      // between the figures and the warning
                Rectangle { width: parent.width; height: 1; y: 3; color: Theme.tint(Theme.gold, 0.22) } }
            // (photo window + Kp moved to the caption below the disc — they sat on the
            // circle's narrow bottom chord, spilling onto the rings)
            Text { textFormat: Text.PlainText; visible: root.known > 0; anchors.horizontalCenter: parent.horizontalCenter
                text: root.known === 2 ? Config.t("meteore.sev_storms") : Config.t("meteore.sev_unsettled")
                color: root.known === 2 ? WeatherData.severeAlertCol : WeatherData.severeWatchCol
                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
        }
    }

    // ── below the clock: the hours for photographs and Kp (the medallion's bottom chord is too narrow for them); the name of the
    // chosen ring takes their place ──
    Text { textFormat: Text.PlainText
        readonly property bool name: root.shownCaption !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 296; opacity: root.prog * root.part(0.60, 0.74) * root.captionP * (name ? 1 : 0.9)
        text: name ? root.shownCaption : WeatherData.bestPhoto === "" ? "" : Config.t("meteore.photo_label") + WeatherData.bestPhoto
              + (WeatherData.kp >= 0 ? "   ·   " + Config.t("meteore.kp") + WeatherData.kp.toFixed(0)
                                       + (WeatherData.kp >= 6 ? Config.t("meteore.aurora_possible") : "") : "")
        color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: name ? 1 : 0; font.weight: name ? Font.Bold : Font.Normal
        SoftShade {}
    }

    // ── the hours of the chosen day, every third one — beside the clock, below the list of the rings
    Column {
        id: hourStrip
        x: Math.max(12, parent.width / 2 - 300 - width)          // its end keeps clear of the clock
        y: parent.height / 2 + 64
        spacing: 6
        readonly property var dd: WeatherData.daily[root.shownDay] || ({ dow: "", high: 0, low: 0, hours: [] })
        property real on: root.day >= 0 && dd.hours.length ? 1 : 0
        Behavior on on { enabled: Motion.on; NumberAnimation { duration: 160 } }
        visible: opacity > 0.01; opacity: root.prog * on
        Text { textFormat: Text.PlainText
            opacity: Math.min(1, root.stripReveal * 3)
            text: hourStrip.dd.dow + "  ·  " + hourStrip.dd.high + "° / " + hourStrip.dd.low + "°"
            color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 1; font.weight: Font.Bold
            SoftShade { block: hourStrip; strength: 0.5 }
        }
        Row {
            Repeater {
                model: 8
                Column {
                    id: pip
                    required property int index
                    readonly property var h: hourStrip.dd.hours[index * 3] || null
                    readonly property var pd: WeatherData.decode(h ? h.code : -1)
                    width: Theme.cfs(Config.barClock24 ? 27 : 32); spacing: 1; visible: h !== null
                    Cascade { id: pipCas; index: pip.index; progress: root.stripReveal; lead: 0; beat: 0.07; span: 0.4 }
                    opacity: pipCas.p
                    transform: Translate { y: 4 * (1 - pipCas.p) }
                    Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: pip.h ? Config.hour(pip.h.hour) : ""; color: Theme.tint(Theme.mist, 0.6); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
                    Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: pip.pd.g; color: pip.pd.col; font.pixelSize: Theme.cfs(12) }
                    Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: pip.h ? Math.round(pip.h.temp) + "°" : ""; color: WeatherData.tempColor(pip.h ? pip.h.temp : 0); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.Bold }
                }
            }
        }
    }

    // ── ring legend — beside the disc; each row's marker echoes its ring's
    // relative size, and clicking a row focuses that ring (like ↑/↓)
    Column {
        id: legend
        x: parent.width / 2 - 260 - 226 - 20 * (1 - root.leftP)
        y: parent.height / 2 - 56
        spacing: 8
        opacity: root.prog * root.leftP
        Repeater {
            model: 4
            Item {
                id: leg
                required property int index
                readonly property bool on: root.focusRing === index
                width: lrow.implicitWidth; height: 18
                SoftShade { block: legend; visible: leg.index === 0; strength: 0.5 }
                Row {
                    id: lrow
                    spacing: 9
                    anchors.verticalCenter: parent.verticalCenter
                    Item {
                        width: 17; height: 17; anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            anchors.centerIn: parent
                            width: 5 + leg.index * 3.6; height: width; radius: width / 2
                            color: "transparent"
                            border.color: leg.on || legMouse.containsMouse ? Theme.gold : Theme.tint(Theme.gold, 0.5)
                            border.width: 1
                            Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                        }
                    }
                    Text { textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.ringNames[leg.index]
                        color: leg.on ? Theme.gold : legMouse.containsMouse ? Theme.moonstone : Theme.textSecondary
                        font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1
                        Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    }
                }
                MouseArea {
                    id: legMouse
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusRing = (root.focusRing === leg.index ? -1 : leg.index)
                }
            }
        }
    }

    // ── aurora pane — current Kp + NOAA 3-day outlook, beside the disc on the
    // right (mirrors the ring legend on the left)
    Sign {
        x: parent.width / 2 + 260 + 36 + 20 * (1 - root.rightP)
        y: parent.height / 2 - 56
        now: Config.meteoreAurora && WeatherData.kp >= 0 ? { kp: WeatherData.kp } : null
        Column {
            id: aurora
            readonly property real kp: parent.at ? parent.at.kp : 0
            spacing: 8; opacity: root.prog * root.rightP
            Text {
                text: Config.t("meteore.aurora_title")
                color: Theme.tint(Theme.gold, 0.75)
                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2; font.weight: Font.Bold
                SoftShade { block: aurora; strength: 0.5 }
            }
            // current Kp — 9-cell segment bar
            Row {
                spacing: 3
                Repeater {
                    model: 9
                    Rectangle {
                        width: 9; height: 14; radius: 2
                        color: index < Math.round(aurora.kp) ? root.kpColor(aurora.kp) : Theme.tint(Theme.moonstone, 0.10)
                        border.color: Theme.tint(Theme.moonstone, 0.12); border.width: 1
                        Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durMed } }
                    }
                }
            }
            Row {
                spacing: 6
                Text { textFormat: Text.PlainText; text: "Kp " + aurora.kp.toFixed(1); color: root.kpColor(aurora.kp); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(12); font.weight: Font.Bold; font.features: ({ "tnum": 1 }) }
                Text { anchors.verticalCenter: parent.verticalCenter; text: Config.t("meteore.kp_now"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
            }
            Text {
                visible: aurora.kp >= 6
                width: 190; wrapMode: Text.WordWrap
                text: Config.t("meteore.aurora_lat_note")
                color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
            // 3-day outlook: a question of its own, it may come later than the rest
            Column {
                id: outlook
                spacing: 8
                opacity: WeatherData.kpOutlook.length ? 1 : 0
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
                Text {
                    text: Config.t("meteore.kp_outlook")
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1
                    topPadding: 2
                }
                Repeater {
                    model: 3
                    Sign {
                        id: outDay
                        now: WeatherData.kpOutlook[index] || null
                        readonly property color ink: root.kpColor(Math.round(at ? at.maxKp : 0))
                        width: 100; height: 16
                        Text { textFormat: Text.PlainText
                            width: 42; text: outDay.at ? outDay.at.label : ""
                            color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                            anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                        }
                        Rectangle {
                            x: 50; width: okT.implicitWidth + 12; height: 16; radius: 6
                            color: Theme.tint(outDay.ink, 0.16)
                            border.color: outDay.ink; border.width: 1
                            Text { textFormat: Text.PlainText; id: okT; anchors.centerIn: parent; text: "Kp " + (outDay.at ? outDay.at.maxKp : 0).toFixed(0); color: outDay.ink; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.features: ({ "tnum": 1 }) }
                        }
                    }
                }
            }
        }
    }

    HintLine {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 320; opacity: root.prog * root.part(0.70, 0.84) * veil.clear(180)
        text: Config.t("meteore.footer")
    }
    } }  // scaleWrap, veil
}
