import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Astrolabe — the system monitor on the disc: up to eight figures round the middle, each with its last minute as a comet's tail,
// and one round plate in the middle that shows the busiest programs, the details of a chosen figure, or the question before a program
// is ended. Everything in the middle stands inside the plate's circle, so nothing can lie over a figure.
// Data: SystemTelemetry (scripts/telemetry.sh, live only while open); the last 24 hours: HistoryStore.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:astrolabe"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler {
        target: "astrolabe"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
    }

    Connections {
        target: ModalState
        function onCall(name) { if (name === "astrolabe") root.open() }
        function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "astrolabe" && root.visible) root.close() }
    }

    // called back while it goes: as it was
    function open()   { closeAnim.stop(); eclipseGlow = 0; SystemTelemetry.start(); HistoryStore.load(); ModalState.requestOpen("astrolabe"); if (CarouselManager.styled) prog = 1; if (!visible) { focusIdx = -1; rowIdx = -1; prey = null; selectedKey = "" } begin(visible); visible = true; anim.restart(); keySink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; anim.stop(); teller.stop(); ModalState.released("astrolabe"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    // It opens in turn: the lake, the clock, then what lies on it, its words, last the keys. `tale` runs as long as the clock's own
    // story, everything has its part of it. Closing runs it backwards; called back it goes on from what is seen
    property real tale: 1
    NumberAnimation { id: teller; target: root; property: "tale"; to: 1 }
    function part(a, b) { var t = Math.max(0, Math.min(1, (tale - a) / (b - a))); return 1 - Math.pow(1 - t, 3) }
    function begin(back) {
        if (!back) tale = CarouselManager.styled || !Motion.on ? 1 : 0
        teller.duration = Math.max(1, Math.round((1 - tale) * Motion.clockStoryDur * (Motion.clockStory ? 1 : 0.6))); teller.restart()
    }
    property real prog: 0
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    NumberAnimation { id: anim; target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Motion.easeOpen }
    SequentialAnimation { id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            NumberAnimation { target: root; property: "tale"; to: Motion.shutTo * root.tale; duration: Motion.shutDur }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : 1; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0; SystemTelemetry.stop() } }
    }
    // ── ending a program (scripts/end-program.sh refuses what the desktop stands on) ──
    property var prey: null              // {pid, name, start, part, state: look | ask | wait | stuck | no, why}
    function choose(p) {
        if (hunter.running) return                // still busy with the one before
        prey = { pid: p.pid, name: p.name, pct: p.pct, state: "look" }; hunter.step = "look"; hunter.command = ["bash", hunter.script, "look", "" + p.pid, p.name]; hunter.running = true
    }
    function endPrey(how) { hunter.step = how; hunter.command = ["bash", hunter.script, how, "" + prey.pid, prey.start]; prey = Object.assign({}, prey, { state: "wait" }); hunter.running = true }
    function leavePrey() { if (hunter.running) hunter.running = false; prey = null }
    readonly property string preyText: {
        var p = shownPrey; if (!p) return ""
        var who = p.name + (p.part && p.part.indexOf(p.name) !== 0 && p.name.indexOf(p.part) !== 0 ? " (" + p.part + ")" : "")
        return Config.t("astrolabe.prey-" + (p.state === "no" ? p.why : p.state)).replace("%1", who)
    }
    Process {
        id: hunter
        readonly property string script: Quickshell.shellPath("scripts/end-program.sh")
        property string step: ""
        stdout: StdioCollector { onStreamFinished: {
            var t = text.trim(); if (!root.prey) return
            if (hunter.step === "look") {
                var d; try { d = JSON.parse(t) } catch (e) { root.prey = null; return }
                root.prey = Object.assign({}, root.prey, { start: d.start || "", part: d.part || "", why: d.why, state: d.why ? "no" : "ask" })
            } else if (t === "gone") { SystemTelemetry.gone(root.prey.pid); root.rows = SystemTelemetry.top; root.prey = null }
            else root.prey = Object.assign({}, root.prey, t === "stuck" ? { state: "stuck" } : { state: "no", why: "desktop" })
        } }
    }
    // ── what the plate shows: "" the busiest programs, the key of a figure, or "prey" (the question before ending a program).
    //    It changes in the middle of a short dip, never under the eye. ──
    readonly property string wanted: prey ? "prey" : selectedKey
    property string plateKey: ""
    property real plateP: 1
    onWantedChanged: { hintTurns = hintOf(wanted) !== hintOf(plateKey); if (selectedKey !== "") rowIdx = -1; if (Motion.on && visible && prog > 0.9) plateTurn.restart(); else { plateTurn.stop(); plateKey = wanted; plateP = 1 } }
    property bool hintTurns: false       // the line at the foot goes with the plate, if it will say something else
    function hintOf(key) { return "astrolabe.footer-" + (key === "" ? (Config.astrolabeActivity ? "main" : "plain") : key === "prey" ? "prey" : "detail") }
    SequentialAnimation { id: plateTurn
        NumberAnimation { target: root; property: "plateP"; to: 0; duration: 110; easing.type: Easing.InOutSine }
        ScriptAction { script: root.plateKey = root.wanted }
        NumberAnimation { target: root; property: "plateP"; to: 1; duration: Motion.pace(220); easing.type: Easing.OutCubic }
    }
    // the question, too, says the next thing in the middle of a dip; its words stay while it goes
    property var shownPrey: null
    property real askP: 1
    onPreyChanged: {
        if (!prey) return
        if (Motion.on && plateKey === "prey" && plateP > 0.5 && shownPrey && shownPrey.state !== prey.state) askTurn.restart()
        else { askTurn.stop(); shownPrey = prey; askP = 1 }
    }
    SequentialAnimation { id: askTurn
        NumberAnimation { target: root; property: "askP"; to: 0; duration: 90; easing.type: Easing.InOutSine }
        ScriptAction { script: if (root.prey) root.shownPrey = root.prey }
        NumberAnimation { target: root; property: "askP"; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }
    // ── choosing in the list of programs. While somebody does, its rows keep their places: what is pointed at does not become another one ──
    property var rows: []
    property int rowIdx: -1              // under the pointer, or chosen by keys
    property int answer: -1              // in the question: 0 end it, 1 leave it, -1 no key was used
    function keepRows() {
        var now = SystemTelemetry.top
        rows = !aiming.running || !rows.length ? now : rows.map(function(p) { for (var i = 0; i < now.length; i++) if (now[i].pid === p.pid) return now[i]; return p })
    }
    Timer { id: aiming; interval: 3000; onTriggered: root.keepRows() }
    function stepRow(d) {
        var n = Math.min(rows.length, Math.max(1, Config.astrolabeTopCount)); if (!n) return
        focusIdx = -1; aiming.restart(); rowIdx = rowIdx < 0 ? (d > 0 ? 0 : n - 1) : (rowIdx + d + n) % n
    }

    // ── the eight metric cards (angle in screen degrees, 0°=right, +clockwise) ──
    readonly property var cards: [
        { key: "cpu",  label: Config.t("astrolabe.card-cpu"),     ang: -130, color: "gold" },
        { key: "ram",  label: Config.t("astrolabe.card-ram"), ang: -95,  color: "crystal" },
        { key: "swap", label: Config.t("astrolabe.card-swap"),    ang: -60,  color: "magenta" },
        { key: "net",  label: Config.t("astrolabe.card-net"),  ang: -28,  color: "aurora" },
        { key: "disk", label: Config.t("astrolabe.card-disk"),  ang:  35,  color: "rose" },
        { key: "temp", label: Config.t("astrolabe.card-temp"),    ang:  92,  color: "starlight" },
        { key: "gpu",  label: Config.t("astrolabe.card-gpu"),     ang: 130,  color: "aurora" },
        { key: "bat",  label: Config.t("astrolabe.card-bat"),    ang: 165,  color: "starlight" }
    ]
    readonly property var constellations: [
        { label: Config.t("astrolabe.group-system"),            color: "gold",      ang: -45, keys: ["cpu","ram","swap"] },
        { label: Config.t("astrolabe.group-io"),  color: "aurora",    ang:  60, keys: ["net","disk"] },
        { label: Config.t("astrolabe.group-hardware"),           color: "starlight", ang: 160, keys: ["temp","gpu","bat"] }
    ]
    // a module is shown unless disabled in Config; the battery card also auto-hides on a
    // machine with no battery when astrolabeHideBattery is on.
    function moduleOn(key) {
        var m = Config.astrolabeModules || ({})
        if (key === "bat" && Config.astrolabeHideBattery && SystemTelemetry.batPct < 0) return false
        return m[key] !== false
    }
    // enabled cards, distributed EVENLY around the ring (half-step offset from
    // 12 o'clock so the top stays clear). Hand-tuned angles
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
        leavePrey()
        selectedKey = (selectedKey === key ? "" : key)
        if (selectedKey !== "")
            for (var i = 0; i < activeCards.length; i++) if (activeCards[i].key === key) { focusIdx = i; break }
    }
    // the next figure; with details open they follow, so the hand and the plate always speak of the same one
    function stepCard(d) {
        var n = activeCards.length; if (!n) return
        rowIdx = -1; focusIdx = focusIdx < 0 ? (d > 0 ? 0 : n - 1) : (focusIdx + d + n) % n
        if (selectedKey !== "") { leavePrey(); selectedKey = activeCards[focusIdx].key }
    }
    function cardMeta(key) { for (var i = 0; i < cards.length; i++) if (cards[i].key === key) return cards[i]; return { label: "", color: "gold" } }
    function tempStr(c) { return Config.astrolabeTempUnit === "fahrenheit" ? Math.round(c*9/5+32) + "°F" : Math.round(c) + "°C" }
    function loadTint(v, warn, crit) { return v >= crit ? Theme.rose : (v >= warn ? Theme.gold : Theme.aurora) }
    function avgGhz() { var cs = SystemTelemetry.cores, s = 0; for (var i = 0; i < cs.length; i++) s += (cs[i].freq || 0); return cs.length ? (s/cs.length/1000).toFixed(1) : "0.0" }

    // network, given in Mb/s: 4.2 Mb/s, 87 Mb/s, 1.2 Gb/s
    function rate(v) { return v < 9.95 ? v.toFixed(1) : v < 999.5 ? "" + Math.round(v) : (v / 1000).toFixed(1) }
    function rateUnit(v) { return v < 999.5 ? "Mb/s" : "Gb/s" }
    readonly property real netAll: SystemTelemetry.netDown + SystemTelemetry.netUp
    // a mount point's name short enough for a row: what tells it from the others is at its end
    function mountName(m) { return m.length > 11 ? m.slice(m.lastIndexOf("/") + 1) : m }
    function capacity(gb) { return gb >= 1000 ? (gb / 1024).toFixed(1) + "T" : gb.toFixed(0) + "G" }
    // one row per kind of device (the warmest of several), always in this order: nothing changes its place while one reads
    readonly property var sensors: {
        var known = ["cpu", "nvidia", "amd", "intel", "drive", "ram", "chipset", "board", "lan", "wifi", "battery"], high = {}, other = []
        ;(SystemTelemetry.temps || []).forEach(function(x) { if (high[x.name] === undefined && known.indexOf(x.name) < 0) other.push(x.name); high[x.name] = Math.max(high[x.name] || 0, x.c) })
        return known.concat(other).filter(function(k) { return high[k] !== undefined }).map(function(k) { return { name: known.indexOf(k) >= 0 ? Config.t("astrolabe.sensor-" + k) : k, c: high[k] } })
    }
    // how much of a moon's rim is lit
    function metricPart(key) {
        if (!SystemTelemetry.known) return 0
        var T = SystemTelemetry, v = ({ cpu: T.cpuPct, ram: T.ramPct, swap: T.swapPct, disk: T.diskPct, temp: T.cpuTemp, gpu: T.gpuPct, bat: T.batPct })[key] || 0
        return Math.max(0, Math.min(1, v / 100))
    }
    // metric → display string / history buffer / threshold colour
    function metricValue(key) {
        var T = SystemTelemetry
        if (!T.known) return "—"
        if (key === "cpu")  return Math.round(T.cpuPct) + "%"
        if (key === "ram")  return Math.round(T.ramPct) + "%"
        if (key === "swap") return Math.round(T.swapPct) + "%"
        if (key === "net")  return root.rate(root.netAll)      // its unit stands beside it
        if (key === "disk") return T.diskPct < 0 ? "—" : Math.round(T.diskPct) + "%"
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
        if (!T.known) return Theme.moonstone
        if (key === "cpu")  return lv(T.cpuPct, 70, 90)
        if (key === "ram")  return lv(T.ramPct, 70, 90)
        if (key === "swap") return lv(T.swapPct, 10, 50)
        if (key === "disk") return lv(T.diskPct, 80, 95)
        if (key === "temp") return lv(T.cpuTemp, 70, 85)
        if (key === "gpu" && Config.astrolabeColorLoad && T.gpuPct >= 0) return lv(T.gpuPct, 70, 90)
        if (key === "net" && Config.astrolabeColorLoad) return lv(root.netAll, 5, 50)
        if (key === "bat" && T.batPct >= 0) return T.batPct < 10 ? Theme.rose : (T.batPct < 30 ? Theme.gold : Theme.moonstone)
        return Theme.moonstone   // net, gpu, no-battery — informational (unless colour-by-load is on)
    }
    // poll-rate badge for the activity-panel header (0.5s → 2Hz, 2s → 0.5Hz, …)
    function refreshLabel() {
        var hz = 1 / Config.astrolabeRefresh
        return (hz % 1 === 0 ? hz : hz.toFixed(1)) + "Hz"
    }
    // the other order of the program list: SystemTelemetry asks for it, and its rows come with their heading
    function toggleTopSort() { Config.astrolabeTopSort = (Config.astrolabeTopSort === "mem" ? "cpu" : "mem") }
    // re-sort replays a quick cascade on the activity rows (sortReveal drives actCas)
    property real sortReveal: 1
    Connections {
        target: SystemTelemetry
        function onTopChanged() { root.keepRows() }
        function onTopByChanged() { root.rows = SystemTelemetry.top; if (Motion.on && root.visible) { sortRevealAnim.stop(); root.sortReveal = 0; sortRevealAnim.restart() } }
    }
    NumberAnimation { id: sortRevealAnim; target: root; property: "sortReveal"; from: 0; to: 1; duration: Motion.pace(300); easing.type: Easing.Linear }

    // ════════ inline components ════════
    // the last minute as a comet's tail. The scale is fixed (percent: 0 to 100), so a steady 90 % lies high and a small wobble stays small;
    // `lo` = `hi`: from nothing to the highest value seen
    component CometSparkline: Item {
        id: comet
        property var values: []
        property color color: Theme.gold
        property real lo: 0
        property real hi: 100
        property real head: 3.4                    // the star at its end
        Canvas {
            readonly property real fine: Math.max(1, scaleWrap.scale)      // drawn as large as it is shown
            width: parent.width * fine; height: parent.height * fine; scale: 1 / fine; transformOrigin: Item.TopLeft
            readonly property var redraw: [comet.values, comet.color, comet.lo, comet.hi, width, height]
            onRedrawChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset(); ctx.scale(fine, fine)
                var v = comet.values || [], n = v.length, c = comet.color, h = comet.head
                if (!n) return
                var lo = comet.lo, hi = comet.hi > lo ? comet.hi : Math.max(1, Math.max.apply(null, v)) * 1.05
                // it grows out of the right side, then draws together until a whole minute stands there
                var W = comet.width - 2 * h, H = comet.height - 2 * h, step = W / (Math.max(20, n) - 1), pts = []
                for (var i = 0; i < n; i++) pts.push({ x: h + W - (n - 1 - i) * step, y: h + H - Math.max(0, Math.min(1, (v[i] - lo) / (hi - lo))) * H })
                for (var a = 0; a < n - 1; a++) {
                    var f = (a + 1) / n
                    ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.03 + 0.16 * f)
                    ctx.beginPath(); ctx.moveTo(pts[a].x, comet.height); ctx.lineTo(pts[a].x, pts[a].y); ctx.lineTo(pts[a + 1].x, pts[a + 1].y); ctx.lineTo(pts[a + 1].x, comet.height); ctx.closePath(); ctx.fill()
                    ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.30 + 0.62 * f); ctx.lineWidth = f < 0.6 ? 1 : 1.6
                    ctx.beginPath(); ctx.moveTo(pts[a].x, pts[a].y); ctx.lineTo(pts[a + 1].x, pts[a + 1].y); ctx.stroke()
                }
                var last = pts[n - 1]
                ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.55); ctx.beginPath(); ctx.arc(last.x, last.y, h, 0, 2 * Math.PI); ctx.fill()
                ctx.fillStyle = Theme.moonstone; ctx.beginPath(); ctx.arc(last.x, last.y, h * 0.47, 0, 2 * Math.PI); ctx.fill()
            }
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
        width: crown.lake ? 78 : 92; height: crown.lake ? 78 : 58
        // on the lake: a small moon of glass whose rim is the gauge
        HouseMoon { visible: crown.lake; anchors.centerIn: parent; radius: 36; chosen: mc.focused || mc.selected; sel: chosen ? 1 : area.containsMouse ? 0.45 : 0; unit: scaleWrap.scale; accent: Theme.tint(mc.cardColor, 0.20); outward: mc.outward }
        property real outward: 0
        readonly property real part: root.metricPart(mc.mkey)
        readonly property real from: mkey === "temp" ? 20 : 0
        readonly property real upTo: mkey === "net" ? 0 : 100
        property real shown: part
        Behavior on shown { enabled: Motion.on; NumberAnimation { duration: Motion.pace(700); easing.type: Easing.InOutSine } }
        Shape { visible: crown.lake && mc.shown > 0; anchors.centerIn: parent; width: 90; height: 90; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: mc.cardColor; strokeWidth: 2.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 45; centerY: 45; radiusX: 32; radiusY: 32; startAngle: -90; sweepAngle: 360 * mc.shown } } }
        Column { visible: crown.lake; anchors.centerIn: parent; spacing: 1
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: mc.label; color: mc.cardColor; font.family: Theme.fontSans; font.pixelSize: Math.min(9, Theme.textXS); font.weight: Font.Bold; font.letterSpacing: 0.4 }
            // the network's unit has a fixed place, its figure ends before it
            Item { readonly property bool pair: mc.mkey === "net" && SystemTelemetry.known; anchors.horizontalCenter: parent.horizontalCenter; width: 50; height: moonValue.height
                Text { id: moonValue; x: parent.pair ? 28 - width : (parent.width - width) / 2; textFormat: Text.PlainText; text: root.metricValue(mc.mkey); color: root.valueColor(mc.mkey); font.family: Theme.fontMono; font.pixelSize: Theme.textMD; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                Text { visible: parent.pair; x: 30; anchors.baseline: moonValue.baseline; textFormat: Text.PlainText; text: root.rateUnit(root.netAll); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Math.min(9, Theme.textXS) } }
            CometSparkline { anchors.horizontalCenter: parent.horizontalCenter; width: 36; height: 13; head: 2.3; lo: mc.from; hi: mc.upTo; values: root.metricHistory(mc.mkey); color: mc.cardColor } }
        // soft colour halo
        Rectangle {
            visible: !crown.lake; anchors.fill: parent; anchors.margins: -6; radius: 13
            color: Qt.rgba(mc.cardColor.r, mc.cardColor.g, mc.cardColor.b, (mc.focused || mc.selected) ? 0.30 : 0.13)
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 160 } }
        }
        Rectangle {
            visible: !crown.lake; anchors.fill: parent; radius: 6
            color: Theme.tint(Theme.ink, 0.92)
            border.width: (mc.focused || mc.selected) ? 2 : 1
            border.color: mc.selected ? Theme.moonstone : (mc.focused ? Theme.gold : mc.cardColor)
            Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 140 } }
            Column {
                anchors.fill: parent; anchors.topMargin: 6; anchors.bottomMargin: 5; spacing: 1
                Text { textFormat: Text.PlainText; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: mc.label
                    color: mc.cardColor; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 0.5 }
                Text { textFormat: Text.PlainText; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.metricValue(mc.mkey) + (mc.mkey === "net" && SystemTelemetry.known ? " " + root.rateUnit(root.netAll) : "")
                    color: root.valueColor(mc.mkey); font.family: Theme.fontMono; font.pixelSize: Theme.textMD; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                CometSparkline { width: parent.width - 12; anchors.horizontalCenter: parent.horizontalCenter
                    height: 14; head: 2.6; lo: mc.from; hi: mc.upTo; values: root.metricHistory(mc.mkey); color: mc.cardColor }
            }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onEntered: if (root.selectedKey === "") root.focusIdx = mc.idx      // with details open the hand stays with them
            onClicked: root.toggleSelect(mc.mkey) }
    }

    // a compact "label ▬▬▬ value" row for the detail breakdowns (cores / mounts / sensors)
    component StatRow: Item {
        id: sr
        property string label: ""; property string value: ""; property real frac: 0
        property color tint: Theme.gold; property real labelW: 26; property int size: Theme.textXS
        width: 110; height: 15
        Text { textFormat: Text.PlainText; id: srl; width: sr.labelW; anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: sr.label; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: sr.size; elide: Text.ElideMiddle }
        Text { textFormat: Text.PlainText; id: srv; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: sr.value; color: sr.tint; font.family: Theme.fontMono; font.pixelSize: sr.size; font.weight: Font.Bold; font.features: { "tnum": 1 } }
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
            if (e.key === Qt.Key_Escape) { if (root.prey) root.leavePrey(); else if (root.selectedKey !== "") root.selectedKey = ""; else root.close(); e.accepted = true }
            else if (root.prey && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].indexOf(e.key) >= 0) {
                if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) root.answer = e.key === Qt.Key_Left ? 0 : 1
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.answer === 0 && endIt.visible) endIt.act(); else if (root.answer >= 0 && leaveIt.visible) leaveIt.act() }
                e.accepted = true
            }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.wanted === "" && root.rowIdx >= 0 && root.rowIdx < root.rows.length) { root.choose(root.rows[root.rowIdx]); root.answer = 1 } else if (root.focusIdx >= 0 && root.focusIdx < root.activeCards.length) root.toggleSelect(root.activeCards[root.focusIdx].key); e.accepted = true }
            else if (root.wanted === "" && Config.astrolabeActivity && (e.key === Qt.Key_Down || e.key === Qt.Key_Up)) { root.stepRow(e.key === Qt.Key_Down ? 1 : -1); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { root.stepCard(1); e.accepted = true }
            else if (e.key === Qt.Key_Left  || e.key === Qt.Key_Up)   { root.stepCard(-1); e.accepted = true }
            else if (e.key === Qt.Key_S) { if (root.wanted === "") root.toggleTopSort(); e.accepted = true }
        }
    }

    // everything below scales together as one unit (per-menu scale)
    DiscVeil {
        id: veil; menu: "astrolabe"; shown: root.visible; prog: root.prog; closing: closeAnim.running; zoom: Theme.discScale("astrolabe", root.height)
        DiscCrown { id: crown; host: veil; plate: 142; choice: root.focusIdx >= 0 && root.focusIdx < root.activeCards.length ? root.activeCards[root.focusIdx].ang + 90 : -1 }
    Item {
        id: scaleWrap
        anchors.fill: parent; scale: veil.zoom
        opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

    // ── title (hostname) + subtitle (uptime) ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 - 294 - height   // sits on the rim, whatever the text size
        spacing: 2; opacity: root.prog * root.part(0.36, 0.50) * veil.clear(0)
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: SystemTelemetry.host
            color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight }
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter
            text: (Config.t("astrolabe.uptime-prefix") + (SystemTelemetry.uptime || "—").replace(/(\d)j/, "$1" + Config.t("astrolabe.uptime-day"))).toUpperCase()
            color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 2
            SoftShade {} }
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
        scale: (0.94 + root.prog*0.06) * Motion.grow(root.prog, closeAnim.running)
        opacity: root.prog
        // pointer-depth parallax — the disc drifts a touch opposite the cursor
        transform: [
            Translate { x: Dial.leanX; y: Dial.leanY },
            // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
            Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
        ]
        function ax(r, a) { return cR + r * Math.cos(a * Math.PI/180) }
        function ay(r, a) { return cR + r * Math.sin(a * Math.PI/180) }

        // decorative guide rings
        Repeater {
            model: [120, 192]
            Rectangle { visible: !crown.lake; anchors.centerIn: parent; width: modelData*2; height: width; radius: width
                color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
        }
        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor; visible: !crown.lake }
        // outer gold rim
        Rectangle { visible: !crown.lake && decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258
            color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
        // rotating tick ring (clock-face: major every 30°) — baked as one image
        // (build-ui-assets.py astrolabe-ticks; replaces 72 per-frame transforms)
        Image {
            visible: Config.astrolabeTickRing && !crown.lake
            anchors.centerIn: parent; width: 516; height: 516
            source: Config.assetUrl("ui/astrolabe-ticks.png")
            sourceSize: Qt.size(1032, 1032)
            smooth: true; asynchronous: true
            RotationAnimation on rotation { running: root.visible && Config.astrolabeTickRing && !crown.lake && Config.animations; loops: Animation.Infinite; from: 0; to: 360; duration: 90000 }
        }

        // faint dotted lines connecting cards within each constellation
        Canvas {
            id: linkCanvas
            anchors.fill: parent
            visible: Config.astrolabeLinks && !crown.lake
            Connections { target: root
                function onProgChanged() { linkCanvas.requestPaint() }
                function onActiveConstellationsChanged() { linkCanvas.requestPaint() }
            }
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset(); ctx.setLineDash([1.5, 5]); ctx.lineWidth = 1
                for (var c = 0; c < root.activeConstellations.length; c++) {
                    var grp = root.activeConstellations[c], col = Theme.hue(grp.color)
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

        // ── the metric cards (enabled modules only) ──
        Repeater {
            model: root.activeCards
            MetricCard {
                outward: modelData.ang + 90; mkey: modelData.key; label: modelData.label; cardColor: Theme.hue(modelData.color); idx: index
                // staggered reveal: each card rises into its constellation seat on its beat
                property real rp: root.part(0.14 + index * 0.03, 0.36 + index * 0.03)
                x: disc.ax(192 * (0.88 + 0.12 * rp), modelData.ang) - width/2
                y: disc.ay(192 * (0.88 + 0.12 * rp), modelData.ang) - height/2
                opacity: rp
                scale: 0.8 + 0.2 * rp
            }
        }

        // ── the plate in the middle ──
        Item {
            id: plate
            anchors.centerIn: parent; width: 284; height: 284
            readonly property var meta: root.cardMeta(root.plateKey)
            readonly property bool detail: root.plateKey !== "" && root.plateKey !== "prey"
            // how wide a block may be that reaches from y0 to y1 (from the top of the plate) and stays inside its circle
            function room(y0, y1) { var far = Math.max(Math.abs(y0 - 142), Math.abs(y1 - 142)); return Math.min(208, 2 * Math.sqrt(Math.max(0, 17956 - far * far))) }
            // the lake's clock has the plate already
            Rectangle { visible: !crown.lake; anchors.centerIn: parent; width: 270; height: 270; radius: 135; color: Theme.tint(Theme.ink, 0.92); border.width: 1; border.color: Theme.tint(plate.detail ? Theme.hue(plate.meta.color) : Theme.gold, 0.40) }
            MouseArea { anchors.fill: parent; enabled: root.plateKey !== "" || Config.astrolabeActivity }      // a click beside a row does not close the menu

            // the busiest programs
            Item {
                id: busy
                anchors.fill: parent; opacity: root.plateP * root.part(0.50, 0.64); visible: root.plateKey === "" && Config.astrolabeActivity
                readonly property int count: Math.max(1, Config.astrolabeTopCount)
                readonly property real rowH: Math.min(27, 162 / count)
                readonly property real start: 142 - (40 + count * rowH) / 2 - 3
                readonly property real listY: start + 40
                readonly property real wide: plate.room(listY, listY + count * rowH)
                readonly property real most: root.rows.reduce(function(m, p) { return Math.max(m, p.pct) }, 5)
                Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; y: busy.start; text: Config.t("astrolabe.activity-header"); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; y: busy.start + 17; spacing: 12
                    Repeater {
                        model: ["cpu", "mem"]
                        Text { textFormat: Text.PlainText
                            readonly property bool on: SystemTelemetry.topBy === modelData
                            text: Config.t("astrolabe.sort-" + modelData); color: on ? Theme.moonstone : orderArea.containsMouse ? Theme.gold : Theme.textSecondary
                            font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: on ? Font.Bold : Font.Normal
                            Rectangle { visible: parent.on; anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom } width: parent.width; height: 1; color: Theme.gold }
                            MouseArea { id: orderArea; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!parent.on) root.toggleTopSort() } } }
                    Text { textFormat: Text.PlainText; text: root.refreshLabel(); color: Theme.tint(Theme.cyan, 0.6); font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                }
                // one light for the chosen row; it glides from one to the next
                Rectangle { id: rowLight; property int at: 0; x: 138 - busy.wide / 2; y: busy.listY + at * busy.rowH; width: busy.wide + 8; height: busy.rowH; radius: 6; color: Theme.tint(Theme.gold, 0.13); opacity: root.rowIdx >= 0 ? 1 : 0
                    Connections { target: root; function onRowIdxChanged() { if (root.rowIdx >= 0) { rowGlide.enabled = Motion.on && rowLight.opacity > 0.1; rowLight.at = root.rowIdx } } }
                    Behavior on y { id: rowGlide; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } } }
                TextMetrics { id: pctRoom; text: "88.8%"; font { family: Theme.fontMono; pixelSize: Math.min(Theme.textSM, busy.rowH - 3); weight: Font.Bold; features: { "tnum": 1 } } }
                Repeater {
                    model: busy.count
                    Item {
                        id: actRow
                        readonly property var p: root.rows[index] || null
                        visible: p !== null
                        x: 142 - width / 2; y: busy.listY + index * busy.rowH; width: busy.wide; height: busy.rowH
                        // another order replays a quick row cascade
                        Cascade { id: actCas; index: actRow.index; progress: root.sortReveal; lead: 0; beat: 0.05; span: 0.4 }
                        required property int index
                        opacity: actCas.p
                        transform: Translate { y: 6 * (1 - actCas.p) }
                        Rectangle { id: pip; anchors { left: parent.left; verticalCenter: actName.verticalCenter } width: 5; height: 5; radius: 2.5; color: Theme.gold }
                        Text { id: actName; textFormat: Text.PlainText; anchors { left: pip.right; leftMargin: 9; right: actPct.left; rightMargin: 8 }
                            y: (parent.height - height) / 2 - (mini.visible ? 1.5 : 0)
                            text: actRow.p ? actRow.p.name : ""; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Math.min(Theme.textSM, busy.rowH - 3); elide: Text.ElideRight }
                        Text { id: actPct; textFormat: Text.PlainText; anchors { right: parent.right; verticalCenter: actName.verticalCenter } width: Math.max(implicitWidth, pctRoom.advanceWidth); horizontalAlignment: Text.AlignRight; font.features: { "tnum": 1 }
                            text: actRow.p ? actRow.p.pct.toFixed(1) + "%" : ""; color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: actName.font.pixelSize; font.weight: Font.Bold }
                        // beside the first one of the list
                        Rectangle { id: mini; visible: busy.rowH >= 24; anchors { left: actName.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 } height: 2; radius: 1; color: Qt.rgba(1,1,1,0.06)
                            Rectangle { height: parent.height; radius: 1; color: Theme.gold; width: parent.width * Math.max(0.02, Math.min(1, (actRow.p ? actRow.p.pct : 0) / busy.most))
                                Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutSine } } } }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onPositionChanged: aiming.restart(); onEntered: root.rowIdx = actRow.index; onExited: if (root.rowIdx === actRow.index) root.rowIdx = -1
                            onClicked: if (actRow.p) { root.choose(actRow.p); root.answer = -1 } }
                    }
                }
                Text { visible: root.rows.length === 0; anchors.centerIn: parent; text: "…"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
            }

            // one program out of that list: what it is, and the way to end it
            Column {
                anchors.horizontalCenter: parent.horizontalCenter; y: 74; width: 196; spacing: 11
                opacity: root.plateP * root.part(0.50, 0.64); visible: root.plateKey === "prey"
                Item { width: parent.width; height: preyName.height
                    Text { id: preyName; textFormat: Text.PlainText; anchors { left: parent.left; right: preyPct.left; rightMargin: 8 } text: root.shownPrey ? root.shownPrey.name : ""; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textMD; elide: Text.ElideRight }
                    Text { id: preyPct; textFormat: Text.PlainText; anchors { right: parent.right; baseline: preyName.baseline } text: root.shownPrey && root.shownPrey.pct !== undefined ? root.shownPrey.pct.toFixed(1) + "%" : ""; color: Theme.gold; font.family: Theme.fontMono; font.pixelSize: Theme.textSM; font.weight: Font.Bold } }
                Rectangle { width: parent.width; height: 1; color: Theme.tint(Theme.rose, 0.45) }
                Text { textFormat: Text.PlainText; width: parent.width; height: Theme.textXS * 4.2; wrapMode: Text.Wrap; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; text: root.preyText; opacity: root.askP }
                Item { width: parent.width; height: leaveIt.height; opacity: root.askP
                    readonly property string state: root.shownPrey ? root.shownPrey.state : ""
                    Row { id: answers; anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                        SelButton { id: endIt; readonly property bool force: parent.parent.state === "stuck"; visible: force || parent.parent.state === "ask"; size: 22; tint: Theme.rose; on: force; label: Config.t(force ? "astrolabe.force" : "astrolabe.end"); onAct: if (root.prey && !hunter.running) root.endPrey(force ? "force" : "end") }
                        SelButton { id: leaveIt; visible: parent.parent.state !== "wait"; size: 22; quiet: true; label: Config.t("astrolabe.leave"); onAct: root.leavePrey() } }
                    Rectangle { readonly property Item near: root.answer === 0 && endIt.visible ? endIt : leaveIt; visible: root.answer >= 0 && leaveIt.visible; x: answers.x + near.x - 3; y: -3; width: near.width + 6; height: near.height + 6; radius: Theme.radiusTab + 3; color: "transparent"; border.color: Theme.gold
                        Behavior on x { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                        Behavior on width { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } } } }
            }

            // the details of one figure
            Item {
                id: details
                anchors.fill: parent; opacity: root.plateP * root.part(0.50, 0.64); visible: plate.detail
                readonly property string key: plate.detail ? root.plateKey : ""
                Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; y: 25; text: plate.meta.label; color: Theme.hue(plate.meta.color); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1 }
                Text { textFormat: Text.PlainText; anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.top; verticalCenterOffset: 54 }
                    text: details.key === "net" ? "↓ " + root.rate(SystemTelemetry.netDown) + " " + root.rateUnit(SystemTelemetry.netDown) + "   ↑ " + root.rate(SystemTelemetry.netUp) + " " + root.rateUnit(SystemTelemetry.netUp) : root.metricValue(details.key)
                    color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: details.key === "net" ? Theme.textXS : Theme.cfs(17); font.weight: Font.Bold; font.features: { "tnum": 1 } }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 71; width: 120; height: 1; color: Theme.tint(Theme.hue(plate.meta.color), 0.35) }

                Column {
                    id: body
                    anchors.horizontalCenter: parent.horizontalCenter; width: 208; spacing: 8
                    y: 78 + Math.max(0, 164 - height) / 2
                    // a list that reaches far down has to be narrower
                    component Rows: Column { anchors.horizontalCenter: parent.horizontalCenter; width: children.length > 7 ? 186 : 208; spacing: 3 }

                    // CPU: every core as a bar
                    Text { visible: details.key === "cpu"; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: SystemTelemetry.cores.length + Config.t("astrolabe.cpu-cores-sep") + root.avgGhz() + Config.t("astrolabe.cpu-ghz-avg")
                        color: Theme.tint(Theme.cyan, 0.8); font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.features: { "tnum": 1 } }
                    Item { visible: details.key === "cpu"; width: 200; height: 40; anchors.horizontalCenter: parent.horizontalCenter
                        readonly property int n: Math.max(1, SystemTelemetry.cores.length)
                        readonly property real step: width / n
                        Repeater { model: details.key === "cpu" ? parent.n : 0
                            Rectangle {
                                readonly property real load: (SystemTelemetry.cores[index] || { util: 0 }).util
                                x: index * parent.step + (parent.step - width) / 2; width: Math.min(9, parent.step * 0.62); height: parent.height; radius: Math.min(2, width / 2); color: Qt.rgba(1, 1, 1, 0.07)
                                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } radius: parent.radius; height: Math.max(2, parent.height * parent.load / 100); color: root.loadTint(parent.load, 60, 85)
                                    Behavior on height { enabled: Motion.on; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutSine } } } } } }
                    // memory
                    Rows { visible: details.key === "ram"
                        StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.ram-used"); value: SystemTelemetry.usedGb.toFixed(1) + (Config.uiLocale === "fr" ? " Go" : " GB"); frac: SystemTelemetry.ramPct/100; tint: root.loadTint(SystemTelemetry.ramPct, 70, 90) }
                        StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.ram-total"); value: SystemTelemetry.ramGb.toFixed(1) + (Config.uiLocale === "fr" ? " Go" : " GB"); frac: 1; tint: Theme.crystal }
                        StatRow { width: parent.width; labelW: 64; label: Config.t("astrolabe.ram-swap"); value: Math.round(SystemTelemetry.swapPct) + "%"; frac: SystemTelemetry.swapPct/100; tint: root.loadTint(SystemTelemetry.swapPct, 10, 50) } }
                    // swap
                    Text { visible: details.key === "swap"; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; width: 180; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                        text: SystemTelemetry.swapPct < 1 ? Config.t("astrolabe.swap-none") : Config.t("astrolabe.swap-paging"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                    // network: the three busiest
                    Rows { visible: details.key === "net"
                        id: nets
                        readonly property var list: details.key !== "net" ? [] : (SystemTelemetry.net || []).slice().sort(function(a, b) { return (b.up - a.up) || (b.rx_mbps + b.tx_mbps) - (a.rx_mbps + a.tx_mbps) })
                        Repeater { model: Math.min(3, nets.list.length)
                            Item { readonly property var it: nets.list[index] || { iface: "", rx_mbps: 0, tx_mbps: 0, up: false }
                                width: 208; height: 17
                                Rectangle { id: nd; anchors { left: parent.left; verticalCenter: parent.verticalCenter } width: 6; height: 6; radius: 3; color: parent.it.up ? Theme.aurora : Qt.rgba(1,1,1,0.2) }
                                Text { textFormat: Text.PlainText; anchors { left: nd.right; leftMargin: 7; right: netSpeed.left; rightMargin: 6; verticalCenter: parent.verticalCenter } text: parent.it.iface; elide: Text.ElideMiddle; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                                Text { id: netSpeed; textFormat: Text.PlainText; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    text: "↓" + root.rate(parent.it.rx_mbps) + (parent.it.rx_mbps < 999.5 ? "" : "G") + " ↑" + root.rate(parent.it.tx_mbps) + (parent.it.tx_mbps < 999.5 ? "" : "G"); color: Theme.tint(Theme.cyan, 0.8); font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.features: { "tnum": 1 } } } }
                        Text { visible: nets.list.length > 3; textFormat: Text.PlainText; text: "+ " + (nets.list.length - 3); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                        Text { visible: details.key === "net" && SystemTelemetry.net.length === 0; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("astrolabe.net-empty"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS } }
                    // disks
                    Rows { visible: details.key === "disk"
                        id: disks
                        readonly property int all: SystemTelemetry.storage.length
                        width: all > 6 ? 186 : 208
                        Repeater { model: details.key === "disk" ? (disks.all > 8 ? 7 : disks.all) : 0
                            StatRow { readonly property var it: SystemTelemetry.storage[index] || { mount: "", used_pct: 0, cap_gb: 0 }
                                width: disks.width; labelW: 74; label: root.mountName(it.mount); value: it.used_pct + "% · " + root.capacity(it.cap_gb); frac: it.used_pct/100; tint: root.loadTint(it.used_pct, 80, 95) } }
                        Text { visible: details.key === "disk" && disks.all === 0; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("astrolabe.disk-empty"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                        Text { visible: disks.all > 8; textFormat: Text.PlainText; text: "+ " + (disks.all - 7); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.textXS } }
                    // temperatures
                    Rows { visible: details.key === "temp"
                        id: heat; spacing: 0
                        readonly property int all: root.sensors.length
                        readonly property real rowH: Math.min(16, 98 / Math.max(1, Math.min(8, all)))      // eight of them have room above the last 24 hours
                        Repeater { model: details.key === "temp" ? (heat.all > 8 ? 7 : heat.all) : 0
                            StatRow { readonly property var it: root.sensors[index] || { name: "", c: 0 }
                                height: heat.rowH; size: Math.min(Theme.textXS, heat.rowH - 1.5); width: 208; labelW: 108; label: it.name; value: root.tempStr(it.c); frac: it.c/100; tint: root.loadTint(it.c, 65, 82) } }
                        Text { visible: heat.all > 8; textFormat: Text.PlainText; height: heat.rowH; verticalAlignment: Text.AlignVCenter; text: "+ " + (heat.all - 7); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Math.min(Theme.textXS, heat.rowH - 1.5) }
                        Text { visible: details.key === "temp" && root.sensors.length === 0; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("astrolabe.temp-empty"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS } }
                    // graphics card, battery, swap: the last minute
                    CometSparkline { visible: ["gpu", "bat", "swap"].indexOf(details.key) >= 0 && root.metricHistory(details.key).length > 0; anchors.horizontalCenter: parent.horizontalCenter; width: 196; height: 76; color: Theme.hue(plate.meta.color); values: visible ? root.metricHistory(details.key) : [] }
                    Text { visible: ["gpu", "bat", "swap"].indexOf(details.key) >= 0; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; width: 180; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                        text: details.key === "bat" && SystemTelemetry.batPct < 0 ? Config.t("astrolabe.bat-none") : details.key === "gpu" && SystemTelemetry.gpuPct < 0 ? Config.t("astrolabe.gpu-none") : Config.t("astrolabe.trend").replace("%1", Math.round(60 * Config.astrolabeRefresh)); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }

                    // the last 24 hours (HistoryStore, once a minute)
                    Column {
                        id: histBlock
                        visible: ["cpu", "ram", "temp", "net"].indexOf(details.key) >= 0 && Config.astrolabeHistory
                        anchors.horizontalCenter: parent.horizontalCenter; width: 176; spacing: 3
                        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("astrolabe.history-24h"); color: Theme.tint(Theme.gold, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1; font.weight: Font.Bold }
                        Item {
                            width: parent.width; height: histCanvas.tall; visible: histCanvas.pts.length >= 5
                            Canvas {
                                id: histCanvas
                                readonly property real fine: Math.max(1, scaleWrap.scale)
                                readonly property int tall: details.key === "temp" ? 40 : 48
                                width: 176 * fine; height: tall * fine; scale: 1 / fine; transformOrigin: Item.TopLeft
                                property var pts: histBlock.visible ? (HistoryStore.samples, HistoryStore.series(details.key)) : []
                                readonly property var redraw: [pts, fine, tall, Theme.hue(plate.meta.color)]
                                onRedrawChanged: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d"); ctx.reset(); ctx.scale(fine, fine)
                                    var col = Theme.hue(plate.meta.color), p = pts, W = 176, H = tall
                                    if (!p || p.length < 5) return
                                    ctx.strokeStyle = "rgba(255,255,255,0.10)"; ctx.lineWidth = 1
                                    ctx.beginPath(); ctx.moveTo(0, H - 1); ctx.lineTo(W, H - 1); ctx.stroke()
                                    var now = Date.now() / 1000, span = 86400, vmax = 1
                                    for (var i = 0; i < p.length; i++) if (p[i].v > vmax) vmax = p[i].v
                                    if (details.key === "cpu" || details.key === "ram") vmax = Math.max(vmax, 100)
                                    // a mark every six hours
                                    ctx.fillStyle = Theme.tint(Theme.cyan, 0.35)
                                    for (var k = 0; k <= 4; k++) ctx.fillRect(Math.min(W - 1, W * (1 - k * 21600 / span)), H - 5, 1, 5)
                                    // the line, broken where nothing was measured for three minutes; the highest value stays below its own number
                                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.9); ctx.lineWidth = 1.2; ctx.lineJoin = "round"
                                    ctx.beginPath()
                                    var started = false, lastT = 0
                                    for (var j = 0; j < p.length; j++) {
                                        var xx = W * (1 - (now - p[j].t) / span)
                                        if (xx < 0) continue
                                        var yy = H - 2 - (H - 15) * (p[j].v / vmax)
                                        if (!started || p[j].t - lastT > 180) { ctx.moveTo(xx, yy); started = true } else ctx.lineTo(xx, yy)
                                        lastT = p[j].t
                                    }
                                    ctx.stroke()
                                }
                            }
                            Text { textFormat: Text.PlainText; anchors { right: parent.right; top: parent.top; topMargin: -2 } font.family: Theme.fontMono; font.pixelSize: Math.min(10, Theme.textXS); color: Theme.tint(Theme.hue(plate.meta.color), 0.85)
                                readonly property real high: { var m = 1, p = histCanvas.pts; for (var i = 0; i < p.length; i++) if (p[i].v > m) m = p[i].v; return m }
                                text: details.key === "temp" ? root.tempStr(high) : details.key === "net" ? root.rate(high * 8 / 1000) + " " + root.rateUnit(high * 8 / 1000) : Math.round(Math.max(100, high)) + "%" }
                        }
                        Text { visible: histCanvas.pts.length < 5; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: Config.t("astrolabe.history-empty"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                    }
                }
                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 246; text: "✕"; color: shutArea.containsMouse ? Theme.gold : Theme.textSecondary; font.pixelSize: Theme.cfs(12)
                    MouseArea { id: shutArea; anchors.fill: parent; anchors.margins: -7; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedKey = "" } }
            }
        }
    }

    // ── inline footer ──
    HintLine {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height/2 + 322; opacity: root.prog * root.part(0.70, 0.84) * veil.clear(180) * (root.hintTurns ? root.plateP : 1)
        text: Config.t(root.hintOf(root.plateKey))
    }
    } }  // scaleWrap, veil
}
