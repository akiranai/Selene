import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Météore — Weather (meteore, carousel #8). The 520px disc is TIME, not space: ring1 = next
// 24h hourly (colour=condition, size=precip) · ring2 = sun/moon rise·set at their real times ·
// ring3 = 7-day forecast · outer 240° arc = tonight's photo conditions. Centre = big temp +
// wind/humidity/pressure dossier. Data from [[WeatherData]] (Open-Meteo) + [[SkyData]] (moon).
// Deferred: photography mode (P), severe-weather bands, provider switch, aurora, ring-focus nav.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:meteore"

    IpcHandler {
        target: "meteore"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
    }
    GlobalShortcut { name: "meteoreToggle"; onPressed: root.toggle() }

    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "meteore" && root.visible) root.close() }
    }

    function open()   { closeAnim.stop(); eclipseGlow = 0; WeatherData.fetch(); ModalState.requestOpen("meteore"); visible = true; anim.restart(); keySink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; anim.stop(); ModalState.released("meteore"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    Timer { interval: 600000; running: root.visible; repeat: true; onTriggered: WeatherData.fetch() }   // refetch 10 min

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

    readonly property var dec: WeatherData.decode(WeatherData.code)

    function azName(az) { var dirs = ["N","NE","E","SE","S","SO","O","NO"]; return dirs[Math.round(az/45) % 8] }
    function kpColor(k) { return k >= 7 ? Theme.magenta : k >= 5 ? Theme.gold : k >= 4 ? Theme.crystal : Theme.aurora }

    // ── photography mode + ring-focus navigation ──
    property bool photoMode: false                  // P: emphasise the photo-conditions arc, dim the rest
    property int  focusRing: -1                      // ↑/↓: 0 hourly · 1 astro · 2 daily · 3 photo (-1 none)
    // forecast-day hover → hourly strip beside the disc (data: WeatherData.daily[n].hours)
    property int hoverDay: -1
    property real stripReveal: 1
    onHoverDayChanged: if (hoverDay >= 0 && Motion.on) { stripRevealAnim.stop(); stripReveal = 0; stripRevealAnim.restart() }
    NumberAnimation { id: stripRevealAnim; target: root; property: "stripReveal"; from: 0; to: 1; duration: 320; easing.type: Easing.Linear }
    readonly property var ringRadii: [94, 138, 200, 245]
    readonly property var ringNames: [Config.t("meteore.ring_hourly"), Config.t("meteore.ring_riseset"), Config.t("meteore.ring_daily"), Config.t("meteore.ring_photo")]
    // per-ring opacity: focus dims the others; photo mode favours the outer arc
    function ringOpacity(idx) {
        if (root.focusRing >= 0) return root.focusRing === idx ? 1.0 : 0.22
        if (root.photoMode)      return idx === 3 ? 1.0 : 0.28
        return 1.0
    }
    // worst severity across the next 24h → centre-dossier alert caption
    readonly property int maxSeverity: {
        var m = 0, h = WeatherData.hourly
        for (var i=0;i<h.length;i++) { var s = WeatherData.severity(h[i].code, h[i].precip, WeatherData.windSpeed); if (s>m) m = s }
        return m
    }
    // contiguous severe-hour runs → warning arc segments on the hourly ring
    readonly property var sevRuns: {
        var runs = [], h = WeatherData.hourly, cur = null
        for (var i = 0; i < h.length; i++) {
            var s = WeatherData.severity(h[i].code, h[i].precip, WeatherData.windSpeed)
            if (s >= 1) {
                if (cur && i === cur.start + cur.count) { cur.count++; if (s > cur.sev) cur.sev = s }
                else { cur = { start: i, count: 1, sev: s }; runs.push(cur) }
            } else cur = null
        }
        return runs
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
            if (e.key === Qt.Key_Escape) { if (root.focusRing >= 0) root.focusRing = -1; else if (root.photoMode) root.photoMode = false; else root.close(); e.accepted = true }
            else if (e.key === Qt.Key_P) { root.photoMode = !root.photoMode; root.focusRing = -1; e.accepted = true }
            else if (e.key === Qt.Key_Down) { root.focusRing = (root.focusRing + 1 + 4) % 4; e.accepted = true }
            else if (e.key === Qt.Key_Up)   { root.focusRing = (root.focusRing <= 0 ? 3 : root.focusRing - 1); e.accepted = true }
            else if (e.key === Qt.Key_S) { root.close(); Quickshell.execDetached(["timeout","3","qs","ipc","-c","selene","call","skychart","open"]); e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("meteore")

    // ── title ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 345; spacing: 2; opacity: root.prog
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("meteore.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 22; font.weight: Theme.serifTitleWeight }
        Text { anchors.horizontalCenter: parent.horizontalCenter
            text: (WeatherData.place + " · " + Math.abs(WeatherData.lat).toFixed(2) + "°" + (WeatherData.lat>=0?"N":"S") + " · " + Math.abs(WeatherData.lon).toFixed(2) + "°" + (WeatherData.lon>=0?"E":"O")).toUpperCase()
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2 }
    }
    Row {
        x: parent.width/2 + 180; y: parent.height/2 - 337; spacing: 5; opacity: root.prog
        Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: Theme.aurora
            SequentialAnimation on opacity { running: root.visible; loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 900 } NumberAnimation { to: 1; duration: 900 } } }
        Text { text: Config.t("meteore.live"); color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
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
                angle: CarouselManager.tiltFor("meteore")
            }
        ]
        function px(r, deg) { return 260 + r * Math.sin(deg*Math.PI/180) }
        function py(r, deg) { return 260 - r * Math.cos(deg*Math.PI/180) }
        function ux(deg) { return Math.sin(deg*Math.PI/180) }
        function uy(deg) { return -Math.cos(deg*Math.PI/180) }

        // ring guides baked as one luminous engraving (build-ui-assets.py)
        Image {
            anchors.centerIn: parent
            width: 520; height: 520
            source: Config.assetUrl("ui/meteore-guides.png")
            sourceSize: Qt.size(1040, 1040)
            smooth: true; asynchronous: true
        }
        // (ring names live in the side legend next to the disc — see below)

        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor }
        DiscCrown { discSize: 520; prog: root.prog; hourIndex: CarouselManager.indexOf("meteore"); z: -1 }
        Rectangle { visible: decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 120000 }
            Repeater { model: 72
                Rectangle { width: 1; height: index%6===0?6:3; color: Theme.tint(Theme.gold, index%6===0?0.5:0.25); x: 258-width/2; y: 0; transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } } }
        }

        // ── focus highlight ring (drawn under the data rings) ──
        Rectangle {
            id: focusHalo
            visible: root.focusRing >= 0
            anchors.centerIn: parent
            property real rr: root.ringRadii[root.focusRing >= 0 ? root.focusRing : 0]
            width: rr*2; height: width; radius: rr
            color: "transparent"; border.color: Theme.gold; border.width: 1.5; opacity: 0.55
            Behavior on rr { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            // entrance when focus first lands (escape from -1)
            Connections {
                target: root
                function onFocusRingChanged() { if (root.focusRing >= 0 && Motion.on) focusIn.restart() }
            }
            ParallelAnimation { id: focusIn
                NumberAnimation { target: focusHalo; property: "scale"; from: 0.88; to: 1; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { target: focusHalo; property: "opacity"; from: 0; to: 0.55; duration: 180 }
            }
        }

        // ── outer photo-conditions arc (240°, 4 segments) ──
        Repeater {
            model: WeatherData.photo
            Shape {
                anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                opacity: root.ringOpacity(3)
                ShapePath { strokeColor: modelData.color; strokeWidth: (root.photoMode || root.focusRing === 3) ? 8 : 5; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                    PathAngleArc { centerX: 260; centerY: 260; radiusX: 245; radiusY: 245
                        startAngle: 331 + index*60; sweepAngle: 58 } }
            }
        }
        Text { x: 260 - width/2; y: 260 + 245 - 4; text: Config.t("meteore.photo_arc"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: Font.Bold; opacity: root.ringOpacity(3) }

        // ── severe-weather arc bands — contiguous warning spans just inside the
        // hourly ring (the per-hour halos mark the exact hours; these read the span)
        Repeater {
            model: root.sevRuns
            Shape {
                anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                opacity: root.ringOpacity(0) * (modelData.sev === 2 ? sevPulse.p : 0.8)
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
        }

        // ── aurora glow band on the north rim (only when a geomagnetic storm reaches ~50°N) ──
        Item {
            visible: WeatherData.kp >= 6
            Repeater {
                model: 15
                Rectangle {
                    property real deg: -42 + index*6           // deg 0 = top = North (disc.px/py convention)
                    width: 30; height: 30; radius: 15
                    x: disc.px(236, deg) - width/2
                    y: disc.py(236, deg) - height/2
                    color: WeatherData.kp >= 8 ? Qt.rgba(0.62,0.42,0.92,0.11) : Qt.rgba(0.32,0.88,0.55,0.12)
                }
            }
            SequentialAnimation on opacity { running: WeatherData.kp >= 6 && root.visible; loops: Animation.Infinite
                NumberAnimation { to: 0.5; duration: 1500 } NumberAnimation { to: 1; duration: 1700 } }
        }

        // ── ring 3 · 7-day forecast (r=200) ──
        Repeater {
            model: WeatherData.daily
            Item {
                property var dd: modelData
                property var de: WeatherData.decode(modelData.code)
                property real ang: index / 7 * 360
                property bool today: index === 0
                opacity: root.ringOpacity(2)
                x: disc.px(200, ang); y: disc.py(200, ang)
                // hover: the day swells and feeds the hourly strip beside the disc
                HoverHandler { id: dayHov; onHoveredChanged: root.hoverDay = hovered ? index : (root.hoverDay === index ? -1 : root.hoverDay) }
                scale: dayHov.hovered ? 1.18 : 1.0
                Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Rectangle { visible: dd.precip > 5; anchors.centerIn: disco; width: 30; height: 30; radius: 15; color: "transparent"; border.color: de.col; border.width: 2; opacity: 0.4 }
                Rectangle { visible: today; anchors.centerIn: disco; width: 28; height: 28; radius: 14; color: "transparent"; border.color: Theme.gold; border.width: 1.5 }
                Rectangle { id: disco; anchors.centerIn: parent; width: 20; height: 20; radius: 10; color: Theme.indigo; border.color: de.col; border.width: 1.5
                    Text { anchors.centerIn: parent; text: parent.parent.de.g; font.pixelSize: Theme.textSM; color: parent.parent.de.col } }
                Text { text: dd.dow; color: today?Theme.gold:Qt.rgba(0.75,0.82,1,0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                    x: disc.ux(ang)*0 - width/2; y: -26 + (disc.uy(ang) < -0.3 ? -8 : 0) }
                Column { spacing: -1; x: -width/2; y: 13
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: dd.high + "°"; color: WeatherData.tempColor(dd.high); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: dd.low + "°"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
            }
        }

        // ── ring 2 · astronomical events (r=138) ──
        Repeater {
            model: WeatherData.astro
            Item {
                property var ev: modelData
                property real ang: ev.frac * 360
                property color col: ev.kind==="sunrise"?Theme.gold : ev.kind==="sunset"?Theme.rose : ev.kind==="moonrise"?Theme.moonstone : Theme.crystal
                opacity: root.ringOpacity(1)
                x: disc.px(138, ang); y: disc.py(138, ang)
                Text { anchors.centerIn: parent; text: ev.label; font.pixelSize: Theme.textSM; color: parent.col }
                Text { text: ev.time; color: parent.col; font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                    x: disc.ux(ang)*16 - width/2; y: disc.uy(ang)*16 - height/2 }
            }
        }

        // ── ring 1 · hourly forecast (r=94), 24 markers, "now" at top ──
        Repeater {
            model: WeatherData.hourly
            Item {
                property var hd: modelData
                property var de: WeatherData.decode(modelData.code)
                property real ang: index / 24 * 360
                property real sz: hd.precip <= 0 ? 3 : hd.precip <= 1 ? 4 : hd.precip <= 2 ? 5 : 6
                property int sev: WeatherData.severity(hd.code, hd.precip, WeatherData.windSpeed)
                opacity: root.ringOpacity(0)
                x: disc.px(94, ang); y: disc.py(94, ang)
                // severe-weather band behind the hour marker (amber watch · pulsing magenta severe)
                Rectangle { visible: parent.sev > 0; anchors.centerIn: dot
                    width: dot.width + 11; height: width; radius: width/2; color: "transparent"
                    border.color: parent.sev === 2 ? WeatherData.severeAlertCol : WeatherData.severeWatchCol
                    border.width: parent.sev === 2 ? 2 : 1.5
                    SequentialAnimation on opacity { running: parent.sev === 2 && root.visible; loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 700 } NumberAnimation { to: 0.9; duration: 700 } } }
                Rectangle { visible: index === 0; anchors.centerIn: dot; width: dot.width+8; height: width; radius: width/2; color: "transparent"; border.color: Theme.gold; border.width: 1.5 }
                Rectangle { id: dot; anchors.centerIn: parent; width: parent.sz*2; height: width; radius: parent.sz; color: parent.de.col }
            }
        }
        // hour orientation labels (00/06/12/18 from "now")
        Repeater {
            model: [0,6,12,18]
            Text { property real ang: modelData/24*360
                text: ("0"+((new Date().getHours()+modelData)%24)).slice(-2)+"h"
                color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                x: disc.px(110, ang) - width/2; y: disc.py(110, ang) - height/2 }
        }

        // ── centre alidade · current conditions dossier ──
        Rectangle { anchors.centerIn: parent; width: 168; height: 168; radius: 84
            color: Qt.rgba(0.024,0.031,0.094,0.72); border.color: Theme.tint(Theme.gold, 0.18); border.width: 1 }
        Column {
            anchors.centerIn: parent; width: 150; spacing: 1
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 2
                Text { text: Math.round(WeatherData.temp); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 52; font.weight: Theme.serifTitleWeight
                    scale: 0.5 + 0.5*root.prog }
                Text { text: "°" + (Config.weatherUnit === "fahrenheit" ? "F" : "C"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 22; y: 6 }
            }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 5
                Text { text: root.dec.g; color: root.dec.col; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                Text { text: root.dec.cond; color: Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter
                       width: Math.min(implicitWidth, 140); elide: Text.ElideRight } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("meteore.feels") + Math.round(WeatherData.feels) + "°"; color: Theme.textSecondary; font.family: Theme.fontSans; font.italic: true; font.pixelSize: Theme.textXS }
            // rows stay 108 wide: the medallion is a CIRCLE — the chord down at the
            // pressure row's height is only ~113px, anything wider leaks onto the rings
            Rectangle { width: 108; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
            Repeater {
                model: [
                    { k:Config.t("meteore.wind"),     v: WeatherData.windSpeed + " km/h " + root.azName(WeatherData.windDir) },
                    { k:Config.t("meteore.humidity"), v: WeatherData.humidity + "%" },
                    { k:Config.t("meteore.pressure"), v: WeatherData.pressure + " " + WeatherData.pressureTrend, trend: WeatherData.pressureTrend }
                ]
                Item { width: 108; height: 12; anchors.horizontalCenter: parent.horizontalCenter
                    Text { anchors.left: parent.left; text: modelData.k; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
                    Text { anchors.right: parent.right; text: modelData.v
                        color: modelData.trend === "↗" ? Theme.gold : Theme.moonstone
                        width: Math.min(implicitWidth, 76); elide: Text.ElideLeft
                        font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                }
            }
            Rectangle { width: 108; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.tint(Theme.gold, 0.22) }
            // (photo window + Kp moved to the caption below the disc — they sat on the
            // circle's narrow bottom chord, spilling onto the rings)
            Text { visible: root.maxSeverity > 0; anchors.horizontalCenter: parent.horizontalCenter
                text: root.maxSeverity === 2 ? Config.t("meteore.sev_storms") : Config.t("meteore.sev_unsettled")
                color: root.maxSeverity === 2 ? WeatherData.severeAlertCol : WeatherData.severeWatchCol
                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
        }
    }

    // ── photo window + Kp caption — lives under the disc (the medallion's bottom
    // chord is too narrow for it); yields its slot to the focus caption ──
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 296; opacity: root.prog * 0.9
        visible: !(root.focusRing >= 0 || root.photoMode)
        text: Config.t("meteore.photo_label") + WeatherData.bestPhoto
              + (WeatherData.kp >= 0 ? "   ·   " + Config.t("meteore.kp") + WeatherData.kp.toFixed(0)
                                       + (WeatherData.kp >= 6 ? Config.t("meteore.aurora_possible") : "") : "")
        color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
    }

    // ── focus / photo-mode caption ──
    Text {
        id: focusCaption
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 296; opacity: root.prog
        visible: root.focusRing >= 0 || root.photoMode
        text: root.focusRing >= 0 ? ("◈ " + root.ringNames[root.focusRing]) : Config.t("meteore.photo_mode")
        color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 1; font.weight: Font.Bold
        transform: Translate { id: capTr }
        onTextChanged: if (Motion.on && visible) capIn.restart()
        ParallelAnimation { id: capIn
            NumberAnimation { target: capTr; property: "x"; from: -10; to: 0; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { target: focusCaption; property: "opacity"; from: 0.2; to: 1; duration: 180 }
        }
    }

    // ── hover-day hourly strip — left column, under the ring legend; 3-hour pips
    // of the hovered forecast day (glyph coloured by condition, temp below)
    Column {
        id: hourStrip
        x: parent.width / 2 - 260 - 226
        y: parent.height / 2 + 64
        spacing: 6
        visible: opacity > 0.01
        opacity: (root.hoverDay >= 0 && root.prog > 0.5 && hourPips.count > 0) ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160 } }
        readonly property var hd: root.hoverDay >= 0 && root.hoverDay < WeatherData.daily.length ? WeatherData.daily[root.hoverDay] : null
        Text {
            text: hourStrip.hd ? (hourStrip.hd.dow + "  ·  " + hourStrip.hd.high + "° / " + hourStrip.hd.low + "°") : ""
            color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 1; font.weight: Font.Bold
        }
        Row {
            spacing: 7
            Repeater {
                id: hourPips
                // every 3rd hour of the hovered day (up to 8 pips)
                model: { var h = hourStrip.hd ? hourStrip.hd.hours : []; var out = []; for (var i = 0; i < h.length; i += 3) out.push(h[i]); return out.slice(0, 8) }
                Column {
                    spacing: 1
                    Cascade { id: pipCas; index: index; progress: root.stripReveal; lead: 0; beat: 0.07; span: 0.4 }
                    opacity: pipCas.p
                    transform: Translate { y: 4 * (1 - pipCas.p) }
                    readonly property var pd: WeatherData.decode(modelData.code)
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.hour + "h"; color: Qt.rgba(0.75,0.82,1,0.6); font.family: Theme.fontMono; font.pixelSize: 8 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pd.g; color: pd.col; font.pixelSize: 12 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(modelData.temp) + "°"; color: WeatherData.tempColor(modelData.temp); font.family: Theme.fontSans; font.pixelSize: 9; font.weight: Font.Bold }
                }
            }
        }
    }

    // ── footer ──
    // ── ring legend — beside the disc; each row's marker echoes its ring's
    // relative size, and clicking a row focuses that ring (like ↑/↓)
    Column {
        x: parent.width / 2 - 260 - 226
        y: parent.height / 2 - 56
        spacing: 8
        opacity: root.prog
        Repeater {
            model: 4
            Item {
                id: leg
                required property int index
                readonly property bool on: root.focusRing === index
                width: lrow.implicitWidth; height: 18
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
                            border.color: leg.on ? Theme.gold : Theme.tint(Theme.gold, 0.5)
                            border.width: 1
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.ringNames[leg.index]
                        color: leg.on ? Theme.gold : Theme.textSecondary
                        font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS); font.letterSpacing: 1
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusRing = (root.focusRing === leg.index ? -1 : leg.index)
                }
            }
        }
    }

    // ── aurora pane — current Kp + NOAA 3-day outlook, beside the disc on the
    // right (mirrors the ring legend on the left)
    Column {
        x: parent.width / 2 + 260 + 36
        y: parent.height / 2 - 56
        spacing: 8
        opacity: root.prog
        visible: Config.meteoreAurora && WeatherData.kp >= 0
        Text {
            text: Config.t("meteore.aurora_title")
            color: Theme.tint(Theme.gold, 0.75)
            font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS); font.letterSpacing: 2; font.weight: Font.Bold
        }
        // current Kp — 9-cell segment bar
        Row {
            spacing: 3
            Repeater {
                model: 9
                Rectangle {
                    width: 9; height: 14; radius: 2
                    color: index < Math.round(WeatherData.kp) ? root.kpColor(WeatherData.kp) : Qt.rgba(1, 1, 1, 0.10)
                    border.color: Qt.rgba(1, 1, 1, 0.12); border.width: 1
                }
            }
        }
        Row {
            spacing: 6
            Text { text: "Kp " + WeatherData.kp.toFixed(1); color: root.kpColor(WeatherData.kp); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(12); font.weight: Font.Bold }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Config.t("meteore.kp_now"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS) }
        }
        // 3-day outlook
        Text {
            visible: WeatherData.kpOutlook.length > 0
            text: Config.t("meteore.kp_outlook")
            color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS); font.letterSpacing: 1
            topPadding: 2
        }
        Repeater {
            model: WeatherData.kpOutlook
            Row {
                spacing: 8
                Text {
                    width: 42; text: modelData.label
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS)
                    anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                }
                Rectangle {
                    width: okT.implicitWidth + 12; height: 16; radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    property color kc: root.kpColor(Math.round(modelData.maxKp))
                    color: Qt.rgba(kc.r, kc.g, kc.b, 0.16)
                    border.color: kc; border.width: 1
                    Text { id: okT; anchors.centerIn: parent; text: "Kp " + modelData.maxKp.toFixed(0); color: parent.kc; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(Theme.textXS) }
                }
            }
        }
        Text {
            visible: WeatherData.kp >= 6
            width: 190; wrapMode: Text.WordWrap
            text: Config.t("meteore.aurora_lat_note")
            color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS)
        }
    }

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
        text: Config.t("meteore.footer")
        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
    }
    }  // scaleWrap
}
