import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Astrolabe — Constellation (astrolabe-constellation, carousel #5). The system monitor as
// eight metric cards grouped into three named constellations (SYSTÈME / ENTRÉES-SORTIES /
// MATÉRIEL) on the canonical 520px disc, each card carrying a 60s comet-tail sparkline, with
// a central activity panel of top processes. Data from SystemTelemetry (pure-shell /proc
// poller, live only while open). Implemented: metric detail-view zoom (centre panel),
// activity-panel re-sort (click header / S). Deferred: multi-host SSH polling, 24h history modal.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:astrolabe"

    IpcHandler {
        target: "astrolabe"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
    }
    GlobalShortcut { name: "astrolabeToggle"; onPressed: root.toggle() }

    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "astrolabe" && root.visible) root.close() }
    }

    function open()   { closeAnim.stop(); eclipseGlow = 0; SystemTelemetry.start(); HistoryStore.load(); ModalState.requestOpen("astrolabe"); focusIdx = -1; visible = true; anim.restart(); keySink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; anim.stop(); ModalState.released("astrolabe"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    property real prog: 0
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    NumberAnimation { id: anim; target: root; property: "prog"; from: 0; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Easing.OutCubic }
    SequentialAnimation { id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        ScriptAction { script: { root.visible = false; SystemTelemetry.stop() } }
    }
    // staggered reveal window for card i
    function cardP(i) { var t = Math.max(0, Math.min(1, (prog - 0.12 - i * 0.05) / 0.45)); return 1 - Math.pow(1 - t, 3) }

    // ── the eight metric cards (angle in screen degrees, 0°=right, +clockwise) ──
    readonly property var cards: [
        { key: "cpu",  label: Config.t("astrolabe.card-cpu"),     ang: -130, color: Theme.gold },
        { key: "ram",  label: Config.t("astrolabe.card-ram"), ang: -95,  color: Theme.crystal },
        { key: "swap", label: Config.t("astrolabe.card-swap"),    ang: -60,  color: Theme.magenta },
        { key: "net",  label: Config.t("astrolabe.card-net"),  ang: -28,  color: Theme.aurora },
        { key: "disk", label: Config.t("astrolabe.card-disk"),  ang:  35,  color: Theme.rose },
        { key: "temp", label: Config.t("astrolabe.card-temp"),    ang:  92,  color: Theme.starlight },
        { key: "gpu",  label: Config.t("astrolabe.card-gpu"),     ang: 130,  color: Theme.aurora },
        { key: "bat",  label: Config.t("astrolabe.card-bat"),    ang: 165,  color: Theme.starlight }
    ]
    readonly property var constellations: [
        { label: Config.t("astrolabe.group-system"),            color: Theme.gold,      ang: -45, keys: ["cpu","ram","swap"] },
        { label: Config.t("astrolabe.group-io"),  color: Theme.aurora,    ang:  60, keys: ["net","disk"] },
        { label: Config.t("astrolabe.group-hardware"),           color: Theme.starlight, ang: 160, keys: ["temp","gpu","bat"] }
    ]
    // a module is shown unless disabled in Config; the battery card also auto-hides on a
    // machine with no battery when astrolabeHideBattery is on.
    function moduleOn(key) {
        var m = Config.astrolabeModules || ({})
        if (key === "bat" && Config.astrolabeHideBattery && SystemTelemetry.batPct < 0) return false
        return m[key] !== false
    }
    // enabled cards, distributed EVENLY around the ring (half-step offset from
    // 12 o'clock so the top stays clear for the host pill). Hand-tuned angles
    // looked lopsided whenever modules were disabled (e.g. no battery).
    readonly property var activeCards: {
        var on = cards.filter(function(c){ return root.moduleOn(c.key) })
        var n = Math.max(1, on.length)
        return on.map(function(c, i) {
            var o = Object.assign({}, c)
            o.ang = -90 + (i + 0.5) * (360 / n)
            return o
        })
    }
    // constellation groups follow their members: label sits at the mid-angle of
    // the group's (evenly distributed) cards
    readonly property var activeConstellations: {
        var ac = activeCards
        function angOf(key) { for (var i = 0; i < ac.length; i++) if (ac[i].key === key) return ac[i].ang; return null }
        return constellations.map(function(g){
            var keys = g.keys.filter(function(k){ return root.moduleOn(k) })
            var angs = keys.map(angOf).filter(function(a){ return a !== null })
            var mid = angs.length ? angs.reduce(function(a, b){ return a + b }, 0) / angs.length : g.ang
            return { label: g.label, color: g.color, ang: mid, keys: keys }
        }).filter(function(g){ return g.keys.length > 0 })
    }
    property int focusIdx: -1   // focused card index into activeCards (-1 = none)
    property string selectedKey: ""   // a card's detail breakdown is open in the centre (""=activity panel)
    function toggleSelect(key) {
        selectedKey = (selectedKey === key ? "" : key)
        if (selectedKey !== "")
            for (var i = 0; i < activeCards.length; i++) if (activeCards[i].key === key) { focusIdx = i; break }
    }
    function cardMeta(key) { for (var i = 0; i < cards.length; i++) if (cards[i].key === key) return cards[i]; return { label: "", color: Theme.gold } }
    function tempStr(c) { return Config.astrolabeTempUnit === "fahrenheit" ? Math.round(c*9/5+32) + "°F" : Math.round(c) + "°C" }
    function loadTint(v, warn, crit) { return v >= crit ? Theme.rose : (v >= warn ? Theme.gold : Theme.aurora) }
    function avgGhz() { var cs = SystemTelemetry.cores, s = 0; for (var i = 0; i < cs.length; i++) s += (cs[i].freq || 0); return cs.length ? (s/cs.length/1000).toFixed(1) : "0.0" }

    // metric → display string / history buffer / threshold colour
    function metricValue(key) {
        var T = SystemTelemetry
        if (key === "cpu")  return Math.round(T.cpuPct) + "%"
        if (key === "ram")  return Math.round(T.ramPct) + "%"
        if (key === "swap") return Math.round(T.swapPct) + "%"
        if (key === "net")  return "↓" + T.netDown.toFixed(1)
        if (key === "disk") return Math.round(T.diskPct) + "%"
        if (key === "temp") return Config.astrolabeTempUnit === "fahrenheit"
                                   ? Math.round(T.cpuTemp * 9/5 + 32) + "°F"
                                   : Math.round(T.cpuTemp) + "°C"
        if (key === "gpu")  return T.gpuPct < 0 ? "—" : T.gpuPct + "%"
        if (key === "bat")  return T.batPct < 0 ? "—" : T.batPct + "%"
        return ""
    }
    function metricHistory(key) {
        var T = SystemTelemetry
        return ({ cpu:T.cpuHist, ram:T.ramHist, swap:T.swapHist, net:T.netHist,
                  disk:T.diskHist, temp:T.tempHist, gpu:T.gpuHist, bat:T.batHist })[key] || []
    }
    function valueColor(key) {
        var T = SystemTelemetry
        function lv(v, warn, crit) { return v >= crit ? Theme.rose : (v >= warn ? Theme.gold : Theme.moonstone) }
        if (key === "cpu")  return lv(T.cpuPct, 70, 90)
        if (key === "ram")  return lv(T.ramPct, 70, 90)
        if (key === "swap") return lv(T.swapPct, 10, 50)
        if (key === "disk") return lv(T.diskPct, 80, 95)
        if (key === "temp") return lv(T.cpuTemp, 70, 85)
        if (key === "gpu" && Config.astrolabeColorLoad && T.gpuPct >= 0) return lv(T.gpuPct, 70, 90)
        if (key === "net" && Config.astrolabeColorLoad) return lv(T.netDown, 5, 50)
        if (key === "bat" && T.batPct >= 0) return T.batPct < 10 ? Theme.rose : (T.batPct < 30 ? Theme.gold : Theme.moonstone)
        return Theme.moonstone   // net, gpu, no-battery — informational (unless colour-by-load is on)
    }
    // poll-rate badge for the activity-panel header (0.5s → 2Hz, 2s → 0.5Hz, …)
    function refreshLabel() {
        var hz = 1 / Config.astrolabeRefresh
        return (hz % 1 === 0 ? hz : hz.toFixed(1)) + "Hz"
    }
    // flip the activity-panel sort key — SystemTelemetry re-feeds on the Config change.
    function toggleTopSort() { Config.astrolabeTopSort = (Config.astrolabeTopSort === "mem" ? "cpu" : "mem") }
    // re-sort replays a quick cascade on the activity rows (sortReveal drives actCas)
    property real sortReveal: 1
    Connections {
        target: Config
        function onAstrolabeTopSortChanged() { if (Motion.on && root.visible) { sortRevealAnim.stop(); root.sortReveal = 0; sortRevealAnim.restart() } }
    }
    NumberAnimation { id: sortRevealAnim; target: root; property: "sortReveal"; from: 0; to: 1; duration: 300; easing.type: Easing.Linear }

    // ════════ inline components ════════
    component CometSparkline: Canvas {
        property var values: []
        property color color: Theme.gold
        onValuesChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d"); ctx.reset()
            var v = values || []
            if (v.length < 2) return
            var mn = Math.min.apply(null, v), mx = Math.max.apply(null, v)
            var rng = Math.max(1, mx - mn), n = v.length
            var pts = []
            for (var i = 0; i < n; i++) pts.push({ x: i * width / (n - 1), y: height - (v[i] - mn) / rng * height })
            // fill under curve — alpha ramps up toward the leading edge (the comet tail)
            for (var a = 0; a < n - 1; a++) {
                var fa = a / (n - 2)
                ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, 0.03 + 0.16 * fa)
                ctx.beginPath(); ctx.moveTo(pts[a].x, height); ctx.lineTo(pts[a].x, pts[a].y)
                ctx.lineTo(pts[a + 1].x, pts[a + 1].y); ctx.lineTo(pts[a + 1].x, height); ctx.closePath(); ctx.fill()
            }
            // stroke — thickness + alpha ramp toward the head
            for (var b = 0; b < n - 1; b++) {
                var fb = b / (n - 2)
                ctx.strokeStyle = Qt.rgba(color.r, color.g, color.b, 0.30 + 0.62 * fb)
                ctx.lineWidth = b < n * 0.6 ? 1 : 2
                ctx.beginPath(); ctx.moveTo(pts[b].x, pts[b].y); ctx.lineTo(pts[b + 1].x, pts[b + 1].y); ctx.stroke()
            }
            // bright endpoint star (colour halo + moonstone core)
            var last = pts[n - 1]
            ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, 0.55)
            ctx.beginPath(); ctx.arc(last.x, last.y, 3.4, 0, 2 * Math.PI); ctx.fill()
            ctx.fillStyle = Theme.moonstone
            ctx.beginPath(); ctx.arc(last.x, last.y, 1.6, 0, 2 * Math.PI); ctx.fill()
        }
    }

    component MetricCard: Item {
        id: mc
        property string mkey
        property string label
        property color cardColor: Theme.gold
        property int idx: 0
        readonly property bool focused: root.focusIdx === idx
        readonly property bool selected: root.selectedKey === mkey
        width: 92; height: 58
        // soft colour halo
        Rectangle {
            anchors.fill: parent; anchors.margins: -6; radius: 13
            color: Qt.rgba(mc.cardColor.r, mc.cardColor.g, mc.cardColor.b, (mc.focused || mc.selected) ? 0.30 : 0.13)
            Behavior on color { ColorAnimation { duration: 160 } }
        }
        Rectangle {
            anchors.fill: parent; radius: 6
            color: Qt.rgba(0.031, 0.047, 0.133, 0.92)
            border.width: (mc.focused || mc.selected) ? 2 : 1
            border.color: mc.selected ? Theme.moonstone : (mc.focused ? Theme.gold : mc.cardColor)
            Behavior on border.color { ColorAnimation { duration: 140 } }
            Column {
                anchors.fill: parent; anchors.topMargin: 6; anchors.bottomMargin: 5; spacing: 1
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: mc.label
                    color: mc.cardColor; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 0.5 }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.metricValue(mc.mkey)
                    color: root.valueColor(mc.mkey); font.family: Theme.fontMono; font.pixelSize: Theme.textMD; font.weight: Font.Bold }
                CometSparkline { width: parent.width - 12; anchors.horizontalCenter: parent.horizontalCenter
                    height: 14; values: root.metricHistory(mc.mkey); color: mc.cardColor }
            }
        }
        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onEntered: root.focusIdx = mc.idx
            onClicked: root.toggleSelect(mc.mkey) }
    }

    // a compact "label ▬▬▬ value" row for the detail breakdowns (cores / mounts / sensors)
    component StatRow: Item {
        id: sr
        property string label: ""; property string value: ""; property real frac: 0
        property color tint: Theme.gold; property real labelW: 26
        width: 110; height: 15
        Text { id: srl; width: sr.labelW; anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: sr.label; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; elide: Text.ElideRight }
        Text { id: srv; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: sr.value; color: sr.tint; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
        Rectangle { anchors { left: srl.right; leftMargin: 4; right: srv.left; rightMargin: 5; verticalCenter: parent.verticalCenter }
            height: 4; radius: 2; color: Qt.rgba(1,1,1,0.08)
            Rectangle { anchors { left: parent.left; top: parent.top } height: parent.height; radius: 2
                width: parent.width * Math.max(0, Math.min(1, sr.frac)); color: sr.tint } }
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
            if (e.key === Qt.Key_Escape) { if (root.selectedKey !== "") root.selectedKey = ""; else root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.focusIdx >= 0 && root.focusIdx < root.activeCards.length) root.toggleSelect(root.activeCards[root.focusIdx].key); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { var n1 = root.activeCards.length; if (n1) root.focusIdx = (root.focusIdx + 1 + n1) % n1; e.accepted = true }
            else if (e.key === Qt.Key_Left  || e.key === Qt.Key_Up)   { var n2 = root.activeCards.length; if (n2) root.focusIdx = (root.focusIdx - 1 + n2) % n2; e.accepted = true }
            else if (e.key === Qt.Key_S) { root.toggleTopSort(); e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("astrolabe")

    // ── title (hostname) + subtitle (uptime) ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 345
        spacing: 2; opacity: root.prog
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemTelemetry.host
            color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(Theme.textTitle); font.weight: Theme.serifTitleWeight }
        Text { anchors.horizontalCenter: parent.horizontalCenter
            text: (Config.t("astrolabe.uptime-prefix") + (SystemTelemetry.uptime || "—")).toUpperCase()
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2 }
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
        readonly property real cR: 260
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
                angle: CarouselManager.tiltFor("astrolabe")
            }
        ]
        function ax(r, a) { return cR + r * Math.cos(a * Math.PI/180) }
        function ay(r, a) { return cR + r * Math.sin(a * Math.PI/180) }

        // decorative guide rings
        Repeater {
            model: [120, 192]
            Rectangle { anchors.centerIn: parent; width: modelData*2; height: width; radius: width
                color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
        }
        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor }
        DiscCrown { discSize: 520; prog: root.prog; hourIndex: CarouselManager.indexOf("astrolabe"); z: -1 }
        // outer gold rim
        Rectangle { visible: decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258
            color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        // rotating tick ring (clock-face: major every 30°) — baked as one image
        // (build-ui-assets.py astrolabe-ticks; replaces 72 per-frame transforms)
        Image {
            visible: Config.astrolabeTickRing
            anchors.centerIn: parent; width: 516; height: 516
            source: Config.assetUrl("ui/astrolabe-ticks.png")
            sourceSize: Qt.size(1032, 1032)
            smooth: true; asynchronous: true
            RotationAnimation on rotation { running: root.visible && Config.astrolabeTickRing && Config.animations; loops: Animation.Infinite; from: 0; to: 360; duration: 90000 }
        }

        // faint dotted lines connecting cards within each constellation
        Canvas {
            id: linkCanvas
            anchors.fill: parent
            visible: Config.astrolabeLinks
            Connections { target: root
                function onProgChanged() { linkCanvas.requestPaint() }
                function onActiveConstellationsChanged() { linkCanvas.requestPaint() }
            }
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset(); ctx.setLineDash([1.5, 5]); ctx.lineWidth = 1
                for (var c = 0; c < root.activeConstellations.length; c++) {
                    var grp = root.activeConstellations[c], col = grp.color
                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.30)
                    ctx.beginPath()
                    for (var i = 0; i < grp.keys.length; i++) {
                        var card = null
                        for (var k = 0; k < root.activeCards.length; k++) if (root.activeCards[k].key === grp.keys[i]) card = root.activeCards[k]
                        if (!card) continue
                        var x = disc.ax(192, card.ang), y = disc.ay(192, card.ang)
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                    }
                    ctx.stroke()
                }
            }
        }

        // ── host selector pill (multi-host SSH polling deferred; shows the local host) ──
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 14; spacing: 6
            Rectangle {
                height: 22; radius: 8; width: hostT.implicitWidth + 22
                color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.16)
                border.color: Theme.gold; border.width: 1
                Text { id: hostT; anchors.centerIn: parent; text: SystemTelemetry.host
                    color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
            }
        }

        // ── the metric cards (enabled modules only) ──
        Repeater {
            model: root.activeCards
            MetricCard {
                mkey: modelData.key; label: modelData.label; cardColor: modelData.color; idx: index
                // staggered reveal: each card rises into its constellation seat on its beat
                property real rp: root.cardP(index)
                x: disc.ax(192 * (0.88 + 0.12 * rp), modelData.ang) - width/2
                y: disc.ay(192 * (0.88 + 0.12 * rp), modelData.ang) - height/2
                opacity: rp
                scale: 0.8 + 0.2 * rp
            }
        }

        // ── central activity panel (top processes by CPU or memory) ──
        Rectangle {
            visible: Config.astrolabeActivity && root.selectedKey === ""
            anchors.centerIn: parent
            width: 234; height: 60 + Math.max(1, Config.astrolabeTopCount) * 25; radius: 12
            color: Qt.rgba(0.031, 0.047, 0.133, 0.90)
            border.color: Theme.tint(Theme.gold, 0.30); border.width: 1
            // soft gold halo
            Rectangle { anchors.fill: parent; anchors.margins: -7; radius: 18; z: -1
                color: Theme.tint(Theme.gold, 0.06) }

            Item {
                id: actHeader
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 9; leftMargin: 14; rightMargin: 14 }
                height: 16
                Text { id: sortLbl; anchors.left: parent.left; text: "▼ " + (Config.astrolabeTopSort === "mem" ? Config.t("astrolabe.sort-mem") : Config.t("astrolabe.sort-cpu")); color: Theme.tint(Theme.gold, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                    MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTopSort() } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("astrolabe.activity-header"); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
                Text { anchors.right: parent.right; text: root.refreshLabel(); color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
            }
            Rectangle { anchors { top: actHeader.bottom; topMargin: 6; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                height: 1; color: Qt.rgba(1,1,1,0.07) }

            Column {
                anchors { top: actHeader.bottom; topMargin: 13; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                spacing: 7
                Repeater {
                    model: SystemTelemetry.top.slice(0, Config.astrolabeTopCount)
                    Item {
                        id: actRow
                        width: parent.width; height: 18
                        // re-sort (S / header click) replays a quick row cascade
                        Cascade { id: actCas; index: index; progress: root.sortReveal; lead: 0; beat: 0.05; span: 0.4 }
                        opacity: actCas.p
                        transform: Translate { y: 6 * (1 - actCas.p) }
                        Rectangle { id: pip; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                            width: 6; height: 6; radius: 3; color: Theme.gold }
                        Text { anchors.left: pip.right; anchors.leftMargin: 9; anchors.top: parent.top
                            text: modelData.name; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textSM
                            width: parent.width - 60; elide: Text.ElideRight }
                        Text { anchors.right: parent.right; anchors.top: parent.top
                            text: modelData.pct.toFixed(1) + "%"; color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Theme.textSM; font.weight: Font.Bold }
                        // mini bar (25% CPU fills it)
                        Rectangle { anchors.left: pip.right; anchors.leftMargin: 9; anchors.bottom: parent.bottom
                            width: parent.width - 15; height: 2; radius: 1; color: Qt.rgba(1,1,1,0.06)
                            Rectangle { anchors.left: parent.left; anchors.top: parent.top; height: parent.height; radius: 1
                                width: parent.width * Math.max(0.02, Math.min(1, modelData.pct / 25)); color: Theme.gold } }
                    }
                }
                Text { visible: SystemTelemetry.top.length === 0; text: "…"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
            }
        }

        // ── card detail breakdown (replaces the activity panel when a card is selected) ──
        Rectangle {
            id: detailPanel
            visible: root.selectedKey !== ""
            readonly property var meta: root.cardMeta(root.selectedKey)
            anchors.centerIn: parent
            width: 264; height: detailBody.height + (histBlock.visible ? histBlock.height + 14 : 0) + 52; radius: 12
            color: Qt.rgba(0.031, 0.047, 0.133, 0.94)
            border.color: Qt.rgba(detailPanel.meta.color.r, detailPanel.meta.color.g, detailPanel.meta.color.b, 0.5); border.width: 1
            Rectangle { anchors.fill: parent; anchors.margins: -7; radius: 18; z: -1
                color: Qt.rgba(detailPanel.meta.color.r, detailPanel.meta.color.g, detailPanel.meta.color.b, 0.06) }
            // swallow clicks so tapping the panel doesn't fall through to the close-backdrop
            MouseArea { anchors.fill: parent }

            Item {
                id: detHeader
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 10; leftMargin: 14; rightMargin: 12 }
                height: 18
                Text { anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    text: detailPanel.meta.label; color: detailPanel.meta.color; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
                Text { anchors.centerIn: parent; text: root.selectedKey === "" ? "" : root.metricValue(root.selectedKey)
                    color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "✕"; color: Theme.textSecondary; font.pixelSize: 12
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedKey = "" } }
            }
            Rectangle { anchors { top: detHeader.bottom; topMargin: 7; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                height: 1; color: Qt.rgba(1,1,1,0.07) }

            // body — all blocks overlap at the same origin; only the matching one is visible
            Item {
                id: detailBody
                anchors { top: detHeader.bottom; topMargin: 16; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                height: cpuCol.visible ? cpuCol.height : ramCol.visible ? ramCol.height
                      : swapCol.visible ? swapCol.height : netCol.visible ? netCol.height
                      : diskCol.visible ? diskCol.height : tempCol.visible ? tempCol.height : gaugeCol.height

                // CPU — per-core grid (2 cols, int-model + manual layout: robust vs Repeater positioners)
                Column { id: cpuCol; visible: root.selectedKey === "cpu"; width: parent.width; spacing: 6
                    Text { text: SystemTelemetry.cores.length + Config.t("astrolabe.cpu-cores-sep") + root.avgGhz() + Config.t("astrolabe.cpu-ghz-avg")
                        color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                    Item { width: parent.width; height: Math.ceil(Math.max(1, SystemTelemetry.cores.length)/2) * 19
                        Repeater { model: SystemTelemetry.cores.length
                            StatRow { required property int index
                                property var c: SystemTelemetry.cores[index] || ({ util: 0, freq: 0 })
                                width: (parent.width - 10) / 2
                                x: (index % 2) * (width + 10); y: Math.floor(index / 2) * 19
                                label: "c" + index; value: Math.round(c.util || 0) + "%"
                                frac: (c.util || 0) / 100; tint: root.loadTint(c.util || 0, 60, 85) } }
                    }
                }
                // RAM — usage + swap
                Column { id: ramCol; visible: root.selectedKey === "ram"; width: parent.width; spacing: 7
                    StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.ram-used"); value: SystemTelemetry.usedGb.toFixed(1) + " Go"
                        frac: SystemTelemetry.ramPct/100; tint: root.loadTint(SystemTelemetry.ramPct, 70, 90) }
                    StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.ram-total"); value: SystemTelemetry.ramGb.toFixed(1) + " Go"; frac: 1; tint: Theme.crystal }
                    StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.ram-swap"); value: Math.round(SystemTelemetry.swapPct) + "%"
                        frac: SystemTelemetry.swapPct/100; tint: root.loadTint(SystemTelemetry.swapPct, 10, 50) }
                }
                // SWAP — value + note
                Column { id: swapCol; visible: root.selectedKey === "swap"; width: parent.width; spacing: 8
                    StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.swap-label"); value: Math.round(SystemTelemetry.swapPct) + "%"
                        frac: SystemTelemetry.swapPct/100; tint: root.loadTint(SystemTelemetry.swapPct, 10, 50) }
                    Text { width: parent.width; wrapMode: Text.WordWrap
                        text: SystemTelemetry.swapPct < 1 ? Config.t("astrolabe.swap-none") : Config.t("astrolabe.swap-paging")
                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
                // NET — per interface
                Column { id: netCol; visible: root.selectedKey === "net"; width: parent.width; spacing: 6
                    Repeater { model: SystemTelemetry.net
                        Item { required property var modelData; width: parent.width; height: 26
                            Rectangle { id: nd; anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                width: 7; height: 7; radius: 3.5; color: modelData.up ? Theme.aurora : Qt.rgba(1,1,1,0.2) }
                            Text { anchors { left: nd.right; leftMargin: 8; top: parent.top }
                                text: modelData.iface; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textSM }
                            Text { anchors { left: nd.right; leftMargin: 8; bottom: parent.bottom }
                                text: "↓ " + modelData.rx_mbps.toFixed(1) + "   ↑ " + modelData.tx_mbps.toFixed(1) + " Mb/s"
                                color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS } } }
                    Text { visible: SystemTelemetry.net.length === 0; text: Config.t("astrolabe.net-empty"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
                // DISK — per mount
                Column { id: diskCol; visible: root.selectedKey === "disk"; width: parent.width; spacing: 6
                    Repeater { model: SystemTelemetry.storage
                        StatRow { required property var modelData; width: parent.width; labelW: 70
                            label: modelData.mount; value: modelData.used_pct + "% · " + modelData.cap_gb.toFixed(0) + "G"
                            frac: modelData.used_pct/100; tint: root.loadTint(modelData.used_pct, 80, 95) } }
                }
                // TEMP — every hwmon sensor
                Column { id: tempCol; visible: root.selectedKey === "temp"; width: parent.width; spacing: 4
                    Repeater { model: SystemTelemetry.temps
                        StatRow { required property var modelData; width: parent.width; labelW: 104
                            label: modelData.name; value: root.tempStr(modelData.c)
                            frac: modelData.c/100; tint: root.loadTint(modelData.c, 65, 82) } }
                    Text { visible: SystemTelemetry.temps.length === 0; text: Config.t("astrolabe.temp-empty"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
                // GPU / BAT — value + large sparkline
                Column { id: gaugeCol; visible: root.selectedKey === "gpu" || root.selectedKey === "bat"; width: parent.width; spacing: 8
                    Text { text: (root.selectedKey === "gpu" || root.selectedKey === "bat") ? root.metricValue(root.selectedKey) : ""
                        color: detailPanel.meta.color; font.family: Theme.fontMono; font.pixelSize: 26; font.weight: Font.Bold }
                    CometSparkline { width: parent.width; height: 40; color: detailPanel.meta.color
                        values: (root.selectedKey === "gpu" || root.selectedKey === "bat") ? root.metricHistory(root.selectedKey) : [] }
                    Text { width: parent.width; wrapMode: Text.WordWrap
                        text: root.selectedKey === "bat" && SystemTelemetry.batPct < 0 ? Config.t("astrolabe.bat-none") : Config.t("astrolabe.trend-60s")
                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
            }

            // ── 24h history — fed by HistoryStore's per-minute background sampler ──
            Column {
                id: histBlock
                visible: ["cpu", "ram", "temp", "net"].indexOf(root.selectedKey) >= 0 && Config.astrolabeHistory
                anchors { top: detailBody.bottom; topMargin: 12; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                spacing: 4
                Text {
                    text: Config.t("astrolabe.history-24h")
                    color: Theme.tint(Theme.gold, 0.7)
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: Font.Bold
                }
                Canvas {
                    id: histCanvas
                    width: parent.width; height: 56
                    visible: pts.length >= 5
                    property var pts: (HistoryStore.samples, HistoryStore.series(root.selectedKey))
                    onPtsChanged: requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var col = detailPanel.meta.color
                        var p = pts, W = width, H = height
                        ctx.strokeStyle = "rgba(255,255,255,0.10)"; ctx.lineWidth = 1
                        ctx.beginPath(); ctx.moveTo(0, H - 1); ctx.lineTo(W, H - 1); ctx.stroke()
                        if (!p || p.length < 5) return
                        var now = Date.now() / 1000, span = 86400
                        var vmax = 1
                        for (var i = 0; i < p.length; i++) if (p[i].v > vmax) vmax = p[i].v
                        if (root.selectedKey === "cpu" || root.selectedKey === "ram") vmax = Math.max(vmax, 100)
                        // 6h tick marks
                        ctx.fillStyle = Theme.tint(Theme.cyan, 0.35)
                        for (var k = 0; k <= 4; k++) ctx.fillRect(W * (1 - k * 21600 / span), H - 5, 1, 5)
                        // line, broken on >3min gaps (shell was off)
                        ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.9); ctx.lineWidth = 1.2
                        ctx.beginPath()
                        var started = false, lastT = 0
                        for (var j = 0; j < p.length; j++) {
                            var xx = W * (1 - (now - p[j].t) / span)
                            if (xx < 0) continue
                            var yy = H - 2 - (H - 8) * (p[j].v / vmax)
                            if (!started || p[j].t - lastT > 180) { ctx.moveTo(xx, yy); started = true }
                            else ctx.lineTo(xx, yy)
                            lastT = p[j].t
                        }
                        ctx.stroke()
                        // max label
                        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.7)
                        ctx.font = "8px " + Theme.fontMono
                        ctx.textAlign = "right"
                        ctx.fillText(root.selectedKey === "temp" ? Math.round(vmax) + "°" :
                                     root.selectedKey === "net" ? Math.round(vmax) + "k" : Math.round(vmax) + "%", W - 2, 8)
                    }
                }
                Text {
                    visible: !histCanvas.visible
                    text: Config.t("astrolabe.history-empty")
                    color: Qt.rgba(0.75, 0.82, 1, 0.6); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                }
            }
        }
    }

    // ── inline footer ──
    // eclipse flash — gold ring riding the collapsing rim (close only)
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        glow: root.eclipseGlow
        discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 322; opacity: root.prog
        text: root.selectedKey !== "" ? Config.t("astrolabe.footer-detail")
                                      : Config.t("astrolabe.footer-main")
        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
    }
    }  // scaleWrap
}
