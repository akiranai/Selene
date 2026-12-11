import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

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
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:skychart"

    IpcHandler {
        target: "skychart"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
    }
    GlobalShortcut { name: "skychartToggle"; onPressed: root.toggle() }

    Connections {
        target: ModalState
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
    property var hovered: null             // {kind,name,...,x,y} or null
    property var found: null               // search result {kind,name,disp,loc:{alt,az,x,y,up,rise}} or null
    property bool searchOpen: false
    property var suggestions: []

    function pickResult(e) {
        found = { kind: e.kind, name: e.name, disp: e.disp, loc: SkyData.locate(e.kind, e.name) }
        suggestions = []
        searchField.text = ""
        searchOpen = false
        keySink.forceActiveFocus()
    }
    function closeSearch() { searchOpen = false; suggestions = []; searchField.text = ""; keySink.forceActiveFocus() }
    function openSearch()  { searchOpen = true; searchField.forceActiveFocus() }
    // re-resolve on every recompute so time-scrubbing tracks the target
    Connections {
        target: SkyData
        function onStarsChanged() {
            if (root.found) root.found = { kind: root.found.kind, name: root.found.name, disp: root.found.disp, loc: SkyData.locate(root.found.kind, root.found.name) }
        }
    }

    // keep SkyData's fast satellite tick alive only while the layer is visible
    Binding { target: SkyData; property: "satActive"; value: root.visible && root.showSat }

    function open()   { closeAnim.stop(); eclipseGlow = 0; following = true; SkyData.observerTime = new Date(); SkyData.fetchTLE(); ModalState.requestOpen("skychart"); visible = true; anim.restart(); keySink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; anim.stop(); found = null; closeSearch(); ModalState.released("skychart"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    // live tick (only while following)
    Timer { interval: 20000; running: root.visible && root.following; repeat: true; onTriggered: SkyData.observerTime = new Date() }

    function shiftMinutes(n) { var t = new Date(SkyData.observerTime); t.setMinutes(t.getMinutes()+n); SkyData.observerTime = t; following = false }
    function shiftDays(n)    { var t = new Date(SkyData.observerTime); t.setDate(t.getDate()+n);       SkyData.observerTime = t; following = false }
    function resetNow()      { following = true; SkyData.observerTime = new Date() }
    function setTimeOfDay(frac) {
        var t = new Date(SkyData.observerTime); t.setHours(0,0,0,0)
        t.setSeconds(Math.round(frac*86400)); SkyData.observerTime = t; following = false
    }

    property real prog: 0
    NumberAnimation { id: anim; target: root; property: "prog"; from: 0; to: 1; duration: Motion.summonDur; easing.type: Easing.OutCubic }
    property real eclipseGlow: 0   // gold rim flash while the dome collapses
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

    readonly property var monthsFr: [Config.t("skychart.month_jan"),Config.t("skychart.month_feb"),Config.t("skychart.month_mar"),Config.t("skychart.month_apr"),Config.t("skychart.month_may"),Config.t("skychart.month_jun"),Config.t("skychart.month_jul"),Config.t("skychart.month_aug"),Config.t("skychart.month_sep"),Config.t("skychart.month_oct"),Config.t("skychart.month_nov"),Config.t("skychart.month_dec")]
    function fmtDate(t) { return t.getDate() + " " + monthsFr[t.getMonth()] + " " + t.getFullYear() }
    function fmtTime(t) { return ("0"+t.getHours()).slice(-2) + ":" + ("0"+t.getMinutes()).slice(-2) }
    property bool daytime: SkyData.sunAltitude > -6

    // azimuth → compass name
    function azName(az) {
        var dirs = [Config.t("skychart.dir_n"),Config.t("skychart.dir_ne"),Config.t("skychart.dir_e"),Config.t("skychart.dir_se"),Config.t("skychart.dir_s"),Config.t("skychart.dir_so"),Config.t("skychart.dir_o"),Config.t("skychart.dir_no")]
        return dirs[Math.round(az/45) % 8]
    }
    function dsoTypeFr(t) {
        return t === "galaxy" ? Config.t("skychart.dso_galaxy") : t === "nebula" ? Config.t("skychart.dso_nebula")
             : t === "open" ? Config.t("skychart.dso_open") : t === "globular" ? Config.t("skychart.dso_globular") : Config.t("skychart.dso_object")
    }
    function bestTarget() {
        var best = null
        if (SkyData.planets) for (var i=0;i<SkyData.planets.length;i++) { var p = SkyData.planets[i]; if (!best || p.alt > best.alt) best = p }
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
            else if (e.key === Qt.Key_C)     { root.showLines   = !root.showLines;   e.accepted = true }
            else if (e.key === Qt.Key_L)     { root.showLabels  = !root.showLabels;  e.accepted = true }
            else if (e.key === Qt.Key_P)     { root.showPlanets = !root.showPlanets; e.accepted = true }
            else if (e.key === Qt.Key_M)     { root.showMoon    = !root.showMoon;    e.accepted = true }
            else if (e.key === Qt.Key_D)     { root.showDso     = !root.showDso;     e.accepted = true }
            else if (e.key === Qt.Key_B)     { root.showBounds  = !root.showBounds;  e.accepted = true }
            else if (e.key === Qt.Key_A)     { root.showSat     = !root.showSat;     e.accepted = true }
            else if (e.key === Qt.Key_T)     { root.resetNow(); e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("skychart")

    // ── title ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 345; spacing: 2; opacity: root.prog
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("skychart.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 22; font.weight: Theme.serifTitleWeight }
        Text { anchors.horizontalCenter: parent.horizontalCenter
            text: (Config.weatherPlace + " · " + Math.abs(SkyData.lat).toFixed(2) + "°" + (SkyData.lat>=0?"N":"S") + " · " + root.fmtTime(SkyData.observerTime)).toUpperCase()
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2 }
    }
    // live indicator
    Row {
        x: parent.width/2 + 175; y: parent.height/2 - 337; spacing: 5; opacity: root.prog * (root.following ? 1 : 0.35)
        Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: Theme.aurora
            SequentialAnimation on opacity { running: root.visible && root.following; loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 900 } NumberAnimation { to: 1; duration: 900 } } }
        Text { text: Config.t("skychart.live"); color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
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
        scale: (0.94 + root.prog*0.06) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
        opacity: root.prog
        // pointer-depth parallax — the dome drifts a touch opposite the cursor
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
                angle: CarouselManager.tiltFor("skychart")
            }
        ]

        // dome background — radial gradient (lighter zenith → darker horizon), painted once
        Canvas {
            id: domeCanvas
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                var g = ctx.createRadialGradient(260,260,10, 260,260,252)
                if (root.daytime) {
                    g.addColorStop(0, "#3a6ea5"); g.addColorStop(1, "#1c3a63")
                } else {
                    g.addColorStop(0, "#101a3e"); g.addColorStop(0.7, "#0a1230"); g.addColorStop(1, "#070d22")
                }
                ctx.fillStyle = g; ctx.beginPath(); ctx.arc(260,260,252,0,2*Math.PI); ctx.fill()
            }
            Component.onCompleted: requestPaint()
            // day↔night repaint rides a brief dip so the gradient swap reads as dusk/dawn
            Connections { target: root; function onDaytimeChanged() { domeCanvas.requestPaint(); if (Motion.on && root.visible) domeDip.restart() } }
            SequentialAnimation { id: domeDip
                NumberAnimation { target: domeCanvas; property: "opacity"; to: 0.5; duration: 220 }
                NumberAnimation { target: domeCanvas; property: "opacity"; to: 1; duration: 480; easing.type: Easing.OutCubic }
            }
        }

        // light-pollution horizon glow — warm sodium dome brightening toward the rim,
        // intensity scaled by the local Bortle class (1 = pristine/invisible, 9 = inner-city).
        Canvas {
            id: lpCanvas
            anchors.fill: parent
            visible: !root.daytime
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                var b = Math.max(1, Math.min(9, Config.skychartBortle))
                var strength = (b - 1) / 8                 // 0..1
                if (strength <= 0) return
                var g = ctx.createRadialGradient(260, 260, 100, 260, 260, 252)   // ~45° alt → horizon
                g.addColorStop(0, "rgba(242,140,51,0)")
                g.addColorStop(1, "rgba(242,140,51," + (0.34 * strength).toFixed(3) + ")")
                ctx.fillStyle = g
                ctx.beginPath(); ctx.arc(260, 260, 252, 0, 2*Math.PI); ctx.fill()
            }
            Component.onCompleted: requestPaint()
            Connections { target: root;   function onDaytimeChanged() { lpCanvas.requestPaint() } }
            Connections { target: Config; function onSkychartBortleChanged() { lpCanvas.requestPaint() } }
        }

        // altitude guide circles (30°, 60°) + gold horizon rim
        Repeater {
            model: [ {alt:30}, {alt:60} ]
            Rectangle { anchors.centerIn: parent
                width: 2*SkyData.domeR*(1-modelData.alt/90); height: width; radius: width/2
                color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.13); border.width: 1 }
        }
        Rectangle { anchors.centerIn: parent; width: 2*SkyData.domeR; height: width; radius: SkyData.domeR
            color: "transparent"; border.color: Theme.tint(Theme.gold, 0.7); border.width: 1 }

        // cardinal directions (static — horizon-fixed view, N always at top)
        Repeater {
            model: [ {t:Config.t("skychart.dir_n"),az:0,big:true}, {t:Config.t("skychart.dir_e"),az:90,big:true}, {t:Config.t("skychart.dir_s"),az:180,big:true}, {t:Config.t("skychart.dir_o"),az:270,big:true},
                     {t:Config.t("skychart.dir_ne"),az:45}, {t:Config.t("skychart.dir_se"),az:135}, {t:Config.t("skychart.dir_so"),az:225}, {t:Config.t("skychart.dir_no"),az:315} ]
            Text {
                property real rr: SkyData.domeR + (modelData.big ? 16 : 13)
                x: 260 + rr*Math.sin(modelData.az*Math.PI/180) - width/2
                y: 260 - rr*Math.cos(modelData.az*Math.PI/180) - height/2
                text: modelData.t
                color: modelData.big ? Theme.gold : Theme.tint(Theme.cyan, 0.75)
                font.family: modelData.big ? Theme.fontSerif : Theme.fontSans
                font.pixelSize: modelData.big ? 15 : 9; font.weight: modelData.big ? Theme.serifTitleWeight : Font.Bold
            }
        }

        // ── IAU constellation boundaries (dashed, cool tint — distinct from the gold stick figures) ──
        Canvas {
            id: boundCanvas
            anchors.fill: parent
            visible: root.showBounds
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                if (!root.showBounds) return
                ctx.setLineDash([3, 4]); ctx.lineWidth = 1
                ctx.strokeStyle = "rgba(120,180,220,0.42)"
                var L = SkyData.boundLines
                for (var i=0;i<L.length;i++) { ctx.beginPath(); ctx.moveTo(L[i].x1, L[i].y1); ctx.lineTo(L[i].x2, L[i].y2); ctx.stroke() }
            }
            Connections { target: SkyData; function onBoundLinesChanged() { boundCanvas.requestPaint() } }
            Connections { target: root;    function onShowBoundsChanged() { boundCanvas.requestPaint() } }
            Component.onCompleted: requestPaint()
        }

        // ── constellation lines ──
        Repeater {
            model: root.showLines ? SkyData.conLines : []
            Rectangle {
                property real dx: modelData.x2 - modelData.x1
                property real dy: modelData.y2 - modelData.y1
                x: modelData.x1; y: modelData.y1
                width: Math.sqrt(dx*dx + dy*dy); height: 1
                color: Theme.tint(Theme.gold, 0.28)
                transform: Rotation { origin.x: 0; origin.y: 0; angle: Math.atan2(dy, dx)*180/Math.PI }
            }
        }
        // constellation labels
        Repeater {
            model: root.showLabels ? SkyData.conLabels : []
            Text {
                x: modelData.x - width/2; y: modelData.y + 8
                text: SkyData.label(modelData.name); color: Theme.tint(Theme.gold, 0.72)
                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1
            }
        }

        // ── deep-sky objects (Messier) — type-coded markers ──
        Repeater {
            model: root.showDso ? SkyData.dsos : []
            Item {
                x: modelData.x; y: modelData.y
                property color tint: modelData.type === "galaxy" ? Qt.rgba(0.86,0.62,0.88,1)
                    : modelData.type === "nebula" ? Qt.rgba(0.45,0.86,0.76,1)
                    : Qt.rgba(0.92,0.80,0.52,1)        // clusters → gold
                property real a: root.daytime ? 0.25 : 0.9
                Behavior on a { enabled: Motion.on; NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
                // galaxy: elongated ellipse outline
                Rectangle { visible: modelData.type === "galaxy"; anchors.centerIn: parent
                    width: 12; height: 6; radius: 3; color: "transparent"; border.color: parent.tint; border.width: 1; opacity: parent.a }
                // nebula: soft rounded square
                Rectangle { visible: modelData.type === "nebula"; anchors.centerIn: parent
                    width: 8; height: 8; radius: 2; color: Qt.rgba(parent.tint.r,parent.tint.g,parent.tint.b,0.22*parent.a); border.color: parent.tint; border.width: 1; opacity: parent.a }
                // open cluster: open ring
                Rectangle { visible: modelData.type === "open"; anchors.centerIn: parent
                    width: 9; height: 9; radius: 4.5; color: "transparent"; border.color: parent.tint; border.width: 1; opacity: parent.a*0.8 }
                // globular: ring + dense centre dot
                Rectangle { visible: modelData.type === "globular"; anchors.centerIn: parent
                    width: 9; height: 9; radius: 4.5; color: "transparent"; border.color: parent.tint; border.width: 1; opacity: parent.a }
                Rectangle { visible: modelData.type === "globular"; anchors.centerIn: parent
                    width: 2.5; height: 2.5; radius: 1.25; color: parent.tint; opacity: parent.a }
                // DSO names only on hover — ~20 always-on italic labels were the main
                // source of clutter; the ID card still names whatever the cursor touches
                Text { visible: root.showLabels && !root.daytime && root.hovered && root.hovered.o === modelData
                    text: SkyData.label(modelData.name)
                    color: Qt.rgba(parent.tint.r,parent.tint.g,parent.tint.b,0.9); font.family: Theme.fontSans; font.italic: true; font.pixelSize: Theme.textXS
                    x: 8; y: -height/2 }
            }
        }

        // ── faint anonymous stars (BSC5 fill-ins) — one Canvas, no per-item cost ──
        Canvas {
            id: faintCanvas
            anchors.fill: parent
            visible: Config.skychartFaintStars
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                var F = SkyData.starsFaint
                var dim = root.daytime ? 0.25 : 1
                for (var i = 0; i < F.length; i++) {
                    var st = F[i]
                    var a = Math.max(0.16, 0.62 - (st.mag - 2) * 0.16) * dim
                    var r = st.mag <= 2.5 ? 1.4 : st.mag <= 3.5 ? 1.0 : 0.7
                    ctx.fillStyle = "rgba(225,235,255," + a.toFixed(3) + ")"
                    ctx.beginPath(); ctx.arc(st.x, st.y, r, 0, 2 * Math.PI); ctx.fill()
                }
            }
            Connections { target: SkyData; function onStarsFaintChanged() { faintCanvas.requestPaint() } }
            Connections { target: root;    function onDaytimeChanged()    { faintCanvas.requestPaint() } }
            Component.onCompleted: requestPaint()
        }

        // ── stars ──
        Repeater {
            model: SkyData.stars
            Item {
                property real mag: modelData.mag
                property real sz: mag<=0.5 ? 5 : mag<=1.5 ? 4 : mag<=2.5 ? 3 : mag<=3.5 ? 2 : 1
                property bool spike: mag <= 1.5
                // only the brightest stars carry a permanent name — declutters the zenith;
                // everything else is identified by the hover ID card
                property bool labeled: root.showLabels && mag <= 1.8 && !root.daytime
                property real a: Math.max(80, 255 - mag*35) / 255 * (root.daytime ? 0.25 : 1)
                x: modelData.x; y: modelData.y
                // 4-arm spike for bright stars
                Rectangle { visible: parent.spike; anchors.centerIn: dot; width: parent.sz*3.4; height: 1; color: Qt.rgba(0.75,0.86,1, parent.a*0.5) }
                Rectangle { visible: parent.spike; anchors.centerIn: dot; width: 1; height: parent.sz*3.4; color: Qt.rgba(0.75,0.86,1, parent.a*0.5) }
                Rectangle { id: dot; anchors.centerIn: parent; width: parent.sz; height: parent.sz; radius: parent.sz/2; color: Qt.rgba(0.92,0.95,1, parent.a) }
                Text { visible: parent.labeled; text: SkyData.label(modelData.name); color: Qt.rgba(0.75,0.85,1,0.6)
                    font.family: Theme.fontSerif; font.italic: true; font.pixelSize: Theme.textXS
                    x: parent.sz/2 + 3; y: -height/2 }
            }
        }

        // ── planets ──
        Repeater {
            model: root.showPlanets ? SkyData.planets : []
            Item {
                x: modelData.x; y: modelData.y
                Rectangle { anchors.centerIn: parent; width: modelData.sz*2 + 8; height: width; radius: width/2
                    color: Qt.rgba(modelData.tint.r, modelData.tint.g, modelData.tint.b, 0.18) }
                Rectangle { anchors.centerIn: parent; width: modelData.sz*2; height: width; radius: modelData.sz; color: modelData.tint }
                Text { text: SkyData.label(modelData.name); color: modelData.tint
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                    x: modelData.sz + 4; y: -height/2 }
            }
        }

        // ── satellites (simplified Keplerian from fresh TLE — approximate) ──
        Repeater {
            model: root.showSat ? SkyData.satellites : []
            Item {
                // forward heading track (faint dots)
                Repeater {
                    model: modelData.track
                    Rectangle { x: modelData.x - 1; y: modelData.y - 1; width: 2; height: 2; radius: 1
                        color: Qt.rgba(0.80,0.85,0.95,0.35) }
                }
                Rectangle { x: modelData.x - 7; y: modelData.y - 7; width: 14; height: 14; radius: 7
                    color: Qt.rgba(modelData.tint.r, modelData.tint.g, modelData.tint.b, 0.18) }
                Rectangle { x: modelData.x - 3; y: modelData.y - 3; width: 6; height: 6; radius: 1
                    color: modelData.tint; rotation: 45; antialiasing: true }
                Text { text: SkyData.label(modelData.name); color: modelData.tint
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                    x: modelData.x + 7; y: modelData.y - height/2 }
            }
        }

        // ── moon (real position + phase) ──
        Item {
            visible: root.showMoon && SkyData.moonState && SkyData.moonState.vis
            property var m: SkyData.moonState
            property real ph: m ? m.phase : 0
            property real sz: 8
            x: m ? m.x : 0; y: m ? m.y : 0
            MoonWidget {
                anchors.centerIn: parent; size: parent.sz*2
                autoPhase: false; phase: parent.ph
                glow: false; sparkle: false
            }
            Text { text: Config.t("skychart.moon"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                x: parent.sz + 5; y: -height - 1 }
            Text { text: (parent.m ? parent.m.phaseName : "") + " · " + Math.round(parent.m ? parent.m.alt : 0) + "°"
                color: Qt.rgba(0.75,0.85,1,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                x: parent.sz + 5; y: 1 }
        }

        // ── sun (only if up) ──
        Item {
            visible: SkyData.sunState && SkyData.sunState.vis
            x: SkyData.sunState ? SkyData.sunState.x : 0; y: SkyData.sunState ? SkyData.sunState.y : 0
            Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: Qt.rgba(1,0.86,0.4,0.18) }
            Rectangle { anchors.centerIn: parent; width: 15; height: 15; radius: 7.5; color: "#ffd86a" }
            Text { text: Config.t("skychart.sun"); color: "#ffd86a"; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; x: 12; y: -height/2 }
        }

        // ── identification glow on the hovered object ──
        Rectangle {
            visible: root.hovered !== null
            x: (root.hovered ? root.hovered.x : 0) - width/2
            y: (root.hovered ? root.hovered.y : 0) - height/2
            width: 26; height: 26; radius: 13; color: "transparent"
            border.color: Theme.gold; border.width: 1.5
            property real br: 1
            SequentialAnimation on br { running: root.hovered !== null; loops: Animation.Infinite
                NumberAnimation { to: 1.25; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 700; easing.type: Easing.InOutSine } }
            scale: br
        }

        // ── search target: pulsing gold ring (up) or rim chevron toward its azimuth (below) ──
        Rectangle {
            id: foundRing
            visible: root.found !== null && root.found.loc && root.found.loc.up
            x: (root.found && root.found.loc ? root.found.loc.x : 0) - width/2
            y: (root.found && root.found.loc ? root.found.loc.y : 0) - height/2
            width: 34; height: 34; radius: 17; color: "transparent"
            border.color: Theme.gold; border.width: 1.5
            property real br: 1
            property real entry: 1   // scale-in when a fresh target locks on
            Connections { target: root; function onFoundChanged() { if (root.found && Motion.on) ringEntry.restart() } }
            ParallelAnimation { id: ringEntry
                NumberAnimation { target: foundRing; property: "entry"; from: 0.45; to: 1; duration: 240; easing.type: Easing.OutBack }
                NumberAnimation { target: foundRing; property: "opacity"; from: 0; to: 1; duration: 160 }
            }
            SequentialAnimation on br { running: root.found !== null; loops: Animation.Infinite
                NumberAnimation { to: 1.3; duration: 800; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 800; easing.type: Easing.InOutSine } }
            scale: br * entry
        }
        Item {
            visible: root.found !== null && root.found.loc && !root.found.loc.up
            property real az: root.found && root.found.loc ? (root.found.loc.rise && root.found.loc.riseAz !== undefined ? root.found.loc.riseAz : root.found.loc.az) : 0
            x: 260 + (SkyData.domeR + 9) * Math.sin(az * Math.PI / 180)
            y: 260 - (SkyData.domeR + 9) * Math.cos(az * Math.PI / 180)
            rotation: az + 180                              // diamond's "point" aims at the rim
            Rectangle {
                anchors.centerIn: parent; width: 7; height: 7; rotation: 45
                color: Theme.gold; antialiasing: true
                SequentialAnimation on opacity { running: root.found !== null; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 800; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0;  duration: 800; easing.type: Easing.InOutSine } }
            }
        }

        // hover detection — nearest object within threshold
        MouseArea {
            anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onPositionChanged: function(e) {
                var best = null, bd = 16*16
                function consider(o, kind) {
                    var dx = e.x - o.x, dy = e.y - o.y, dd = dx*dx + dy*dy
                    if (dd < bd) { bd = dd; best = { kind:kind, x:o.x, y:o.y, o:o } }
                }
                var ss = SkyData.stars
                for (var i=0;i<ss.length;i++) consider(ss[i], "star")
                if (root.showDso) { var ds = SkyData.dsos; for (var di=0;di<ds.length;di++) consider(ds[di], "dso") }
                if (root.showSat) { var sa = SkyData.satellites; for (var si=0;si<sa.length;si++) consider(sa[si], "sat") }
                if (root.showPlanets) { var pp = SkyData.planets; for (var j=0;j<pp.length;j++) consider(pp[j], "planet") }
                if (root.showMoon && SkyData.moonState && SkyData.moonState.vis) consider(SkyData.moonState, "moon")
                root.hovered = best
            }
            onExited: root.hovered = null
        }

        // ── centre alidade · ZÉNITH label OR identification card ──
        Column {
            anchors.centerIn: parent; width: 180; spacing: 2; visible: root.hovered === null && root.found === null
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("skychart.zenith"); color: Theme.tint(Theme.gold, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2; font.weight: Font.Bold }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.fmtDate(SkyData.observerTime); color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
        }
        Column {
            anchors.centerIn: parent; width: 190; spacing: 1; visible: root.hovered !== null
            property var o: root.hovered ? root.hovered.o : null
            property string title: !o ? "" : (root.hovered.kind === "moon" ? Config.t("skychart.moon") : SkyData.label(o.name))
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: parent.title; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 17; font.weight: Theme.serifTitleWeight }
            Rectangle { width: 120; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.25) }
            Repeater {
                model: {
                    var o = parent.o; if (!o) return []
                    var rows = [ {k:Config.t("skychart.row_altitude"), v: Math.round(o.alt) + "°"},
                                 {k:Config.t("skychart.row_azimut"),   v: root.azName(o.az) + " · " + Math.round(o.az) + "°"} ]
                    if (root.hovered.kind === "star")  rows.push({k:Config.t("skychart.row_magnitude"), v: o.mag.toFixed(2)})
                    if (root.hovered.kind === "dso")   { rows.push({k:Config.t("skychart.row_type"), v: root.dsoTypeFr(o.type)}); rows.push({k:Config.t("skychart.row_magnitude"), v: o.mag.toFixed(1)}) }
                    if (root.hovered.kind === "sat")   { rows.push({k:Config.t("skychart.row_type"), v: Config.t("skychart.satellite")}); rows.push({k:Config.t("skychart.row_distance"), v: Math.round(o.range) + " km"}) }
                    if (root.hovered.kind === "moon")  { rows.push({k:Config.t("skychart.row_phase"), v: Math.round(o.illum*100) + Config.t("skychart.illuminated")}); rows.push({k:"", v: o.phaseName}) }
                    return rows
                }
                Item { width: 150; height: 13; anchors.horizontalCenter: parent.horizontalCenter
                    Text { anchors.left: parent.left; text: modelData.k; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
                    Text { anchors.right: parent.right; text: modelData.v; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                }
            }
        }

        // ── search-target card (centre, when nothing is hovered) ──
        Column {
            id: foundCard
            anchors.centerIn: parent; width: 190; spacing: 1; visible: root.hovered === null && root.found !== null
            property var fl: root.found ? root.found.loc : null
            // the ID card rises in when a target locks on
            transform: Translate { id: foundCardTr }
            Connections { target: root; function onFoundChanged() { if (root.found && Motion.on) cardIn.restart() } }
            ParallelAnimation { id: cardIn
                NumberAnimation { target: foundCard; property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
                NumberAnimation { target: foundCardTr; property: "y"; from: 8; to: 0; duration: 220; easing.type: Easing.OutCubic }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.found ? root.found.disp : ""; color: Theme.gold; font.family: Theme.fontSerif; font.pixelSize: 17; font.weight: Theme.serifTitleWeight }
            Rectangle { width: 120; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.25) }
            Repeater {
                model: {
                    var L = parent.fl; if (!L) return [ {k:"", v:Config.t("skychart.search_unknown")} ]
                    var rows = []
                    if (L.up) {
                        rows.push({k:Config.t("skychart.row_altitude"), v: Math.round(L.alt) + "°"})
                        rows.push({k:Config.t("skychart.row_azimut"),   v: root.azName(L.az) + " · " + Math.round(L.az) + "°"})
                    } else {
                        rows.push({k:"", v:Config.t("skychart.search_below")})
                        rows.push({k:"", v: L.rise ? Config.t("skychart.search_rises") + L.rise + (L.riseAz !== undefined ? " · " + root.azName(L.riseAz) : "")
                                                   : Config.t("skychart.search_norise")})
                    }
                    return rows
                }
                Item { width: 168; height: 13; anchors.horizontalCenter: parent.horizontalCenter
                    Text { anchors.left: parent.left; text: modelData.k; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
                    Text { anchors.right: modelData.k ? parent.right : undefined; anchors.horizontalCenter: modelData.k ? undefined : parent.horizontalCenter
                        text: modelData.v; color: Theme.moonstone; font.family: modelData.k ? Theme.fontMono : Theme.fontSans; font.pixelSize: Theme.textXS }
                }
            }
        }
    }

    // ── search pill — top-right of the dome ──
    Column {
        x: parent.width/2 + 260 + 36
        y: parent.height/2 - 285
        spacing: 4; opacity: root.prog
        Rectangle {
            width: 210; height: 30; radius: 15
            color: Theme.tint(Theme.indigo, 0.88)
            border.color: root.searchOpen ? Theme.gold : Theme.tint(Theme.gold, 0.4); border.width: 1
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; color: Theme.gold; font.pixelSize: 15 }
            TextInput {
                id: searchField
                anchors { left: parent.left; leftMargin: 32; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 12
                clip: true
                onTextChanged: root.suggestions = text.length > 0 ? SkyData.search(text) : []
                onActiveFocusChanged: if (activeFocus) root.searchOpen = true
                Keys.onPressed: function(e) {
                    if (e.key === Qt.Key_Escape) { text.length > 0 ? text = "" : root.closeSearch(); e.accepted = true }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.suggestions.length > 0) root.pickResult(root.suggestions[0]); e.accepted = true }
                }
                Text { visible: !parent.text && !parent.activeFocus; text: Config.t("skychart.search_placeholder")
                    color: Theme.tint(Theme.cyan, 0.45); font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
            }
            MouseArea { anchors.fill: parent; visible: !searchField.activeFocus; cursorShape: Qt.PointingHandCursor; onClicked: root.openSearch() }
        }
        Repeater {
            model: root.suggestions
            Rectangle {
                width: 210; height: 26; radius: 9
                color: sugH.hovered ? Theme.tint(Theme.gold, 0.16) : Theme.tint(Theme.indigo, 0.82)
                border.color: Theme.tint(Theme.gold, sugH.hovered ? 0.6 : 0.22); border.width: 1
                HoverHandler { id: sugH }
                Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.disp
                    color: index === 0 ? Theme.gold : Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
                Text { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: Config.t("skychart.search_kind_" + modelData.kind)
                    color: Theme.tint(Theme.cyan, 0.6); font.family: Theme.fontSans; font.pixelSize: 9; font.letterSpacing: 1 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pickResult(modelData) }
            }
        }
        Text {
            visible: root.searchOpen && searchField.text.length > 0 && root.suggestions.length === 0
            x: 12; text: Config.t("skychart.search_none")
            color: Theme.tint(Theme.cyan, 0.55); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.italic: true
        }
    }

    // ── conditions panel — beside the dome (it used to sit ON the horizon ring,
    // fighting the light-pollution glow for legibility) ──
    Column {
        x: parent.width/2 - 260 - 230
        y: parent.height/2 + 140
        width: 210
        spacing: 2; opacity: root.prog; visible: !root.daytime
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("skychart.night_conditions"); color: Theme.tint(Theme.gold, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2; font.weight: Font.Bold }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("skychart.conditions_clear") + Config.skychartBortle; color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
        Text { anchors.horizontalCenter: parent.horizontalCenter
            text: { var b = root.bestTarget(); return b ? Config.t("skychart.photo_target") + SkyData.label(b.name) + " · " + Math.round(b.alt) + Config.t("skychart.photo_at") + root.azName(b.az) : "" }
            color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
    }

    // ── time slider (00h → 24h) — a real track now, hard to miss ──
    Item {
        id: slider
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 285; width: 480; height: 30; opacity: root.prog
        property real frac: { var t = SkyData.observerTime; return (t.getHours()*3600 + t.getMinutes()*60 + t.getSeconds())/86400 }
        // track
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Theme.tint(Theme.indigo, 0.9); border.color: Theme.tint(Theme.cyan, 0.35); border.width: 1 }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: slider.frac * parent.width; height: 6; radius: 3; color: Theme.tint(Theme.cyan, 0.30) }
        // TEMPS RÉEL reset chip — returns the dome to "now" and resumes following
        Rectangle {
            anchors { left: parent.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
            width: rtT.implicitWidth + 16; height: 22; radius: 8
            color: root.following ? Qt.rgba(0.498, 0.863, 0.690, 0.16) : (rtH.hovered ? Theme.tint(Theme.gold, 0.18) : "transparent")
            border.color: root.following ? Theme.aurora : Theme.gold; border.width: 1
            HoverHandler { id: rtH }
            Text { id: rtT; anchors.centerIn: parent; text: Config.t("skychart.live"); color: root.following ? Theme.aurora : Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS); font.letterSpacing: 1 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetNow() }
        }
        // hour ticks 0/6/12/18/24
        Repeater {
            model: [0,6,12,18,24]
            Item { x: modelData/24 * slider.width; anchors.verticalCenter: parent.verticalCenter
                Rectangle { x:-0.5; y:-4; width:1; height:8; color: Theme.tint(Theme.cyan, 0.35) }
                Text { text: ("0"+modelData).slice(-2)+"h"; color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS; x:-width/2; y: 7 }
            }
        }
        // current-time marker
        Rectangle { x: slider.frac*slider.width - 1; y: -6; width: 2; height: 22; color: Theme.gold }
        Rectangle { x: slider.frac*slider.width - 5; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: Theme.gold; border.color: Theme.moonstone; border.width: 1 }
        Text { x: Math.max(0, Math.min(slider.width-width, slider.frac*slider.width - width/2)); y: -20
            text: root.fmtTime(SkyData.observerTime); color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
        MouseArea { anchors.fill: parent; anchors.margins: -8
            onPressed: function(e) { root.setTimeOfDay(Math.max(0, Math.min(1, e.x/slider.width))) }
            onPositionChanged: function(e) { if (pressed) root.setTimeOfDay(Math.max(0, Math.min(1, e.x/slider.width))) }
        }
    }

    // eclipse flash — gold ring riding the collapsing rim (close only)
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    // ── footer ──
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 330; opacity: root.prog
        text: Config.t("skychart.footer")
        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
    }
    }  // scaleWrap
}
