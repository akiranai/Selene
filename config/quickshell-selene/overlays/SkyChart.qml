import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Sky Chart — Voûte céleste (sky-chart, carousel #7). The 520px disc IS the sky dome:
// zenith at centre, horizon at the gold rim, N at top. Real stars/constellations/planets/
// moon/sun at their live alt-az positions for the observer (SkyData does the astronomy).
// Time slider scrubs the night; ↑↓ scrub the date. Hover an object → identification card.
// Projection is true stereographic (Config.skychartStereographic; SkyData.project). Layers:
// curated Messier DSOs (D), light-pollution horizon glow (Config.skychartBortle), approximate IAU
// boundaries for the 6 charted constellations (B), and tracked satellites (A; approximate, fresh
// TLE). Deferred: full Hipparcos catalogue.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: -1   // span under the bar's 30px zone so the scrim covers the full screen (no bright top strip)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:skychart"

    IpcHandler {
        target: "skychart"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
    }

    Connections {
        target: ModalState
        function onCall(name) { if (name === "skychart") root.open() }
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "skychart" && root.visible) root.close() }
    }

    // ── state ──
    property bool following: true          // live "now" vs scrubbed
    property bool showLines: true
    property bool showLabels: true
    property bool showPlanets: true
    property bool showMoon: true
    property bool showDso: true            // deep-sky objects (Messier)
    property bool showBounds: false        // IAU constellation boundaries (busy — off by default)
    property bool showSat: true            // tracked satellites (ISS, etc.)
    property var hovered: null             // {kind,o} under the pointer, or null
    property var found: null               // search result {kind,name,disp} or null
    readonly property string hoverKey: hovered ? hovered.kind + ":" + hovered.o.name : ""
    readonly property string foundKey: found ? found.kind + ":" + found.name : ""
    readonly property var foundAt: found ? SkyData.locate(found.kind, found.name) : null      // where it stands, also below the horizon
    readonly property bool foundUp: !!foundAt && foundAt.up
    readonly property var foundRise: found && !foundUp ? SkyData.crossing(found.kind, found.name, SkyData.observerTime.getTime(), true) : null
    property bool searchOpen: false
    property var suggestions: []
    property int suggested: 0              // the one Return takes
    property var nameWay: ({})             // where each name stood last

    function pickResult(e) { found = { kind: e.kind, name: e.name, disp: e.disp }; closeSearch() }
    function closeSearch() { searchOpen = false; suggestions = []; searchField.text = ""; keySink.forceActiveFocus() }
    function openSearch()  { searchOpen = true; searchField.forceActiveFocus() }

    // the line at the foot says the next thing in the middle of a dip
    property bool footSearch: false
    property real footP: 1
    onSearchOpenChanged: if (Motion.on && visible && prog > 0.9) footTurn.restart(); else { footTurn.stop(); footSearch = searchOpen; footP = 1 }
    SequentialAnimation { id: footTurn
        NumberAnimation { target: root; property: "footP"; to: 0; duration: 90; easing.type: Easing.InOutSine }
        ScriptAction { script: root.footSearch = root.searchOpen }
        NumberAnimation { target: root; property: "footP"; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }

    // keep SkyData's fast satellite tick alive only while the layer is visible
    Binding { target: SkyData; property: "satActive"; value: root.visible && root.showSat }
    Binding { target: SkyData; property: "live"; value: root.following }
    Binding { target: SkyData; property: "turns"; value: root.visible && Motion.on }

    // called back while it closes: as it was
    function open() {
        closeAnim.stop(); eclipseGlow = 0
        if (!visible) { following = true; found = null; hovered = null; nameWay = ({}); closeSearch(); SkyData.observerTime = new Date(); SkyData.fetchTLE() }
        ModalState.requestOpen("skychart"); if (CarouselManager.styled) prog = 1; begin(visible); visible = true; anim.restart(); keySink.forceActiveFocus()
    }
    function close()  { if (closeAnim.running) return; anim.stop(); teller.stop(); ModalState.released("skychart"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    // live tick (only while following)
    Timer { interval: 20000; running: root.visible && root.following; repeat: true; onTriggered: SkyData.observerTime = new Date() }

    function shiftMinutes(n) { var t = new Date(SkyData.observerTime); t.setMinutes(t.getMinutes()+n); following = false; SkyData.observerTime = t }
    function shiftDays(n)    { var t = new Date(SkyData.observerTime); t.setDate(t.getDate()+n);       following = false; SkyData.observerTime = t }
    function resetNow()      { following = true; SkyData.observerTime = new Date() }
    function setTimeOfDay(frac) {
        var t = new Date(SkyData.observerTime); t.setHours(0,0,0,0)
        t.setSeconds(Math.min(86399, Math.round(frac*86400))); following = false; SkyData.observerTime = t
    }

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
    property real eclipseGlow: 0   // gold rim flash while the dome collapses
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

    // One thing of the sky. When it sets or its layer goes, it fades where it stood last.
    component Thing: Item {
        property var now: null
        property var at: null
        onNowChanged: if (now) at = now
        Component.onCompleted: if (now) at = now
        x: at ? at.x : 0; y: at ? at.y : 0
        opacity: now ? 1 : 0; visible: opacity > 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
    }
    // The name beside it: spot = where, counted from the thing. Another place: it glides there.
    component Name: Text {
        property var spot: null
        property var at: [0, 0]
        onSpotChanged: if (spot) at = spot
        Component.onCompleted: if (spot) at = spot
        textFormat: Text.PlainText; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold
        x: at[0]; y: at[1]
        readonly property bool crossed: spot !== null && root.showSat && SkyData.satellites.some(function(s) { var u = s ? s.x - parent.x - spot[0] : 0, v = s ? s.y - parent.y - spot[1] : 0; return s && u > -7 && u < width + 7 && v > -7 && v < height + 7 })
        property real on: spot && !crossed ? 1 : 0       // a satellite passes over it: it gives way
        opacity: on * root.part(0.44, 0.60); visible: opacity > 0
        Behavior on x { enabled: Motion.on && opacity > 0.5; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: Motion.on && opacity > 0.5; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on on { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
    }

    readonly property var monthsFr: [Config.t("skychart.month_jan"),Config.t("skychart.month_feb"),Config.t("skychart.month_mar"),Config.t("skychart.month_apr"),Config.t("skychart.month_may"),Config.t("skychart.month_jun"),Config.t("skychart.month_jul"),Config.t("skychart.month_aug"),Config.t("skychart.month_sep"),Config.t("skychart.month_oct"),Config.t("skychart.month_nov"),Config.t("skychart.month_dec")]
    function fmtDate(t) { return t.getDate() + " " + monthsFr[t.getMonth()] + " " + t.getFullYear() }
    readonly property bool daytime: SkyData.view.sun.alt > -6
    property real day: { var k = Math.max(0, Math.min(1, (SkyData.view.sun.alt + 12) / 14)); return k * k * (3 - 2 * k) }      // 0 night, 1 day; between them dusk
    Behavior on day { enabled: SkyData.turns; NumberAnimation { duration: Motion.pace(240); easing.type: Easing.OutSine } }      // a click from midnight to noon: the light comes, it is not switched on

    // azimuth → compass name
    function azName(az) {
        var dirs = [Config.t("skychart.dir_n"),Config.t("skychart.dir_ne"),Config.t("skychart.dir_e"),Config.t("skychart.dir_se"),Config.t("skychart.dir_s"),Config.t("skychart.dir_so"),Config.t("skychart.dir_o"),Config.t("skychart.dir_no")]
        return dirs[Math.round(az/45) % 8]
    }
    function dsoTypeFr(t) {
        return t === "galaxy" ? Config.t("skychart.dso_galaxy") : t === "nebula" ? Config.t("skychart.dso_nebula")
             : t === "open" ? Config.t("skychart.dso_open") : t === "globular" ? Config.t("skychart.dso_globular") : Config.t("skychart.dso_object")
    }
    // the card's words: rows of [what, how much]; without a "what" the row stands in the middle
    function whereRows(o) { return [[Config.t("skychart.row_altitude"), Math.round(o.alt) + "°"], [Config.t("skychart.row_azimut"), azName(o.az) + " · " + Math.round(o.az) % 360 + "°"]] }
    function tell(kind, o) {
        var more = kind === "star" ? [[Config.t("skychart.row_magnitude"), o.mag.toFixed(2)]]
            : kind === "dso" ? [[Config.t("skychart.row_type"), dsoTypeFr(o.type)], [Config.t("skychart.row_magnitude"), o.mag.toFixed(1)]]
            : kind === "sat" ? [[Config.t("skychart.row_type"), Config.t("skychart.satellite")], [Config.t("skychart.row_distance"), Math.round(o.range) + " km"]]
            : kind === "moon" ? [[Config.t("skychart.row_phase"), Math.round(o.illum * 100) + Config.t("skychart.illuminated")], ["", o.phaseName]] : []
        return { title: kind === "moon" || kind === "sun" ? Config.t("skychart." + kind) : SkyData.label(o.name), rows: whereRows(o).concat(more) }
    }
    function tellFound() {
        return { title: found.disp, sought: true, rows: !foundAt ? [["", Config.t("skychart.search_unknown")]] : foundUp ? whereRows(foundAt)
            : [["", Config.t("skychart.search_below")], ["", foundRise ? Config.t("skychart.search_rises") + foundRise.at + " · " + azName(foundRise.az) : Config.t("skychart.search_norise")]] }
    }
    function bestTarget() {
        var best = null
        if (root.showPlanets) SkyData.view.planets.forEach(function(p) { if (p && p.name !== "Uranus" && p.name !== "Neptune" && (!best || p.alt > best.alt)) best = p })
        return best
    }

    // backdrop is the shared CosmicBackdropWindow (continuous across carousel swaps);
    // its own dark hour — SkyHours "skychart" — now settles the sky so the real catalogue reads clean (the old
    // full-screen scrim popped in at the carousel's map moment and blinked the whole screen on every swap here)
    MouseArea { anchors.fill: parent; onClicked: root.close() }
    HoverHandler { id: parHover; enabled: root.visible && Motion.on }
    Binding { target: ModalState; property: "parX"; value: parHover.hovered ? (parHover.point.position.x / root.width - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: parHover.hovered ? (parHover.point.position.y / root.height - 0.5) * 2 : 0; when: root.visible && Motion.on }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) {
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Right) { CarouselManager.next(); e.accepted = true; return }
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Left)  { CarouselManager.prev(); e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { if (root.found) root.found = null; else root.close(); e.accepted = true }
            else if (e.key === Qt.Key_S || e.key === Qt.Key_Slash) { root.openSearch(); e.accepted = true }
            else if (e.modifiers & Qt.ShiftModifier && e.key === Qt.Key_Left)  { root.shiftMinutes(-60); e.accepted = true }
            else if (e.modifiers & Qt.ShiftModifier && e.key === Qt.Key_Right) { root.shiftMinutes(60);  e.accepted = true }
            else if (e.key === Qt.Key_Left)  { root.shiftMinutes(-15); e.accepted = true }
            else if (e.key === Qt.Key_Right) { root.shiftMinutes(15);  e.accepted = true }
            else if (e.key === Qt.Key_Up)    { root.shiftDays(1);  e.accepted = true }
            else if (e.key === Qt.Key_Down)  { root.shiftDays(-1); e.accepted = true }
            else if (e.key === Qt.Key_T)     { root.resetNow(); e.accepted = true }
            else {
                var layer = { [Qt.Key_C]: "showLines", [Qt.Key_L]: "showLabels", [Qt.Key_P]: "showPlanets", [Qt.Key_M]: "showMoon", [Qt.Key_D]: "showDso", [Qt.Key_B]: "showBounds", [Qt.Key_A]: "showSat" }[e.key]
                if (layer) { if (!e.isAutoRepeat) root[layer] = !root[layer]; e.accepted = true }
            }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    DiscVeil {
        id: veil; menu: "skychart"; shown: root.visible; prog: root.prog; closing: closeAnim.running; zoom: Theme.discScale("skychart", root.height)
        DiscCrown { id: crown; host: veil; discSize: 560; hub: 0; wheels: 0; marks: false; letters: 8; clockHand: false; visible: lake }
    Item {
        id: scaleWrap
        anchors.fill: parent; scale: veil.zoom
        opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

    // ── title ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - (crown.lake ? 318 : 294) - height   // sits on the rim, whatever the text size
        spacing: 2; opacity: root.prog * root.part(0.36, 0.50) * veil.clear(0)
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("skychart.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight }
        Row {
            id: whence
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
            Text { id: whenceT; textFormat: Text.PlainText; text: (Config.weatherPlace + " · " + Math.abs(SkyData.lat).toFixed(2) + "°" + (SkyData.lat>=0?"N":"S") + " · " + root.fmtDate(SkyData.observerTime) + " ·").toUpperCase()
                color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.letterSpacing: 2; font.features: ({ "tnum": 1 })
                SoftShade { block: whence } }
            Text { textFormat: Text.PlainText; width: whenceFace.advanceWidth(Config.hm("22:00")); text: Config.hm(SkyData.observerTime); color: whenceT.color; font: whenceT.font }      // as wide as its widest: the place beside it stands still
        }
        FontMetrics { id: whenceFace; font: whenceT.font }
    }
    // live indicator
    Row {
        x: parent.width/2 + 175; y: parent.height/2 - (crown.lake ? 361 : 337); spacing: 5; opacity: root.prog * root.part(0.40, 0.54) * on
        property real on: root.following ? 1 : 0.35
        Behavior on on { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
        Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: Theme.aurora
            SequentialAnimation on opacity { running: root.visible && root.following && Motion.on; loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } } }
        Text { text: Config.t("skychart.live"); color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; SoftShade {} }
    }

    // eclipse flash — gold ring riding the collapsing rim as the dome closes
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        z: 80
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    // ════════════════════ the dome ════════════════════
    Item {
        id: dome
        anchors.centerIn: parent
        width: 520; height: 520
        // open: gentle settle · close: collapse toward the centre (eclipse)
        scale: (0.94 + root.prog*0.06) * Motion.grow(root.prog, closeAnim.running)
        opacity: root.prog * root.part(0.22, 0.44)       // when the lake is there; by day it is a bright thing
        // pointer-depth parallax — the dome drifts a touch opposite the cursor
        transform: [
            Translate { x: Dial.leanX; y: Dial.leanY },
            // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
            Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
        ]

        // on the lake the clock's enamel band is the horizon: the map lies in its glass

        // the sky behind the map, night, and day over it. Painted once for each palette
        Repeater {
            model: 2
            Canvas {
                function mix(a) { return Qt.tint(Painted.tones[0], Qt.alpha(Painted.tones[1], a)) }
                readonly property color inner: mix(index ? 0.8 : 0.12)
                readonly property color mid: mix(index ? 0.6 : 0)
                readonly property color rim: index ? mix(0.36) : Qt.tint(mid, Qt.alpha(Painted.sky[0], 0.6))
                anchors.fill: parent; opacity: index ? root.day : 1; visible: opacity > 0
                onRimChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"), g = ctx.createRadialGradient(260, 260, 10, 260, 260, 252); ctx.reset()
                    g.addColorStop(0, inner); g.addColorStop(0.7, mid); g.addColorStop(1, rim)
                    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(260, 260, 252, 0, 2 * Math.PI); ctx.fill()
                }
            }
        }

        // light-pollution horizon glow — the towns' light brightening toward the rim,
        // intensity scaled by the local Bortle class (1 = pristine/invisible, 9 = inner-city).
        Canvas {
            id: lpCanvas
            readonly property real strength: (Math.max(1, Math.min(9, Config.skychartBortle)) - 1) / 8 * (crown.lake ? 0.3 : 1) * 0.34
            readonly property color ink: Painted.warm
            anchors.fill: parent; opacity: 1 - root.day; visible: opacity > 0
            onStrengthChanged: requestPaint()
            onInkChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"), g = ctx.createRadialGradient(260, 260, 100, 260, 260, 252); ctx.reset()      // ~45° alt → horizon
                g.addColorStop(0, Theme.tint(ink, 0)); g.addColorStop(1, Theme.tint(ink, strength))
                ctx.fillStyle = g; ctx.beginPath(); ctx.arc(260, 260, 252, 0, 2 * Math.PI); ctx.fill()
            }
        }

        // altitude guide circles (30°, 60°) + gold horizon rim
        Repeater {
            model: [30, 60]
            Rectangle { anchors.centerIn: parent
                width: 2 * SkyData.radius(modelData); height: width; radius: width/2
                color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.13); border.width: 1 }
        }
        Rectangle { anchors.centerIn: parent; width: 2*SkyData.domeR; height: width; radius: SkyData.domeR
            color: "transparent"; border.color: Theme.tint(Theme.gold, 0.7); border.width: crown.lake ? 0 : 1 }

        // cardinal directions (static — horizon-fixed view, N always at top)
        Repeater {
            model: [ {t:Config.t("skychart.dir_n"),az:0,big:true}, {t:Config.t("skychart.dir_e"),az:90,big:true}, {t:Config.t("skychart.dir_s"),az:180,big:true}, {t:Config.t("skychart.dir_o"),az:270,big:true},
                     {t:Config.t("skychart.dir_ne"),az:45}, {t:Config.t("skychart.dir_se"),az:135}, {t:Config.t("skychart.dir_so"),az:225}, {t:Config.t("skychart.dir_no"),az:315} ]
            Text { textFormat: Text.PlainText
                property real rr: crown.lake ? 265 : SkyData.domeR + (modelData.big ? 16 : 13)
                x: 260 + rr*Math.sin(modelData.az*Math.PI/180) - width/2
                y: 260 - rr*Math.cos(modelData.az*Math.PI/180) - height/2
                text: modelData.t
                color: modelData.big ? Theme.gold : Theme.tint(Theme.cyan, 0.75); opacity: root.part(0.68, 0.82)      // the enamel under them comes last
                font.family: modelData.big ? Theme.fontSerif : Theme.fontSans
                font.pixelSize: modelData.big ? 15 : 9; font.weight: modelData.big ? Theme.serifTitleWeight : Font.Bold
            }
        }

        // ── IAU constellation boundaries (dashed, cool tint — distinct from the gold stick figures) ──
        Canvas {
            id: boundCanvas
            anchors.fill: parent
            opacity: root.showBounds ? 1 : 0; visible: opacity > 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                ctx.setLineDash([3, 4]); ctx.lineWidth = 1; ctx.strokeStyle = Theme.tint(Theme.cyan, 0.42)
                SkyData.boundaries().forEach(function(l) { ctx.beginPath(); ctx.moveTo(l[0], l[1]); ctx.lineTo(l[2], l[3]); ctx.stroke() })
            }
            onVisibleChanged: if (visible) requestPaint()
            Connections { target: SkyData; enabled: boundCanvas.visible; function onViewChanged() { boundCanvas.requestPaint() } }
        }

        // Where every name stands. First the planets, then the bright stars, then the constellations: each takes the first place
        // beside its sign that is still free and inside the dome. A star or constellation without a free place stays without a name.
        FontMetrics { id: boldFace; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
        FontMetrics { id: starFace; font.family: Theme.fontSerif; font.italic: true; font.pixelSize: Theme.textXS }
        FontMetrics { id: wideFace; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
        FontMetrics { id: leanFace; font.family: Theme.fontSans; font.italic: true; font.pixelSize: Theme.textXS }
        // two boxes too near each other: words keep a little air between them
        function meets(a, b) { return a.x < b.x + b.w + 2.5 && b.x < a.x + a.w + 2.5 && a.y < b.y + b.h && b.y < a.y + a.h }
        function inside(b) { var R = SkyData.domeR - 2; return Math.pow(Math.max(Math.abs(b.x - 260), Math.abs(b.x + b.w - 260)), 2) + Math.pow(Math.max(Math.abs(b.y - 260), Math.abs(b.y + b.h - 260)), 2) < R * R }
        // what of the figures a word would lie on: a star counts three, a line one
        function under(b) {
            return SkyData.view.lines.reduce(function(sum, l) {
                function on(k) { var x = l.x + (l.x2 - l.x) * k, y = l.y + (l.y2 - l.y) * k; return x > b.x - 2 && x < b.x + b.w + 2 && y > b.y && y < b.y + b.h }
                if (!l) return sum
                var c = (on(0) ? 3 : 0) + (on(1) ? 3 : 0)
                if (!c && root.showLines) for (var k = 0.1; k < 0.95 && !c; k += 0.1) if (on(k)) c = 1
                return sum + c
            }, 0)
        }
        // a word that is nearer to another figure than to its own seems to be that one's name: as bad as one on a star
        function astray(b, of) {
            var own = 1e9, other = 1e9
            SkyData.view.lines.forEach(function(l) {
                if (l) [[l.x, l.y], [l.x2, l.y2]].forEach(function(p) {
                    var d = Math.pow(Math.max(b.x - p[0], 0, p[0] - b.x - b.w), 2) + Math.pow(Math.max(b.y - p[1], 0, p[1] - b.y - b.h), 2)
                    if (l.of === of) own = Math.min(own, d); else other = Math.min(other, d)
                })
            })
            return other < own ? 3 : 0
        }
        // the places for the name of a figure: below, above, right and left of each of its stars, seen from (x, y). null: that star is not up
        function around(of, x, y, w, h) {
            var out = []
            SkyData.lines.forEach(function(s, i) {
                if (s[2] !== of) return
                var l = SkyData.view.lines[i]
                if (!l) out.push(null, null, null, null, null, null, null, null)
                else [[l.x - x, l.y - y], [l.x2 - x, l.y2 - y]].forEach(function(p) { out.push([p[0] - w / 2, p[1] + 8], [p[0] - w / 2, p[1] - h - 8], [p[0] + 12, p[1] - h / 2], [p[0] - w - 12, p[1] - h / 2]) })
            })
            return out
        }
        readonly property var names: {
            var V = SkyData.view, taken = [], out = { p: [], s: [], c: [], moon: null, brief: false, sun: null, zenith: null }, day = V.sun.alt > -6
            function over(b) { var sum = 0; for (var n = 0; n < taken.length; n++) { var t = taken[n]; sum += Math.max(0, Math.min(b.x + b.w, t.x + t.w) - Math.max(b.x, t.x)) * Math.max(0, Math.min(b.y + b.h, t.y + t.h) - Math.max(b.y, t.y)) } return sum }
            function hits(b) { for (var n = 0; n < taken.length; n++) if (dome.meets(b, taken[n])) return true; return false }
            function sign(o, r) { if (o) taken.push({ x: o.x - r, y: o.y - r, w: 2 * r, h: 2 * r }) }
            // a name keeps the place it had as long as that is free, so nothing jumps while the sky turns
            function put(id, x, y, gap, w, h, below, must, near, clear) {
                var ways = below ? [[-w / 2, 8], [-w / 2, -h - 8], [12, -h / 2], [-w - 12, -h / 2], [-w / 2, 16], [-w / 2, -h - 16], [-w / 2, 24], [-w / 2, -h - 24]]
                    : [[gap, -h / 2], [-w - gap, -h / 2], [-w / 2, gap], [-w / 2, -h - gap], [gap, 3], [gap, -h - 3], [-w - gap, 3], [-w - gap, -h - 3]], first = null, least = 1e9
                if (id === "zenith") ways.length = 4
                if (near === false && !below) ways = ways.concat([[gap + 6, -h - 10], [-w - gap - 6, -h - 10], [gap + 6, 10], [-w - gap - 6, 10], [-w / 2, gap + 13], [-w / 2, -h - gap - 13], [gap + 16, -h / 2], [-w - gap - 16, -h / 2]])
                if (near) ways = [ways[0], ways[2], ways[3], ways[1], [-w / 4, gap], [-3 * w / 4, gap], [-w + 8, gap], [-8, gap], [-w / 4, -h - gap], [-3 * w / 4, -h - gap], [-w + 8, -h - gap], [-8, -h - gap]]      // two lines: under or over the sign rather than far beside it
                var was = root.nameWay[id]
                if (clear) {      // names of stars and figures: where they cover least of the figures. They look for another place only when a star comes under them or another figure is nearer
                    var mid = [0, 0], own = 0
                    if (below) { ways = dome.around(clear, x, y, w, h); V.lines.forEach(function(l) { if (l && l.of === clear) { mid[0] += l.x + l.x2; mid[1] += l.y + l.y2; own += 2 } }) }
                    var cost = ways.map(function(v) {
                        if (!v) return 99
                        var b = { x: x + v[0], y: y + v[1], w: w, h: h }
                        if (!dome.inside(b) || hits(b)) return 99
                        return dome.under(b) + (below ? dome.astray(b, clear) + 0.01 * Math.hypot(b.x + w / 2 - mid[0] / own, b.y + h / 2 - mid[1] / own) : 0)      // near the middle of its figure
                    }), few = Math.min.apply(null, cost)
                    if (few === 99) return null
                    var way = was !== undefined && cost[was] < 99 && (cost[was] < 3 || few >= 3) ? was : cost.indexOf(few)
                    taken.push({ x: x + ways[way][0], y: y + ways[way][1], w: w, h: h }); root.nameWay[id] = way; return ways[way]
                }
                if (was !== undefined && was < ways.length) { var wb = { x: x + ways[was][0], y: y + ways[was][1], w: w, h: h }; if (dome.inside(wb) && !hits(wb)) { taken.push(wb); return ways[was] } }
                for (var n = 0; n < ways.length; n++) { var b = { x: x + ways[n][0], y: y + ways[n][1], w: w, h: h }; if (!dome.inside(b)) continue; if (!hits(b)) { taken.push(b); root.nameWay[id] = n; return ways[n] } if (must) { var o = over(b); if (o < least) { least = o; first = ways[n] } } }
                if (must && first) taken.push({ x: x + first[0], y: y + first[1], w: w, h: h })
                return must ? (first || ways[0]) : null
            }
            var moon = root.showMoon ? V.moon : null, sun = V.sun.x === undefined ? null : V.sun, P = root.showPlanets ? V.planets : [], S = root.showLabels && !day ? V.stars : [], C = root.showLabels ? V.names : []
            sign(sun, 15); sign(moon, 9)
            P.forEach(function(o) { if (o) sign(o, o.sz) })
            if (root.showDso) V.dsos.forEach(function(o) { sign(o, 5) })
            S.forEach(function(o) { if (o && o.mag <= 1.8) sign(o, 2) })
            if (root.foundUp) sign(root.foundAt, 18)
            var top = { x: 254, y: 254, w: 12, h: 12 }, free = !hits(top); if (free) taken.push(top)        // the cross at the zenith, where no body stands
            if (moon) {      // two lines; where they have no room only its name, the card says the rest
                var word = boldFace.advanceWidth(Config.t("skychart.moon"))
                var wide = Math.max(word, boldFace.advanceWidth(moon.phaseName + " · 00°")), high = 2 * boldFace.height + 1
                out.moon = put("moon", moon.x, moon.y, 13, wide, high, false, false, true)
                if (!out.moon) { out.brief = true; wide = word; high = boldFace.height; out.moon = put("moon1", moon.x, moon.y, 13, wide, high, false, true, false) }
                out.moonBox = { x: out.moon[0], y: out.moon[1], w: wide, h: high }
            }
            if (sun) out.sun = put("sun", sun.x, sun.y, 18, boldFace.advanceWidth(Config.t("skychart.sun")), boldFace.height, false, false, false)
            out.p = P.map(function(o) { return o && put(o.name, o.x, o.y, o.sz + 4, boldFace.advanceWidth(SkyData.label(o.name)), boldFace.height, false, false, false) })
            // outside the arms of the star's cross, else "Rigel" reads "Riget"
            out.s = S.map(function(o) { return o && o.mag <= 1.8 ? put(o.name, o.x, o.y, o.mag <= 0.5 ? 11 : o.mag <= 1.5 ? 9 : 5, starFace.advanceWidth(SkyData.label(o.name)), starFace.height - 3, false, false, undefined, true) : null })
            out.c = C.map(function(o) { return o && put("c" + o.name, o.x, o.y, 8, wideFace.advanceWidth(SkyData.label(o.name)), wideFace.height - 2, true, false, undefined, o.name) })
            if (free) out.zenith = put("zenith", 260, 260, 8, wideFace.advanceWidth(Config.t("skychart.zenith")) + 6, wideFace.height - 2, true, false) || false      // the last to choose
            out.taken = taken
            return out
        }
        // the satellites move all the time: their names look for a place among the others and move none of them
        readonly property var satSpots: {
            var T = dome.names.taken.slice(), Q = root.showSat ? SkyData.satellites : [], h = boldFace.height
            Q.forEach(function(o) { if (o) T.push({ x: o.x - 6, y: o.y - 6, w: 12, h: 12 }) })
            return Q.map(function(o) {
                if (!o) return null
                var w = boldFace.advanceWidth(SkyData.label(o.name)), ways = [[10, -h / 2], [-w - 10, -h / 2], [-w / 2, 8], [-w / 2, -h - 8], [10, 6], [10, -h - 6], [-w - 10, 6], [-w - 10, -h - 6], [-w / 2, 20], [-w / 2, -h - 20], [22, -h / 2], [-w - 22, -h / 2]]
                for (var n = -1; n < ways.length; n++) {
                    var k = n < 0 ? root.nameWay["s" + o.name] || 0 : n, b = { x: o.x + ways[k][0], y: o.y + ways[k][1], w: w, h: h }
                    if (!T.some(function(t) { return dome.meets(b, t) })) { T.push(b); root.nameWay["s" + o.name] = k; return ways[k] }
                }
                return null
            })
        }

        // box of a satellite's name on the chart
        function satBox(n) { var o = SkyData.satellites[n], p = satSpots[n]; return o && p ? { x: o.x + p[0], y: o.y + p[1], w: boldFace.advanceWidth(SkyData.label(o.name)), h: boldFace.height } : null }
        // a nebula or cluster has a name only under the pointer: it stands outside the ring, where nothing else is written, and moves no other name
        readonly property var pointedSpot: {
            var o = root.hovered && root.hovered.kind === "dso" ? root.hovered.o : null; if (!o) return null
            var w = leanFace.advanceWidth(SkyData.label(o.name)), h = leanFace.height, T = names.taken.slice()
            if (root.showSat) SkyData.satellites.forEach(function(q, n) { if (q) T.push({ x: q.x - 6, y: q.y - 6, w: 12, h: 12 }); var b = dome.satBox(n); if (b) T.push(b) })
            var ways = [[-w / 2, -h - 17], [18, -h / 2], [-w - 18, -h / 2], [-w / 2, 17], [14, -h - 11], [-w - 14, -h - 11], [-w - 14, 11], [14, 11], [-w / 2, -h - 31], [-w / 2, 31], [30, -h / 2], [-w - 30, -h / 2]], few = 99, best = ways[0]
            ways.forEach(function(v) { var b = { x: o.x + v[0], y: o.y + v[1], w: w, h: h }, c = dome.inside(b) ? T.filter(function(t) { return dome.meets(b, t) }).length : 98; if (c < few) { few = c; best = v } })
            return best
        }
        // names in gold; by day, on the light ground, in light
        readonly property color gilt: Qt.tint(Theme.gold, Qt.alpha(Painted.tones[2], 0.8 * root.day))

        // ── constellation lines ──
        Repeater {
            model: SkyData.lines.length
            Thing {
                now: root.showLines && SkyData.view.lines[index] || null
                Rectangle {
                    readonly property real dx: parent.at ? parent.at.x2 - parent.at.x : 0
                    readonly property real dy: parent.at ? parent.at.y2 - parent.at.y : 0
                    width: Math.sqrt(dx*dx + dy*dy); height: 1; color: Theme.tint(dome.gilt, 0.28)
                    transformOrigin: Item.TopLeft; rotation: Math.atan2(dy, dx) * 180 / Math.PI
                }
            }
        }
        // constellation labels
        Repeater {
            model: SkyData.constellations
            Thing {
                now: SkyData.view.names[index] || null
                Name { spot: dome.names.c[index] || null; text: SkyData.label(modelData.n); color: Theme.tint(dome.gilt, 0.72 + 0.2 * root.day); font.letterSpacing: 1 }
            }
        }

        // ── deep-sky objects (Messier) — type-coded markers ──
        Repeater {
            model: SkyData.dsoCatalog
            Thing {
                now: root.showDso && SkyData.view.dsos[index] || null
                readonly property string type: modelData.type
                readonly property color tint: type === "galaxy" ? Qt.rgba(0.86,0.62,0.88,1) : type === "nebula" ? Qt.rgba(0.45,0.86,0.76,1) : Qt.rgba(0.92,0.80,0.52,1)        // clusters → gold
                readonly property real a: 0.9 - 0.65 * root.day
                // galaxy: long ellipse · nebula: soft rounded square · open cluster: ring · globular: ring with a dense centre
                Rectangle { anchors.centerIn: parent
                    width: parent.type === "galaxy" ? 12 : parent.type === "nebula" ? 8 : 9; height: parent.type === "galaxy" ? 6 : width; radius: parent.type === "nebula" ? 2 : height / 2
                    color: parent.type === "nebula" ? Theme.tint(parent.tint, 0.2) : "transparent"; border.color: parent.tint; border.width: 1; opacity: parent.type === "open" ? parent.a * 0.8 : parent.a }
                Rectangle { visible: parent.type === "globular"; anchors.centerIn: parent; width: 2.5; height: 2.5; radius: 1.25; color: parent.tint; opacity: parent.a }
                // their names only under the pointer: twenty more words made the map unreadable
                Name { spot: root.showLabels && !root.daytime && root.hoverKey === "dso:" + modelData.n ? dome.pointedSpot : null; style: Text.Outline; styleColor: Qt.alpha(Painted.sky[0], 0.9)
                    text: SkyData.label(modelData.n); color: Theme.tint(parent.tint, 0.9); font.italic: true; font.weight: Font.Normal }
            }
        }

        // ── faint anonymous stars (BSC5 fill-ins) — one Canvas, no per-item cost ──
        Canvas {
            id: faintCanvas
            anchors.fill: parent; opacity: 1 - 0.75 * root.day
            onPaint: {
                var ctx = getContext("2d"), F = SkyData.view.faint, was = -9; ctx.reset()
                // the catalogue goes from bright to faint: all of one brightness in one stroke
                for (var i = 0; i < F.length; i++) {
                    var st = F[i], m = Math.round(st[2] * 4) / 4, r = st[2] <= 2.5 ? 1.4 : st[2] <= 3.5 ? 1.0 : 0.7
                    if (m !== was) { if (i) ctx.fill(); was = m; ctx.beginPath(); ctx.fillStyle = Qt.rgba(0.88, 0.92, 1, Math.max(0.16, 0.62 - (m - 2) * 0.16)) }
                    ctx.moveTo(st[0] + r, st[1]); ctx.arc(st[0], st[1], r, 0, 2 * Math.PI)
                }
                if (F.length) ctx.fill()
            }
            Connections { target: SkyData; function onViewChanged() { faintCanvas.requestPaint() } }
        }

        // ── stars ──
        Repeater {
            model: SkyData.catalog
            Thing {
                now: SkyData.view.stars[index] || null
                readonly property real mag: modelData.m
                readonly property real sz: mag<=0.5 ? 5 : mag<=1.5 ? 4 : mag<=2.5 ? 3 : mag<=3.5 ? 2 : 1
                readonly property real a: Math.max(80, 255 - mag*35) / 255 * (1 - 0.75 * root.day)
                // 4-arm spike for bright stars
                Rectangle { visible: parent.mag <= 1.5; anchors.centerIn: dot; width: parent.sz*3.4; height: 1; color: Qt.rgba(0.75,0.86,1, parent.a*0.5) }
                Rectangle { visible: parent.mag <= 1.5; anchors.centerIn: dot; width: 1; height: parent.sz*3.4; color: Qt.rgba(0.75,0.86,1, parent.a*0.5) }
                Rectangle { id: dot; anchors.centerIn: parent; width: parent.sz; height: parent.sz; radius: parent.sz/2; color: Qt.rgba(0.92,0.95,1, parent.a) }
                // only the brightest carry a name (dome.names); all the others are named under the pointer
                Name { spot: dome.names.s[index] || null; text: SkyData.label(modelData.n); color: Qt.rgba(0.75,0.85,1,0.6); font.family: Theme.fontSerif; font.italic: true; font.weight: Font.Normal }
            }
        }

        // ── planets ──
        Repeater {
            model: SkyData.planetDefs
            Thing {
                now: root.showPlanets && SkyData.view.planets[index] || null
                Rectangle { anchors.centerIn: parent; width: modelData.sz*2 + 8; height: width; radius: width/2; color: Theme.tint(modelData.tint, 0.18) }
                Rectangle { anchors.centerIn: parent; width: modelData.sz*2; height: width; radius: modelData.sz; color: modelData.tint }
                Name { spot: dome.names.p[index] || null; text: SkyData.label(modelData.n); color: modelData.tint }
            }
        }

        // ── satellites (simplified Keplerian from fresh TLE — approximate) ──
        Repeater {
            model: SkyData.satTargets
            Thing {
                id: sat
                now: root.showSat && SkyData.satellites[index] || null
                // the way before it (faint dots)
                Repeater {
                    model: 8
                    Rectangle { readonly property var p: sat.at && sat.at.track[index] || null
                        visible: p !== null; x: p ? p.x - sat.at.x - 1 : 0; y: p ? p.y - sat.at.y - 1 : 0; width: 2; height: 2; radius: 1; color: Qt.rgba(0.80,0.85,0.95,0.35) }
                }
                Rectangle { anchors.centerIn: parent; width: 14; height: 14; radius: 7; color: Theme.tint(modelData.tint, 0.18) }
                Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 1; color: modelData.tint; rotation: 45; antialiasing: true }
                Name { spot: dome.satSpots[index] || null; text: SkyData.label(modelData.name); color: modelData.tint }
            }
        }

        // ── moon (real position + phase) ──
        Thing {
            now: root.showMoon && SkyData.view.moon || null
            MoonWidget {
                anchors.centerIn: parent; size: 16
                autoPhase: false; phase: parent.at ? parent.at.phase : 0
                glow: false
            }
            Name { id: moonName; spot: dome.names.moon; text: Config.t("skychart.moon"); color: Theme.moonstone
                readonly property real wide: dome.names.brief ? implicitWidth : Math.max(implicitWidth, moonWords.implicitWidth)
                transform: Translate { x: moonName.lean * (moonName.wide - moonName.implicitWidth) }
                readonly property real lean: at[0] > 0 ? 0 : at[0] < 4 - wide ? 1 : 0.5        // the shorter line stands on the moon's side
                Text { id: moonWords; textFormat: Text.PlainText; y: boldFace.height; x: moonName.lean * (moonName.implicitWidth - implicitWidth)
                    text: moonName.parent.at ? moonName.parent.at.phaseName + " · " + Math.round(moonName.parent.at.alt) + "°" : ""
                    color: Qt.rgba(0.75,0.85,1,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    opacity: dome.names.brief ? 0 : 1; visible: opacity > 0
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 90 } } }
            }
        }

        // ── sun (only if up) ──
        Thing {
            now: SkyData.view.sun.x === undefined ? null : SkyData.view.sun
            Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: Theme.tint(Painted.warm, 0.18) }
            Rectangle { anchors.centerIn: parent; width: 15; height: 15; radius: 7.5; color: Painted.warm }
            Name { spot: dome.names.sun; text: Config.t("skychart.sun"); color: Painted.warm }
        }

        // ── ring round what the pointer is near. It glides from one thing to the next, and goes with it while the sky turns ──
        Shape {
            id: ring; preferredRendererType: Shape.CurveRenderer
            property var at: null
            property string key: ""
            property real fromX: 0
            property real fromY: 0
            property real way: 1
            Connections { target: root; function onHoveredChanged() {
                var h = root.hovered; if (!h) return
                if (h.kind + h.o.name !== ring.key) {
                    slide.stop(); ring.key = h.kind + h.o.name; ring.fromX = ring.x + 13; ring.fromY = ring.y + 13
                    if (Motion.on && ring.opacity > 0.3) { ring.way = 0; slide.start() } else ring.way = 1
                }
                ring.at = h.o
            } }
            NumberAnimation { id: slide; target: ring; property: "way"; to: 1; duration: 140; easing.type: Easing.OutCubic }
            x: at ? fromX + (at.x - fromX) * way - 13 : 0; y: at ? fromY + (at.y - fromY) * way - 13 : 0
            width: 26; height: 26
            opacity: root.hovered ? 1 : 0; visible: opacity > 0
            // it opens towards the name of the thing, else its line runs through the first letter
            readonly property var gap: {
                var h = root.hovered, V = SkyData.view, b = null; if (!h) return [0, 360]
                function box(list, spots, face, less) { var n = list.findIndex(function(o) { return o && o.name === h.o.name }), p = n < 0 ? null : spots[n]; return p ? { x: p[0], y: p[1], w: face.advanceWidth(SkyData.label(h.o.name)), h: face.height - less } : null }
                if (h.kind === "planet") b = box(V.planets, dome.names.p, boldFace, 0)
                else if (h.kind === "star") b = box(V.stars, dome.names.s, starFace, 3)
                else if (h.kind === "sat") { var n = SkyData.satellites.findIndex(function(o) { return o && o.name === h.o.name }), t = n < 0 ? null : dome.satBox(n); b = t && { x: t.x - h.o.x, y: t.y - h.o.y, w: t.w, h: t.h } }
                else if (h.kind === "moon") b = dome.names.moonBox || null
                function arc(boxes) {
                    var free = [], from = 0, most = 0
                    for (var a = 0; a < 720; a += 5) { var c = Math.cos(a * Math.PI / 180), d = Math.sin(a * Math.PI / 180); free.push(!boxes.some(function(b) { return [13, 16.5].some(function(r) { return r * c > b.x - 3 && r * c < b.x + b.w + 3 && r * d > b.y - 1 && r * d < b.y + b.h + 1 }) })) }
                    if (free.indexOf(false) < 0) return [0, 360]
                    for (var i = 0, run = 0; i < free.length; i++) { run = free[i] ? run + 1 : 0; if (run > most) { most = run; from = i - run + 1 } }
                    return [from * 5, (most - 1) * 5]
                }
                // the other words too, as long as enough of the ring is left
                var words = dome.names.taken.filter(function(t) { return t.w > t.h }).map(function(t) { return { x: t.x - h.o.x, y: t.y - h.o.y, w: t.w, h: t.h } }), g = arc(b ? words.concat([b]) : words)
                return g[1] >= 170 ? g : arc(b ? [b] : [])
            }
            ShapePath { strokeColor: Theme.gold; strokeWidth: 1.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 13; centerY: 13; radiusX: 12.25; radiusY: 12.25; startAngle: ring.gap[0]; sweepAngle: ring.gap[1] } }
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 110 } }
            property real br: 1
            SequentialAnimation on br { running: root.hovered !== null && Motion.on; loops: Animation.Infinite
                NumberAnimation { to: 1.25; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 700; easing.type: Easing.InOutSine } }
            scale: br
        }

        // ── search target: pulsing gold ring (up) or a mark at the horizon where it stands or will rise (below) ──
        Thing {
            id: foundRing
            now: root.foundUp ? root.foundAt : null
            property real entry: 1   // scale-in when a fresh target locks on
            Connections { target: root; function onFoundKeyChanged() { if (root.found && Motion.on) ringEntry.restart() } }
            NumberAnimation { id: ringEntry; target: foundRing; property: "entry"; from: 0.45; to: 1; duration: Motion.pace(240); easing.type: Easing.OutCubic }
            Rectangle {
                anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: "transparent"
                border.color: Theme.gold; border.width: 1.5
                property real br: 1
                SequentialAnimation on br { running: root.foundUp && Motion.on; loops: Animation.Infinite
                    NumberAnimation { to: 1.3; duration: 800; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 800; easing.type: Easing.InOutSine } }
                scale: br * foundRing.entry
            }
        }
        Thing {
            now: {
                if (!root.foundAt || root.foundUp) return null
                var az = (root.foundRise || root.foundAt).az * Math.PI / 180, r = SkyData.domeR - 9      // on the glass: further out stand the letters
                return { x: 260 + r * Math.sin(az), y: 260 - r * Math.cos(az) }
            }
            Rectangle {
                anchors.centerIn: parent; width: 7; height: 7; rotation: 45
                color: Theme.gold; antialiasing: true
                SequentialAnimation on opacity { running: root.found !== null && !root.foundUp && Motion.on; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 800; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0;  duration: 800; easing.type: Easing.InOutSine } }
            }
        }

        // hover detection — nearest object within threshold. While the menu closes nothing on it changes any more
        MouseArea {
            id: domeHover
            anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.NoButton
            // the sky turns under a resting pointer too
            Connections { target: SkyData; enabled: root.hovered !== null && domeHover.containsMouse
                function onViewChanged() { domeHover.pick(domeHover.mouseX, domeHover.mouseY) }
                function onSatellitesChanged() { domeHover.pick(domeHover.mouseX, domeHover.mouseY) } }
            onPositionChanged: function(e) { pick(e.x, e.y) }
            function pick(x, y) {
                if (closeAnim.running) return
                var best = null, bd = 16*16, V = SkyData.view
                function near(list, kind) { list.forEach(function(o) { if (!o || o.x === undefined) return; var dd = (x - o.x) * (x - o.x) + (y - o.y) * (y - o.y); if (dd < bd) { bd = dd; best = { kind: kind, o: o } } }) }
                near(V.stars, "star")
                if (root.showDso) near(V.dsos, "dso")
                if (root.showSat) near(SkyData.satellites, "sat")
                if (root.showPlanets) near(V.planets, "planet")
                if (root.showMoon) near([V.moon], "moon")
                near([V.sun], "sun")
                root.hovered = best
            }
            onExited: if (!closeAnim.running) root.hovered = null
        }

        // ── the zenith: a small cross and its word. The word gives way like every name, both go when a body stands there ──
        Thing {
            now: dome.names.zenith === null || root.showSat && SkyData.satellites.some(function(s) { return s && Math.abs(s.x - 260) < 13 && Math.abs(s.y - 260) < 13 }) ? null : ({ x: 260, y: 260 })
            Rectangle { x: -4.5; y: -0.5; width: 9; height: 1; color: zenith.color }
            Rectangle { x: -0.5; y: -4.5; width: 1; height: 9; color: zenith.color }
            Name { id: zenith; spot: dome.names.zenith || null; text: Config.t("skychart.zenith"); color: Theme.tint(dome.gilt, 0.6 + 0.2 * root.day); font.letterSpacing: 2 }
        }

        // ── card: what the pointer is near, else what was searched. Its head stays where it is, however much there is to say;
        // it stands beside the clock, above the name of the neighbour menu ──
        Column {
            id: card
            readonly property var now: root.hovered ? root.tell(root.hovered.kind, root.hovered.o) : root.found ? root.tellFound() : null
            property var at: null
            onNowChanged: if (now) at = now
            readonly property real full: cardHead.height + 1 + 4 * 14 + 1
            x: -230; y: 222 - full; width: 190; spacing: 1
            opacity: now ? 1 : 0; visible: opacity > 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
            // it rises in when a searched thing is found
            transform: Translate { id: cardTr }
            Connections { target: root; function onFoundKeyChanged() { if (root.found && Motion.on) cardIn.restart() } }
            NumberAnimation { id: cardIn; target: cardTr; property: "y"; from: 8; to: 0; duration: Motion.pace(220); easing.type: Easing.OutCubic }
            Text { id: cardHead; textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: card.at ? card.at.title : " "; color: card.at && card.at.sought ? Theme.gold : Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(17); font.weight: Theme.serifTitleWeight
                SoftShade { block: card } }
            Rectangle { width: 120; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.25) }
            Repeater {
                model: 4
                Item { width: 168; height: 13; anchors.horizontalCenter: parent.horizontalCenter; visible: row !== null
                    readonly property var row: card.at && card.at.rows[index] || null
                    Text { textFormat: Text.PlainText; anchors.left: parent.left; text: parent.row ? parent.row[0] : ""; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
                    Text { textFormat: Text.PlainText; x: parent.row && parent.row[0] ? parent.width - width : (parent.width - width) / 2
                        text: parent.row ? parent.row[1] : ""; color: Theme.moonstone; font.family: parent.row && parent.row[0] ? Theme.fontMono : Theme.fontSans; font.pixelSize: Theme.textXS; font.features: ({ "tnum": 1 }) }
                }
            }
        }
    }

    // ── search pill — top-right of the dome ──
    Column {
        x: parent.width/2 + 260 + (crown.lake ? 64 : 36) + 20 * (1 - root.rightP)
        y: parent.height/2 - 285
        spacing: 4; opacity: root.prog * root.rightP
        Rectangle {
            width: 210; height: 30; radius: 15
            color: Theme.tint(Theme.indigo, 0.92)
            border.color: root.searchOpen ? Theme.gold : Theme.tint(Theme.gold, 0.4); border.width: 1
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; color: Theme.gold; font.pixelSize: 15 }
            TextInput {
                id: searchField
                anchors { left: parent.left; leftMargin: 32; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                clip: true
                onTextChanged: { root.suggested = 0; root.suggestions = text.length > 0 ? SkyData.search(text) : [] }
                onActiveFocusChanged: if (activeFocus) root.searchOpen = true
                Keys.onPressed: function(e) {
                    if (e.key === Qt.Key_Escape) { text.length > 0 ? text = "" : root.closeSearch(); e.accepted = true }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.suggestions.length > 0) root.pickResult(root.suggestions[root.suggested]); e.accepted = true }
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) { root.suggested = Math.max(0, Math.min(root.suggestions.length - 1, root.suggested + (e.key === Qt.Key_Down ? 1 : -1))); e.accepted = true }
                }
                Text { visible: !parent.text && !parent.activeFocus; text: Config.t("skychart.search_placeholder")
                    color: Theme.tint(Theme.cyan, 0.45); font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
            }
            MouseArea { anchors.fill: parent; visible: !searchField.activeFocus; cursorShape: Qt.PointingHandCursor; onClicked: root.openSearch() }
        }
        // five lasting rows: typing changes their words, it does not build them anew
        Item {
            width: 210; height: 30 * root.suggestions.length
            Repeater {
                model: 5
                Rectangle {
                    readonly property var now: root.suggestions[index] || null
                    property var e: ({ disp: "", kind: "star" })
                    onNowChanged: if (now) e = now
                    y: index * 30; width: 210; height: 26; radius: 9
                    opacity: now ? 1 : 0; visible: opacity > 0
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 110 } }
                    color: Theme.tint(Theme.indigo, 0.92)      // always a dark ground: the blossoms hang behind it
                    border.color: Theme.tint(Theme.gold, sugH.hovered ? 0.6 : 0.22); border.width: 1
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 110 } }
                    HoverHandler { id: sugH }
                    Text { textFormat: Text.PlainText; x: 12; anchors.verticalCenter: parent.verticalCenter; text: parent.e.disp
                        color: index === root.suggested ? Theme.gold : Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
                    Text { textFormat: Text.PlainText; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: Config.t("skychart.search_kind_" + parent.e.kind)
                        color: Theme.tint(Theme.cyan, 0.6); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 1 }
                    MouseArea { anchors.fill: parent; enabled: parent.now !== null; cursorShape: Qt.PointingHandCursor; onClicked: root.pickResult(parent.now) }
                }
            }
            // the light on the one that Return takes
            Rectangle {
                y: root.suggested * 30; width: 210; height: 26; radius: 9
                color: Theme.tint(Theme.gold, 0.14); border.color: Theme.tint(Theme.gold, 0.6); border.width: 1
                opacity: root.suggestions.length ? 1 : 0; visible: opacity > 0
                Behavior on y { enabled: Motion.on && root.suggested > 0; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 110 } }
            }
        }
        Text {
            opacity: root.searchOpen && searchField.text.length > 0 && root.suggestions.length === 0 ? 1 : 0; visible: opacity > 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 110 } }
            x: 12; text: Config.t("skychart.search_none")
            color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.italic: true
            SoftShade { visible: crown.lake }
        }
    }

    // ── conditions panel — beside the dome (it used to sit ON the horizon ring,
    // fighting the light-pollution glow for legibility) ──
    Column {
        id: night
        x: parent.width/2 - 260 - (crown.lake ? 270 : 230) - 20 * (1 - root.leftP)
        y: parent.height/2 + 140
        width: 210
        spacing: 2; opacity: root.prog * root.leftP * on; visible: on > 0
        property real on: root.daytime ? 0 : 1
        Behavior on on { enabled: Motion.on; NumberAnimation { duration: Theme.durMed } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("skychart.night_conditions"); color: Theme.tint(Theme.gold, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2; font.weight: Font.Bold; SoftShade { block: night } }
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: (root.following && WeatherData.live ? WeatherData.decode(WeatherData.code).cond + " · " : "") + Config.t("skychart.bortle") + Config.skychartBortle; color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter
            text: { var b = root.bestTarget(); return b ? Config.t("skychart.photo_target") + SkyData.label(b.name) + " · " + Math.round(b.alt) + Config.t("skychart.photo_at") + root.azName(b.az) : "" }
            color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
    }

    // ── time slider (00h → 24h) — a real track now, hard to miss ──
    Item {
        id: slider
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + (crown.lake ? 330 : 285); width: 480; height: 30; opacity: root.prog * root.part(0.56, 0.72)
        property real frac: { var t = SkyData.observerTime; return (t.getHours()*3600 + t.getMinutes()*60 + t.getSeconds())/86400 }
        Behavior on frac { enabled: SkyData.turns && !track.drags; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }      // under the hand it does not lag
        SoftShade { height: 44; strength: 0.5 }
        // track
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Theme.tint(Theme.indigo, 0.9); border.color: Theme.tint(Theme.cyan, 0.35); border.width: 1 }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: slider.frac * parent.width; height: 6; radius: 3; color: Theme.tint(Theme.cyan, 0.30) }
        // TEMPS RÉEL reset chip — returns the dome to "now" and resumes following
        Rectangle {
            anchors { left: parent.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
            width: rtT.implicitWidth + 16; height: 22; radius: 8
            color: root.following ? Theme.tint(Theme.aurora, 0.16) : (rtH.hovered ? Theme.tint(Theme.gold, 0.18) : "transparent")
            border.color: root.following ? Theme.aurora : Theme.gold; border.width: 1
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
            Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
            HoverHandler { id: rtH }
            Text { id: rtT; anchors.centerIn: parent; text: Config.t("skychart.live"); color: root.following ? Theme.aurora : Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetNow() }
        }
        // hour ticks 0/6/12/18/24
        Repeater {
            model: [0,6,12,18,24]
            Item { x: modelData/24 * slider.width; anchors.verticalCenter: parent.verticalCenter
                Rectangle { x:-0.5; y:-4; width:1; height:8; color: Theme.tint(Theme.cyan, 0.35) }
                Text { textFormat: Text.PlainText; text: Config.hour(modelData); color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS; x:-width/2; y: 7 }
            }
        }
        // current-time marker
        Rectangle { x: slider.frac*slider.width - 1; y: -6; width: 2; height: 22; color: Theme.gold }
        Rectangle { x: slider.frac*slider.width - 5; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: Theme.gold; border.color: Theme.moonstone; border.width: 1 }
        Text { textFormat: Text.PlainText; x: Math.max(0, Math.min(slider.width-width, slider.frac*slider.width - width/2)); y: -20
            text: Config.hm(SkyData.observerTime); color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.features: ({ "tnum": 1 }) }
        MouseArea { id: track; anchors.fill: parent; anchors.margins: -8
            property bool drags: false
            function at(x) { root.setTimeOfDay(Math.max(0, Math.min(1, (x - 8) / slider.width))) }      // the area reaches 8 px past the track
            onPressed: function(e) { drags = false; at(e.x) }
            onPositionChanged: function(e) { if (pressed) { drags = true; at(e.x) } }
            onReleased: drags = false
            property int rolled: 0
            onWheel: function(e) { rolled += e.angleDelta.y; var n = Math.trunc(rolled / 120); rolled -= n * 120; if (n) root.shiftMinutes(15 * n) }
        }
    }

    // ── footer ──
    HintLine {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + (crown.lake ? 374 : 330); opacity: root.prog * root.part(0.70, 0.84) * veil.clear(180) * root.footP
        text: Config.t(root.footSearch ? "skychart.footer_search" : "skychart.footer")
    }
    } }  // scaleWrap, veil
}
