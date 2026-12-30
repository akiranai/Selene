import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Lunar Console — L'Orrery (supersedes §4.3). A centered radial instrument: moon at the
// centre, four concentric rings (status pips · toggles · slider arcs · power), an outer
// gold rim, a media comet orbiting by track-progress, and an aura halo when media plays.
// Implemented: cava amplitude-reactive aura, album-art colour sampling (tints the aura), full
// keyboard ring navigation (Tab/←→/↵), beat-flare + particle trails (Config.consoleParticles).
// Deferred: shader aura-lean.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:console"
    exclusiveZone: -1  // the whole screen, like every menu: the clock has one place

    IpcHandler { target: "console"; function toggle(): void { root.toggle() } }

    Connections {
        target: ModalState
        function onCall(name) { if (name === "console") root.open() }
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "console" && root.visible) root.close()
        }
    }
    // close any status popover when we open (mutual exclusion)
    function open()   { closeAnim.stop(); links.opacity = words.opacity = 1; focusRing = -1; focusItem = 0; activeCtrl = null; eclipseGlow = 0; LunarConsoleState.requestRefresh(); PopoverManager.close(); ModalState.requestOpen("console"); if (CarouselManager.styled) { discScale = 1; prog = 1 }; visible = true; openAnim.restart(); focusSink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; openAnim.stop(); ModalState.released("console"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    property real discScale: 0.0
    property real prog: 0.0          // linear reveal clock — staggers the ring rises
    readonly property real last: Math.max(0, 2 * discScale - 1)      // what lies below the clock comes when the clock is there, and goes first
    property real eclipseGlow: 0.0   // gold rim flash while the disc collapses into the moon
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: root; property: "discScale"; to: 1.0; duration: Motion.summonDur + Motion.beat * 4; easing.type: Motion.easeOpen }
        NumberAnimation { target: root; property: "prog"; to: 1.0; duration: Motion.summonDur + Motion.beat * 5; easing.type: Easing.Linear }
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "discScale"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: CarouselManager.styled ? Easing.InExpo : Easing.InCubic }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : 1.0; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0.0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0; root.discScale = 0 } }
    }

    // ── shared ambience: pointer parallax + music pulse (read by CosmicBackdropWindow) ──
    readonly property real parNX: parHover.hovered ? (parHover.point.position.x / width - 0.5) * 2 : 0
    readonly property real parNY: parHover.hovered ? (parHover.point.position.y / height - 0.5) * 2 : 0
    Binding { target: ModalState; property: "parX"; value: root.parNX; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: root.parNY; when: root.visible && Motion.on }
    property real pulseSm: 0
    // dt-correct EMA at up to Config.animFps (was a 90 ms Timer — visibly steppy);
    // same smoothing time-constant. NOTE: the 60 ms beat-detection Timer below stays
    // a Timer on purpose — it's a detector whose thresholds are tuned to that cadence.
    FrameAnimation {
        running: root.visible && root.playing && Motion.on
        property real acc: 0
        onRunningChanged: acc = 0
        onTriggered: {
            acc += frameTime * 1000
            if (acc + 0.5 < 1000 / Math.max(24, Config.animFps)) return
            var a = 1 - Math.pow(0.72, Math.min(acc, 200) / 90)
            root.pulseSm = root.pulseSm * (1 - a) + root.avgAmp * a
            acc = 0
        }
    }
    Binding { target: ModalState; property: "pulse"; value: root.playing ? root.pulseSm : 0; when: root.visible }

    readonly property var player: LunarConsoleState.player
    readonly property bool playing: player && player.isPlaying
    // run cava only while the console is open AND something is playing AND the visualizer is enabled
    Binding { target: LunarConsoleState; property: "cavaActive"; value: root.visible && root.playing && Config.consoleCava }

    // window-selector style backdrop + click-away
    MouseArea { anchors.fill: parent; onClicked: root.close() }
    // ── quick controls (vol/bright/mic): scroll an arc, or ←/→ select + ↑↓ / +- adjust ──
    // known: there is a level to show; mute: silent now (a press on the name, or ↵, turns that)
    property var ctrlArcs: [
        { key: "vol",    name: Config.t("console.ctrl-volume"),     start: 220, accent: "crystal", cp: 0xe050, cpMute: 0xe04f, get: function(){ return LunarConsoleState.volume },        set: function(v){ LunarConsoleState.setVolume(v) },
          known: function(){ return LunarConsoleState.volKnown }, mute: function(){ return LunarConsoleState.muted }, turn: function(){ LunarConsoleState.toggleMute() } },
        { key: "bright", name: Config.t("console.ctrl-brightness"), start: 340, accent: "gold",    cp: 0xe1ac, get: function(){ return LunarConsoleState.brightness/100 }, set: function(v){ LunarConsoleState.setBrightness(v*100) },
          known: function(){ return LunarConsoleState.brightnessReady }, mute: function(){ return false } },
        { key: "mic",    name: Config.t("console.ctrl-mic"),      start: 100, accent: "magenta", cp: 0xe029, cpMute: 0xe02b, get: function(){ return LunarConsoleState.micLevel },        set: function(v){ LunarConsoleState.setMic(v) },
          known: function(){ return LunarConsoleState.micKnown }, mute: function(){ return LunarConsoleState.micMuted }, turn: function(){ LunarConsoleState.toggleMic() } }
    ]
    function ctrlGlyph(c) { return String.fromCharCode(c.mute() ? c.cpMute : c.cp) }
    function ctrlLevel(c) { return c.known() ? Math.round(c.get() * 100) + "%" : "—" }
    // empty .. six bars, full, charging
    readonly property int batteryGlyph: Laptop.charging ? 0xe1a3 : [0xebdc, 0xebd9, 0xebe0, 0xebdd, 0xebe2, 0xebd4, 0xebd2, 0xe1a4][Math.min(7, Math.floor(Laptop.pct / 13.5))]
    property int heldArc: -1           // the control line the hand pulls at
    property var activeCtrl: null      // control being adjusted → drives the centre readout
    function showCtrl(c) { root.activeCtrl = c; ctrlFade.restart() }
    function bumpCtrl(i, d) { var c = root.ctrlArcs[i]; c.set(Math.max(0, Math.min(1, c.get() + d))); root.showCtrl(c) }
    Timer { id: ctrlFade; interval: 1300; onTriggered: root.activeCtrl = null }

    // ── full keyboard ring navigation (Tab cycles actionable rings) ──
    // 0 = toggles (Anneau 2) · 1 = control arcs (Anneau 3) · 2 = power (Anneau 4) · 3 = the song's buttons.
    // The status pips (Anneau 1) are informational, so they're not in the focus cycle.
    property int focusRing: -1
    property int focusItem: 0
    // hoisted models so both the Repeaters and the nav can read their lengths
    readonly property var toggleModel: [
        { deg: 0,   key: "wifi",  accent: "crystal", cp: 0xe63e, label: Config.t("console.toggle-wifi") },
        { deg: 45,  key: "bt",    accent: "aurora",  cp: 0xe1a7, label: Config.t("console.toggle-bluetooth") },
        { deg: 90,  key: "dnd",   accent: "rose",    cp: 0xe7f4, label: Config.t("console.toggle-silence") },
        { deg: 135, key: "night", accent: "gold",    cp: 0xe51c, label: Config.t("console.toggle-night") },
        { deg: 180, key: "mic",   accent: "magenta", cp: 0xe02b, label: Config.t("console.toggle-mic") },
        { deg: 225, key: "cap",   accent: "teal",    cp: 0xe412, label: Config.t("console.toggle-capture") },
        { deg: 270, key: "wake",  accent: "cyan",    cp: 0xe8f4, label: Config.t("console.toggle-wake") },
        { deg: 315, key: "rec",   accent: "rose",    cp: 0xe061, label: Config.t("console.toggle-record") }
    ]
    // to: another menu, the clock stays
    readonly property var powerModel: [
        { deg: 315, accent: "crystal",   cp: 0xe897, label: Config.t("power.lock"),           cmd: ["loginctl","lock-session"] },
        { deg: 45,  accent: "starlight", cp: 0xe213, label: Config.t("power.suspend"),        cmd: ["systemctl","suspend"] },
        { deg: 135, accent: "rose",      cp: 0xe8ac, label: Config.t("carousel.power"),       to: "power" },
        { deg: 225, accent: "aurora",    cp: 0xe8b8, label: Config.t("control.headerTitle"),  to: "settings" }
    ]
    function leave(m) { if (closeAnim.running) return; if (m.to) ModalState.call(m.to); else { root.close(); Quickshell.execDetached(m.cmd) } }
    // what this PC has not got (or no program for it) stands dim
    function canToggle(key) {
        return key === "wifi" ? NetState.wifiDevice !== null : key === "bt" ? !!LunarConsoleState.btAdapter : key === "night" ? LunarConsoleState.nightAvailable
             : key === "mic" ? LunarConsoleState.micKnown : key === "rec" ? Config.has("gpu-screen-recorder") : true
    }
    // the song's buttons, 3 = another player
    readonly property int songKeys: !root.player ? 0 : LunarConsoleState.playerCount > 1 ? 4 : 3
    onSongKeysChanged: if (focusRing === 3 && focusItem >= songKeys) { focusItem = 0; if (!songKeys) focusRing = -1 }
    function songCan(i) { return !!root.player && (i === 0 ? root.player.canGoPrevious : i === 2 ? root.player.canGoNext : true) }
    function songDo(i) {
        if (!songCan(i)) return
        if (i === 0) root.player.previous(); else if (i === 1) root.playing ? root.player.pause() : root.player.play(); else if (i === 2) root.player.next(); else LunarConsoleState.pickPlayer()
    }
    function ringCount(r) { return r === 0 ? root.toggleModel.length : r === 1 ? root.ctrlArcs.length : r === 2 ? root.powerModel.length : r === 3 ? root.songKeys : 0 }
    function cycleRing(d) {
        d = d || 1
        var n = root.songKeys ? 4 : 3
        root.focusRing = root.focusRing < 0 ? (d > 0 ? 0 : n - 1) : (root.focusRing + d + n) % n
        root.focusItem = 0
        if (root.focusRing === 1) root.showCtrl(root.ctrlArcs[0])
    }
    function moveItem(d) {
        var n = root.ringCount(root.focusRing); if (!n) return
        root.focusItem = (root.focusItem + d + n) % n
        if (root.focusRing === 1) root.showCtrl(root.ctrlArcs[root.focusItem])
    }
    function activateFocused() {
        if (root.focusRing === 0) {
            switch (root.toggleModel[root.focusItem].key) {
                case "wifi":  LunarConsoleState.toggleWifi();  break
                case "bt":    LunarConsoleState.toggleBt();    break
                case "dnd":   LunarConsoleState.toggleDnd();   break
                case "night": LunarConsoleState.toggleNight(); break
                case "mic":   LunarConsoleState.toggleMic();   break
                case "cap":   root.close(); LunarConsoleState.capture(); break
                case "wake":  LunarConsoleState.toggleKeepAwake(); break
                case "rec":   LunarConsoleState.toggleRecord();    break
            }
        } else if (root.focusRing === 1) {
            var c = root.ctrlArcs[root.focusItem]
            if (c.turn) { c.turn(); root.showCtrl(c) }
        } else if (root.focusRing === 2) {
            root.leave(root.powerModel[root.focusItem])
        } else if (root.focusRing === 3) {
            root.songDo(root.focusItem)
        }
    }

    // average cava amplitude (0..1) → drives the moon's reactive aura
    readonly property real avgAmp: {
        var s = LunarConsoleState.spectrum
        if (!s || !s.length) return 0
        var sum = 0; for (var i = 0; i < s.length; i++) sum += s[i]
        return sum / s.length
    }

    // ── beat detection: bass spike over a slow running average → drives the beat-flare ──
    property real bassAvg: 0
    property int  beatPulse: 0            // increments on each detected beat
    Timer {
        interval: 60; repeat: true
        running: root.visible && root.playing && Config.consoleParticles && Config.animations
        onTriggered: {
            var s = LunarConsoleState.spectrum
            if (!s || s.length < 6) return
            var bass = 0; for (var i = 0; i < 6; i++) bass += s[i]; bass /= 6
            if (bass > root.bassAvg * 1.35 && bass > 0.18) root.beatPulse++
            root.bassAvg = root.bassAvg * 0.82 + bass * 0.18
        }
    }

    // ── album-art accent: dominant colour of the current cover, tints the aura ──
    // Falls back to cyan when disabled, no art, or sampling fails.
    property var artColor: null
    property color artAccent: artColor ?? Theme.cyan
    Behavior on artAccent { enabled: Motion.on; ColorAnimation { duration: Theme.durSlow } }
    readonly property string artUrl: (Config.consoleAlbumArt && root.player) ? (root.player.trackArtUrl || "") : ""
    onArtUrlChanged: { if (artUrl === "") artColor = null; artCanvas.src = artUrl }
    Canvas {
        id: artCanvas
        width: 16; height: 16; opacity: 0       // offscreen sampler — paints but never shown
        property string src: ""
        property string _prev: ""
        // unload the previous art before loading the next — Canvas caches every
        // loadImage() for its lifetime, so a long listening session used to pile
        // up every album cover ever played (this binding fires even while the
        // console is closed). Bounded to one decoded image now.
        onSrcChanged: {
            if (_prev !== "" && _prev !== src) unloadImage(_prev)
            _prev = src
            if (src === "") return
            loadImage(src); if (!isImageLoading(src)) requestPaint()        // seen before, or no picture at all: no word comes
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (src !== "" && isImageError(src)) root.artColor = null
            if (src === "" || !isImageLoaded(src)) return
            var ctx = getContext("2d"); ctx.reset()
            ctx.drawImage(src, 0, 0, width, height)
            var d = ctx.getImageData(0, 0, width, height).data
            var r = 0, g = 0, b = 0, n = 0
            for (var i = 0; i < d.length; i += 4) {
                var pr = d[i], pg = d[i+1], pb = d[i+2], pa = d[i+3]
                if (pa < 40) continue
                var mx = Math.max(pr, pg, pb), mn = Math.min(pr, pg, pb)
                if (mx < 50 || mn > 225) continue              // skip near-black / near-white
                var w = 1 + (mx - mn) / 255                    // weight by saturation
                r += pr*w; g += pg*w; b += pb*w; n += w
            }
            if (n < 1) { root.artColor = null; return }
            var k = Math.max(1.15, 215 * n / Math.max(r, g, b)) / n / 255       // it is light: a dark cover gives its hue, not its darkness
            root.artColor = Qt.rgba(Math.min(1, r * k), Math.min(1, g * k), Math.min(1, b * k), 1)
        }
    }

    Item { id: focusSink; focus: true; Keys.onPressed: function(e){
        if ((e.modifiers & Qt.ControlModifier) && (e.key===Qt.Key_Right||e.key===Qt.Key_Left)) { CarouselManager.navigate(e.key===Qt.Key_Right?1:-1); e.accepted=true; return }
        if (e.key===Qt.Key_Tab || e.key===Qt.Key_Backtab) { root.cycleRing(e.key===Qt.Key_Tab ? 1 : -1); e.accepted=true; return }
        if (e.key===Qt.Key_Right || e.key===Qt.Key_Left) { if (root.focusRing<0) root.cycleRing(); else root.moveItem(e.key===Qt.Key_Right?1:-1); e.accepted=true; return }
        // ↑/↓ (and +/-) adjust the focused control arc; with nothing chosen, the volume
        var up = e.key===Qt.Key_Up || e.key===Qt.Key_Plus || e.key===Qt.Key_Equal
        if (up || e.key===Qt.Key_Down || e.key===Qt.Key_Minus) {
            if (root.focusRing < 0) root.focusRing = 1
            if (root.focusRing === 1) root.bumpCtrl(root.focusItem, up ? 0.05 : -0.05)
            e.accepted = true; return
        }
        if (e.key===Qt.Key_Return || e.key===Qt.Key_Enter || e.key===Qt.Key_Space) { if (!e.isAutoRepeat) root.activateFocused(); e.accepted=true; return }      // a held key is one press
        if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
    } }

    // everything below scales together as one unit (per-menu scale)
    DiscVeil {
        id: veil; menu: "console"; shown: root.visible; prog: root.discScale; closing: closeAnim.running; zoom: Theme.discScale("console", root.height)
        DiscCrown { id: crown; host: veil; open: root.prog; wheels: 0.42; clockHand: false; jewel: true }
    Item {
        id: scaleWrap
        anchors.fill: parent; scale: veil.zoom
        opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }

    // ── title ──
    Column {
        id: head
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 - 294 - height   // sits on the rim, whatever the text size
        spacing: 2
        opacity: Math.max(0, (10 * root.discScale - 1) / 9) * veil.clear(0)      // not before the lake is there
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: LunarConsoleState.username; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight; SoftShade { block: head } }
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: orrery.clock; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11); font.letterSpacing: 1 }

        // what you are connected to, at a glance: Wi-Fi or cable · a Bluetooth device · the battery. It changes as one line: the old one out, then the new one in; only the level of the battery counts on where it stands
        Row {
            id: links
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 5; spacing: 16
            property string line: JSON.stringify([
                NetState.wifiConnected ? [0xe63e, "crystal", LunarConsoleState.wifiSsid || Config.t("console.toggle-wifi")] : 0,
                NetState.ethConnected ? [0xeb2f, "crystal", Config.t("console.net-wired")] : 0,
                NetState.available && !NetState.wifiConnected && !NetState.ethConnected ? [0xe648, "mist", Config.t("console.net-none")] : 0,
                LunarConsoleState.btLabel ? [0xe1a7, "aurora", LunarConsoleState.btLabel] : 0,
                Laptop.present ? [0] : 0].filter(Boolean))
            Behavior on line { enabled: Motion.on && root.prog >= 1; SequentialAnimation {
                NumberAnimation { target: links; property: "opacity"; to: 0; duration: 90 }
                PropertyAction {}
                NumberAnimation { target: links; property: "opacity"; to: 1; duration: 180 } } }
            Repeater {
                model: JSON.parse(links.line)
                Row {
                    id: link
                    required property var modelData
                    spacing: 4
                    Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: String.fromCharCode(link.modelData[0] || root.batteryGlyph)
                           font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(12); color: link.modelData[0] ? Theme.hue(link.modelData[1]) : Laptop.tint; renderType: Text.CurveRendering
                           font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 20 }) }
                    Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: link.modelData[0] ? link.modelData[2] : Laptop.pct + "%"; color: Theme.starlight
                           font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                }
            }
        }
    }

    // ════════════════════ the orrery ════════════════════
    Item {
        id: orrery
        anchors.centerIn: parent
        width: 520; height: 520
        scale: crown.lake ? (0.94 + root.discScale * 0.06) * Motion.grow(root.discScale, closeAnim.running) : root.discScale

        // the control lines are blossoming twigs. They lie under everything else, so no petal covers a word or a button
        property int nearArc: -1
        function arcAt(x, y) {
            var dx = x - 260, dy = y - 260, d = Math.sqrt(dx * dx + dy * dy), a = Math.atan2(dy, dx) * 180 / Math.PI
            if (d > 166 && d < 234) for (var i = 0; i < root.ctrlArcs.length; i++) if (((a - root.ctrlArcs[i].start) % 360 + 360) % 360 <= 100) return i
            return -1
        }
        HoverHandler {
            enabled: crown.lake && veil.things > 0.99      // not while they turn in, past a pointer that rests
            onPointChanged: orrery.nearArc = hovered ? orrery.arcAt(point.position.x, point.position.y) : -1
            onHoveredChanged: if (!hovered) orrery.nearArc = -1
        }
        Repeater {
            model: crown.lake ? root.ctrlArcs : []
            TwigLine {
                required property int index
                required property var modelData
                row: index; startA: modelData.start; value: modelData.get(); shows: modelData.known(); on: !modelData.mute(); awake: root.visible; tint: Theme.hue(modelData.accent)
                rim: 233.6; keyed: root.focusRing === 1 && root.focusItem === index; pulled: root.heldArc === index; held: pulled || keyed || orrery.nearArc === index
                Behavior on value { enabled: Motion.on; NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
            }
        }

        // one wheel handler over the whole orrery: pick the arc under the pointer (band r≈200,
        // span 120°) and nudge it ±5% — the quick volume/brightness/mic gesture.
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property int rolled: 0          // a notch of a mouse is 120, a touchpad sends many small steps
            onWheel: function(ev) {
                var i = orrery.arcAt(ev.x, ev.y); if (i < 0) return
                rolled += ev.angleDelta.y; var n = Math.trunc(rolled / 24); rolled -= n * 24
                if (n) root.bumpCtrl(i, n / 100)
            }
        }
        opacity: root.discScale

        // clock-degree polar helpers (0° = top/12 o'clock, increasing clockwise)
        function px(r, deg) { return 260 + r * Math.sin(deg * Math.PI / 180) }
        function py(r, deg) { return 260 - r * Math.cos(deg * Math.PI / 180) }

        // staggered reveal — ring k rises on its own beat of the master clock:
        // it fades in while sliding out from 82% radius to its seat (cubic-out).
        // On close prog runs back down, so the rings retract toward the moon.
        function riseP(k) { var t = Math.max(0, Math.min(1, (root.prog - k * 0.1) / 0.5)); return 1 - Math.pow(1 - t, 3) }
        function rr(r, k)  { return r * (0.82 + 0.18 * riseP(k)) }

        // pointer-depth parallax: rings drift a touch opposite the cursor
        transform: [
            Translate { x: Dial.leanX; y: Dial.leanY },
            // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
            Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
        ]

        // faint orbital ring guides + slider-arc underlays — baked as one
        // luminous engraving (build-ui-assets.py console-guides); fades in on
        // the first ring's beat (the per-element pips/toggles still stagger)
        Image {
            anchors.centerIn: parent
            width: 520; height: 520
            source: Config.assetUrl("ui/console-guides.png")
            z: -1
            sourceSize: Qt.size(1040, 1040)
            smooth: true; asynchronous: true
            opacity: orrery.riseP(1)
            scale: 0.96 + 0.04 * orrery.riseP(1)
        }

        // ── aura — sound-reactive circular waveform (cava) when media plays ──
        Item {
            anchors.fill: parent
            visible: root.player !== null && Config.consoleCava
            // faint base ring so the rim still reads when amplitude is low (the painted clock has a rim of its own)
            Rectangle {
                visible: !crown.lake; anchors.centerIn: parent; width: 524; height: 524; radius: 262
                color: "transparent"; border.color: Qt.rgba(root.artAccent.r, root.artAccent.g, root.artAccent.b, 0.12); border.width: 8
            }
            Repeater {
                model: LunarConsoleState.cavaBands
                Item {
                    anchors.centerIn: parent
                    rotation: index * (360 / LunarConsoleState.cavaBands)
                    property real amp: (LunarConsoleState.spectrum && index < LunarConsoleState.spectrum.length) ? LunarConsoleState.spectrum[index] : 0
                    readonly property real up: Math.cos(rotation * Math.PI / 180)          // 1 = the top of the clock, -1 = its foot
                    readonly property real room: crown.lake ? Math.min(42, (up > 0 ? 294 : 279) / Math.max(0.2, Math.abs(up)) - 274) : 52      // the date above and the song below stay free
                    Rectangle {
                        width: 3; radius: 1.5
                        height: 3 + parent.amp * parent.room
                        x: -width / 2
                        y: -((crown.lake ? 271 : 260) + height)            // from the rim outward; on the lake from outside its moon faces
                        opacity: crown.lake ? Math.min(1, (height - 3) / parent.room * 14) : 1      // silence draws nothing; they sink back, they do not go out at once
                        antialiasing: true
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(root.artAccent.r, root.artAccent.g, root.artAccent.b, 0.0) }
                            GradientStop { position: 1; color: root.artAccent }
                        }
                        Behavior on height { enabled: Motion.on; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor; visible: !crown.lake; opacity: orrery.riseP(5) }
        // opening surge — a gold flare laps the rim as the disc summons (card-life)
        DiscSurge { anchors.centerIn: parent; width: 520; height: 520; trigger: root.visible; z: 60 }
        // ── outer rim + rotating degree ticks — last ring to rise ──
        Rectangle {
            visible: !crown.lake && decor.frameUrl === ""
            anchors.centerIn: parent
            width: 516; height: 516; radius: 258
            color: "transparent"
            border.color: Theme.tint(Theme.gold, 0.78); border.width: 1
            opacity: orrery.riseP(5)
            scale: 0.92 + 0.08 * orrery.riseP(5)
        }
        Item {
            anchors.centerIn: parent; width: 516; height: 516
            opacity: orrery.riseP(5)
            visible: !crown.lake
            RotationAnimation on rotation { running: root.visible && Motion.on; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
            Repeater {
                model: 72
                Rectangle {
                    width: 1; height: index % 6 === 0 ? 6 : 3
                    color: Theme.tint(Theme.gold, index % 6 === 0 ? 0.5 : 0.25)
                    x: 258 - width / 2; y: 0
                    transformOrigin: Item.Center
                    transform: [ Translate { y: 0 }, Rotation { origin.x: 0.5; origin.y: 258; angle: index * 5 } ]
                }
            }
        }

        // cava-reactive aura — soft halo behind the moon that swells with audio amplitude
        Rectangle {
            visible: LunarConsoleState.cavaActive && root.avgAmp > 0.01
            property real d: 92 + 150 * root.avgAmp
            width: d; height: d; radius: d / 2
            x: 260 - d / 2; y: 260 - d / 2
            z: -1
            color: "transparent"
            border.width: 3
            border.color: Qt.rgba(root.artAccent.r, root.artAccent.g, root.artAccent.b, 0.20 + 0.45 * root.avgAmp)
            opacity: 0.25 + 0.6 * root.avgAmp
            Behavior on d { enabled: Motion.on; NumberAnimation { duration: 80; easing.type: Easing.OutQuad } }
        }

        // ── beat-flare — expanding ring pulse on each detected beat (tinted by album art) ──
        Rectangle {
            id: beatFlare
            visible: Config.consoleParticles && Config.animations && root.playing
            property real r: 92
            property real fade: 0
            width: r; height: r; radius: r/2
            x: 260 - r/2; y: 260 - r/2; z: -1
            color: "transparent"; border.width: 2
            border.color: Qt.rgba(root.artAccent.r, root.artAccent.g, root.artAccent.b, fade)
            Connections { target: root; function onBeatPulseChanged() { flareAnim.restart() } }
            ParallelAnimation {
                id: flareAnim
                NumberAnimation { target: beatFlare; property: "r";    from: 92;  to: 205; duration: 520; easing.type: Easing.OutCubic }
                NumberAnimation { target: beatFlare; property: "fade"; from: 0.6; to: 0;   duration: 520 }
            }
        }

        // ── particle trails — soft motes drifting outward from the moon while media plays ──
        Item {
            anchors.fill: parent; z: -1
            visible: root.visible && Config.consoleParticles && Config.animations && root.playing
            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    property real ang: index * 30
                    property real rr: 50
                    width: 3; height: 3; radius: 1.5; color: root.artAccent
                    x: 260 + rr*Math.cos(ang*Math.PI/180) - width/2
                    y: 260 + rr*Math.sin(ang*Math.PI/180) - height/2
                    opacity: 0
                    SequentialAnimation on rr { running: parent.visible; loops: Animation.Infinite
                        PauseAnimation { duration: index*150 }
                        NumberAnimation { from: 50; to: 132; duration: 1800; easing.type: Easing.OutCubic } }
                    SequentialAnimation on opacity { running: parent.visible; loops: Animation.Infinite
                        PauseAnimation { duration: index*150 }
                        NumberAnimation { from: 0.0; to: 0.6; duration: 400 }
                        NumberAnimation { from: 0.6; to: 0.0; duration: 1400 } }
                }
            }
        }

        // the moon in the middle belongs to the clock (DiscCrown); a click on it opens the calendar
        MouseArea { x: 260 - 44; y: 260 - 44; width: 88; height: 88; cursorShape: Qt.PointingHandCursor; onClicked: ModalState.call("calendar") }

        // transient centre readout — appears under the moon while a control is adjusted (its name stands at its arc)
        Item {
            anchors.fill: parent; z: 60
            opacity: root.activeCtrl ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 150 } }
            property var held: null                  // stays readable while it fades
            readonly property var now: root.activeCtrl
            onNowChanged: if (now) held = now
            id: readout
            WordPlate { parent: readout; z: 0; anchors.centerIn: said; width: said.width + 22; height: said.height + 6 }
            Row {
                id: said
                x: 260 - width/2; y: 334 - height / 2; spacing: 6
                Text { textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: readout.held ? root.ctrlGlyph(readout.held) : ""
                    color: !readout.held ? Theme.moonstone : readout.held.mute() ? Theme.rose : Qt.lighter(Theme.hue(readout.held.accent), 1.2)
                    font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(14)
                    font.variableAxes: ({ "FILL": 0, "wght": 500, "GRAD": 0, "opsz": 20 })
                }
                Text { textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: readout.held ? root.ctrlLevel(readout.held) : ""; width: Math.max(implicitWidth, twoBig.advanceWidth)      // the sign beside it stands still while the number runs
                    color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(15); font.weight: Font.Bold; font.features: ({ "tnum": 1 })
                    TextMetrics { id: twoBig; text: "88%"; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(15); font.weight: Font.Bold; font.features: ({ "tnum": 1 }) }
                }
            }
        }
        property string clock: ""
        // lexicon month name — Qt's "MMM" ignores the UI locale
        Timer { interval: 10000; running: root.visible; repeat: true; triggeredOnStart: true; onTriggered: { var d = new Date(); orrery.clock = Config.hm(d) + " · " + d.getDate() + " " + Config.t("calendar.month" + d.getMonth()) } }

        // ── Anneau 1 · status pips (r=78, N/E/S/W) ──
        Repeater {
            model: [
                { deg: 0,   key: "battery",  accent: "aurora" },
                { deg: 90,  key: "network",  accent: "crystal", cp: 0xe63e },
                { deg: 180, key: "mic",      accent: "magenta", cp: 0xe029 },
                { deg: 270, key: "notif",    accent: "gold",    cp: 0xe7f4 }
            ]
            Item {
                width: 26; height: 26
                x: orrery.px(orrery.rr(78, 1), modelData.deg) - 13
                y: orrery.py(orrery.rr(78, 1), modelData.deg) - 13
                opacity: orrery.riseP(1) * (modelData.key === "mic" && root.activeCtrl ? 0 : 1)      // the words of the control in hand stand here
                Behavior on opacity { enabled: Motion.on && root.prog >= 1; NumberAnimation { duration: 150 } }
                visible: modelData.key !== "battery" || Laptop.present
                readonly property bool avail: modelData.key === "network" ? NetState.wifiConnected || NetState.ethConnected : modelData.key === "mic" ? LunarConsoleState.micKnown && !LunarConsoleState.micMuted : true
                readonly property int cp: modelData.key === "network" ? (NetState.wifiConnected ? 0xe63e : NetState.ethConnected ? 0xeb2f : 0xe648)
                    : modelData.key === "mic" && !avail ? 0xe02b : modelData.key === "battery" ? root.batteryGlyph : modelData.cp
                readonly property color tint: !avail ? Theme.mist : modelData.key === "battery" ? Laptop.tint : Theme.hue(modelData.accent)
                Rectangle {
                    anchors.fill: parent; radius: 13
                    color: Theme.tint(Theme.indigo, 0.9)
                    border.color: Theme.tint(parent.tint, parent.avail ? 1 : 0.5); border.width: 1
                    Text { textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: String.fromCharCode(parent.parent.cp)
                        font.family: "Material Symbols Outlined"; font.pixelSize: 13
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: parent.parent.tint
                    }
                }
                // its number on a little plate of its own: unread notifications (on the side away from the moon), battery % (under the pip, it is wider)
                Rectangle {
                    visible: modelData.key === "battery" || modelData.key === "notif" && JournalState.unread > 0
                    width: Math.max(height, tally.implicitWidth + 7); height: tally.implicitHeight; radius: height / 2
                    x: modelData.key === "battery" ? (parent.width - width) / 2 : 9 - width
                    y: parent.height - (modelData.key === "battery" ? 3 : 10)
                    color: Theme.tint(Theme.void_, 0.94); border.color: Theme.tint(parent.tint, 0.6); border.width: 1
                    Text { id: tally; textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: modelData.key === "notif" ? (JournalState.unread > 99 ? "99+" : JournalState.unread) : Laptop.pct
                        color: parent.parent.tint; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10); font.weight: Font.Bold; renderType: Text.CurveRendering
                    }
                }
            }
        }

        // ── Anneau 2 · toggle planets (r=138, 12/2/4/6/8/10) ──
        Repeater {
            model: root.toggleModel
            Item {
                id: tog
                required property int index
                required property var modelData
                width: 32; height: 32
                x: orrery.px(orrery.rr(138, 2), modelData.deg) - 16
                y: orrery.py(orrery.rr(138, 2), modelData.deg) - 16
                opacity: orrery.riseP(2)
                property bool hov: th.hovered
                property bool kfocus: root.focusRing === 0 && root.focusItem === index
                readonly property bool avail: root.canToggle(modelData.key)
                property bool on: {
                    switch (modelData.key) {
                        case "wifi":  return LunarConsoleState.wifiEnabled
                        case "bt":    return LunarConsoleState.btEnabled
                        case "dnd":   return LunarConsoleState.dndEffective
                        case "night": return LunarConsoleState.nightOn
                        case "mic":   return LunarConsoleState.micMuted
                        case "cap":   return false
                        case "wake":  return LunarConsoleState.keepAwake
                        case "rec":   return LunarConsoleState.recording
                    }
                }
                scale: (hov || kfocus) ? 1.04 : 1.0
                Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 140 } }
                HoverHandler { id: th }
                HoverHalo { hovered: tog.hov; pressed: tma.pressed; tint: Theme.hue(tog.modelData.accent) }
                // keyboard focus = selection bloom (no boxy border)
                GlowBloom { active: tog.kfocus; tint: Theme.hue(tog.modelData.accent); pad: 14; boost: 1.6 }
                // on the lake the glass covers that bloom: a gold ring round the seat (for the keys: seatMark, below)
                Rectangle { visible: crown.lake; z: 3; anchors.centerIn: parent; width: 47; height: 47; radius: 23.5; antialiasing: true; color: "transparent"; border.color: Theme.gold; border.width: 2; opacity: tog.hov && !tog.kfocus ? 0.5 : 0
                            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } } }

                Rectangle {
                    anchors.fill: parent; radius: 16
                    color: crown.lake ? "transparent" : parent.on ? Theme.hue(modelData.accent) : Theme.tint(Theme.indigo, 0.95)
                    border.color: Theme.hue(modelData.accent); border.width: parent.on || crown.lake ? 0 : 1
                    HouseMoon {
                        visible: crown.lake; anchors.centerIn: parent; radius: 19; chosen: tog.on; outward: tog.modelData.deg
                        glyph: String.fromCharCode(tog.modelData.cp); glyphFill: tog.on ? 1 : 0; unit: scaleWrap.scale
                        ink: tog.on ? Qt.lighter(Theme.hue(tog.modelData.accent), 1.25) : defaultInk; accent: Theme.tint(Theme.hue(tog.modelData.accent), tog.on ? 1 : 0.0)
                    }
                    opacity: parent.avail ? 1 : 0.45
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } }
                    Text { textFormat: Text.PlainText
                        anchors.centerIn: parent; visible: !crown.lake
                        text: String.fromCharCode(modelData.cp)
                        font.family: "Material Symbols Outlined"; font.pixelSize: 16
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: parent.parent.on ? Theme.void_ : Theme.hue(modelData.accent)
                    }
                }
                // persistent caption (below the tile) — brightens on hover/focus
                Text { textFormat: Text.PlainText
                    text: modelData.key === "wake" && LunarConsoleState.keepAwakeText ? LunarConsoleState.keepAwakeText : modelData.key === "dnd" && LunarConsoleState.dndWhy ? LunarConsoleState.dndWhy : modelData.label
                    WordPlate {}
                    color: (tog.hov || tog.kfocus || crown.lake) ? Theme.moonstone : Theme.textSecondary
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom; anchors.topMargin: crown.lake ? 7 : 3
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } }
                }
                MouseArea {
                    id: tma
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(e) {
                        if (e.button === Qt.RightButton) {
                            if (modelData.key === "wake") { LunarConsoleState.stepKeepAwake(); return }
                            var t = modelData.key === "wifi" ? "wifi" : modelData.key === "bt" ? "bt" : (modelData.key === "mic" ? "audio" : "")
                            if (t !== "") { root.close(); PopoverManager.open(t, root.width/2, root.screen) }
                            return
                        }
                        switch (modelData.key) {
                            case "wifi":  LunarConsoleState.toggleWifi();  break
                            case "bt":    LunarConsoleState.toggleBt();    break
                            case "dnd":   LunarConsoleState.toggleDnd();   break
                            case "night": LunarConsoleState.toggleNight(); break
                            case "mic":   LunarConsoleState.toggleMic();   break
                            case "cap":   root.close(); LunarConsoleState.capture(); break
                            case "wake":  LunarConsoleState.toggleKeepAwake(); break
                            case "rec":   LunarConsoleState.toggleRecord();    break
                        }
                    }
                }
            }
        }

        // the gold ring of the seat the keys are at: it goes along the clock to the next one, the shorter way; from another ring it lights up there
        Rectangle {
            id: seatMark
            readonly property bool here: root.focusRing === 0
            readonly property real goal: (root.toggleModel[root.focusItem] || root.toggleModel[0]).deg
            property real a: 0
            property real lit: here ? 1 : 0
            Behavior on lit { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.InOutSine } }
            Behavior on a { id: seatGlide; SmoothedAnimation { velocity: -1; duration: 180 } }
            function point() { if (!here) return; seatGlide.enabled = Motion.on && lit > 0.05; a += ((goal - a) % 360 + 540) % 360 - 180 }
            onGoalChanged: point()
            onHereChanged: point()
            visible: crown.lake; width: 49; height: 49; radius: 24.5; antialiasing: true; color: "transparent"; border.color: Theme.gold; border.width: 2
            opacity: lit * orrery.riseP(2)
            x: orrery.px(orrery.rr(138, 2), a) - width / 2; y: orrery.py(orrery.rr(138, 2), a) - width / 2
        }

        // ── Anneau 3 · slider arcs (r=200) ──
        // Volume (top), Brightness (right), Mic (left). PathAngleArc: 0°=3 o'clock, CW+.
        Repeater {
            model: root.ctrlArcs
            Item {
                id: arc
                required property int index
                required property var modelData
                anchors.fill: parent
                opacity: orrery.riseP(3)
                scale: crown.lake ? 1 : 0.94 + 0.06 * orrery.riseP(3)
                property real value: modelData.get()
                // smooth the arc sweep + knob ride on every tweak (keys/wheel/drag)
                Behavior on value { enabled: Motion.on; NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                property bool kfocus: root.focusRing === 1 && root.focusItem === index
                readonly property bool known: modelData.known()
                readonly property bool mute: modelData.mute()
                readonly property real startA: modelData.start   // degrees, 0=3o'clock CW
                readonly property real span: 100   // 100° arcs with ~20° gaps so neighbours don't touch
                readonly property real knobAng: startA + span * Math.max(0, Math.min(1, value))

                // without the lake: a plain line (the track under it is baked into console-guides.png) and a knob. On the lake it is a twig, see above
                Loader { anchors.fill: parent; active: !crown.lake; sourceComponent: Item {
                    Shape {
                        anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: !arc.known ? "transparent" : arc.mute ? Theme.tint(Theme.mist, 0.5) : Theme.hue(arc.modelData.accent); strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: 260; centerY: 260; radiusX: 200; radiusY: 200; startAngle: arc.startA; sweepAngle: arc.span * Math.max(0, Math.min(1, arc.value)) }
                        }
                    }
                    Rectangle {
                        visible: arc.known || arc.kfocus
                        width: 12; height: 12; radius: 6; color: Theme.gold; border.color: Theme.moonstone; border.width: 1
                        x: 260 + 200 * Math.cos(arc.knobAng * Math.PI/180) - 6
                        y: 260 + 200 * Math.sin(arc.knobAng * Math.PI/180) - 6
                        scale: arc.kfocus ? 1.6 : 1.0
                        Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 140 } }
                        GlowBloom { active: arc.kfocus; tint: Theme.gold; pad: 7; boost: 1.4 }
                    }
                } }
                WordPlate { parent: arcWords.parent; z: 0; anchors.centerIn: arcWords; width: arcWords.width + 12; height: arcWords.height + 4; radius: 14 }
                // name + value label inside the arc at mid-angle: outside it is the gold ring
                Grid {
                    id: arcWords
                    columns: crown.lake ? 2 : 1; columnSpacing: 7; horizontalItemAlignment: Grid.AlignHCenter; verticalItemAlignment: Grid.AlignVCenter      // on the lake one line, it has to fit between two seats
                    property real mid: arc.startA + arc.span/2
                    spacing: 0
                    readonly property real side: Math.abs(Math.cos(mid * Math.PI/180))      // 0 at the top, near 1 for the two at the sides
                    x: 260 + 162 * Math.cos(mid * Math.PI/180) - width/2 - (crown.lake ? 22 * Math.cos(mid * Math.PI/180) : 0)
                    y: 260 + 178 * Math.sin(mid * Math.PI/180) - height/2 - (crown.lake ? 31 : 14) * side
                    // glyph + name — the Material codepoint needs its own font run
                    // (in fontSans it renders as a wrong fallback letter)
                    Row {
                        spacing: 4
                        Text { textFormat: Text.PlainText
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.ctrlGlyph(modelData)
                            color: arc.mute ? Theme.rose : Theme.hue(modelData.accent)
                            font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(11)
                            font.variableAxes: ({ "FILL": 0, "wght": 500, "GRAD": 0, "opsz": 20 })
                        }
                        Text { textFormat: Text.PlainText
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            color: arc.mute ? Theme.rose : Theme.hue(modelData.accent); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.Medium
                        }
                    }
                    Text { textFormat: Text.PlainText
                        text: arc.known ? Math.round(arc.value * 100) + "%" : "—"; width: crown.lake ? Math.max(implicitWidth, two.advanceWidth) : implicitWidth
                        color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11); font.features: ({ "tnum": 1 })
                        TextMetrics { id: two; text: "88%"; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11); font.features: ({ "tnum": 1 }) }
                    }
                }
                MouseArea { z: 1; anchors.fill: arcWords; anchors.margins: -4; enabled: !!modelData.turn && arc.known; cursorShape: Qt.PointingHandCursor; onClicked: modelData.turn() }
                // drag over the arc BAND only; presses elsewhere fall through (so toggles/
                // pips/power and the click-away scrim still receive them — fixes accidental close)
                property bool dragging: false
                onDraggingChanged: root.heldArc = dragging ? index : -1
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    onPressed: function(e) {
                        var dx = e.x - 260, dy = e.y - 260
                        var dist = Math.sqrt(dx*dx + dy*dy)
                        if (dist < 168 || dist > 232) { e.accepted = false; return }   // not on the ring band (widened for easier grab)
                        // gate on THIS arc's angular sweep too — the arcs are stacked full-size, so
                        // without this the topmost (mic) would swallow every ring press and volume /
                        // brightness could never be dragged. Out-of-sweep presses fall through.
                        var ang = Math.atan2(dy, dx) * 180 / Math.PI
                        var rel = ((ang - arc.startA) % 360 + 360) % 360
                        if (rel > arc.span) { e.accepted = false; return }
                        arc.dragging = true
                        arc.applyAngle(e.x, e.y)
                    }
                    onPositionChanged: function(e) { if (arc.dragging) arc.applyAngle(e.x, e.y) }
                    onReleased: arc.dragging = false
                    onCanceled: arc.dragging = false
                }
                function applyAngle(mx, my) {
                    var ang = Math.atan2(my - 260, mx - 260) * 180 / Math.PI   // -180..180, 0=3o'clock CW
                    var rel = ((ang - startA) % 360 + 360) % 360
                    if (rel > span) rel = (rel - span < 360 - rel) ? span : 0    // clamp to nearest end
                    modelData.set(rel / span)
                    root.showCtrl(modelData)
                }
            }
        }

        // ── media comet: goes once round the clock while the song plays, from the top ──
        Item {
            id: comet
            readonly property real orbitR: crown.lake ? 217 : 168      // between the sliders and the rim: free of seats and words
            anchors.fill: parent
            readonly property bool has: root.player !== null && root.player.lengthSupported && root.player.length > 0      // a live stream has none: what is told as its length is the place
            property real here: has ? 1 : 0
            Behavior on here { enabled: Motion.on && root.prog >= 1; NumberAnimation { duration: 200 } }
            property real seen: 1
            opacity: here * seen; visible: opacity > 0
            property real frac: 0
            property bool walks: false              // from second to second it walks; to another song or place it goes out and comes up again there
            Behavior on frac { enabled: comet.walks && Motion.on; NumberAnimation { duration: 1000 } }
            function refresh() {
                var f = has ? Math.min(root.player.position / root.player.length, 1) : 0
                walks = Math.abs(f - frac) < 0.02
                if (walks || !Motion.on || root.prog < 1 || !here) frac = f; else { leap.to = f; leap.restart() }
            }
            SequentialAnimation {
                id: leap
                property real to: 0
                NumberAnimation { target: comet; property: "seen"; to: 0; duration: 120 }
                ScriptAction { script: { comet.walks = false; comet.frac = leap.to } }
                NumberAnimation { target: comet; property: "seen"; to: 1; duration: 200 }
            }
            rotation: frac * 360
            // its tail: dots that lie on each other, so they are one line that fades out
            Repeater {
                model: 60
                Rectangle {
                    readonly property real t: -0.4 * (index + 1)
                    width: 3.6 - index * 0.045; height: width; radius: width/2; antialiasing: true
                    color: Theme.cyan
                    opacity: 0.5 * Math.pow(1 - index / 60, 1.6)
                    x: orrery.px(comet.orbitR, t) - width/2
                    y: orrery.py(comet.orbitR, t) - width/2
                }
            }
            // head
            Rectangle {
                width: 8; height: 8; radius: 4; color: Theme.crystalEdge
                x: 256; y: 256 - comet.orbitR
                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.songDo(1) }
            }
            // refresh progress
            Timer { interval: 1000; running: root.visible && root.player !== null; repeat: true; triggeredOnStart: true; onTriggered: comet.refresh() }
        }
        // ── Anneau 4 · power sceptre (NW/NE/SE/SW): on the rim; on the lake outside the clock, each in the place of one of its four corner stars ──
        Repeater {
            model: root.powerModel
            Item {
                id: orb
                required property int index
                required property var modelData
                width: 22; height: 22
                x: orrery.px(orrery.rr(crown.lake ? 288 : 245, 4), modelData.deg) - 11
                y: orrery.py(orrery.rr(crown.lake ? 288 : 245, 4), modelData.deg) - 11
                opacity: orrery.riseP(4)
                property bool hov: ph.hovered
                property bool kfocus: root.focusRing === 2 && root.focusItem === index
                scale: (hov || kfocus) ? 1.04 : 1.0
                Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 140 } }
                HoverHandler { id: ph; margin: crown.lake ? 6 : 0 }
                HoverHalo { hovered: orb.hov; pressed: oma.pressed; tint: Theme.hue(orb.modelData.accent); pad: 5 }
                // keyboard focus = selection bloom, matching the toggle ring
                GlowBloom { active: orb.kfocus; tint: Theme.hue(orb.modelData.accent); pad: 10; boost: 1.6 }
                HouseMoon {
                    visible: crown.lake; anchors.centerIn: parent; radius: 16; sel: orb.kfocus ? 1 : orb.hov ? 0.6 : 0; outward: orb.modelData.deg; unit: scaleWrap.scale
                    glyph: String.fromCharCode(orb.modelData.cp); accent: Theme.tint(Theme.hue(orb.modelData.accent), 0.55)
                }
                Rectangle {
                    visible: !crown.lake; anchors.fill: parent; radius: 11
                    color: Theme.tint(Theme.indigo, 0.9)
                    border.color: Theme.hue(modelData.accent); border.width: (parent.hov || parent.kfocus) ? 1.6 : 1
                    Text { textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: String.fromCharCode(modelData.cp)
                        font.family: "Material Symbols Outlined"; font.pixelSize: 12
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: Theme.hue(modelData.accent)
                    }
                }
                // its name, on the side away from the clock
                Text { textFormat: Text.PlainText
                    visible: crown.lake       // in the nebula these seats stand on the gold ring: no place for words
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.cos(orb.modelData.deg * Math.PI / 180) > 0 ? -height - 12 : parent.height + 12
                    text: orb.modelData.label; WordPlate {}
                    color: Theme.moonstone
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                }
                MouseArea { id: oma; anchors.fill: parent; anchors.margins: crown.lake ? -6 : 0; cursorShape: Qt.PointingHandCursor; onClicked: root.leave(orb.modelData) }
            }
        }

    }

    // eclipse flash — gold ring riding the collapsing rim as the disc closes
    EclipseFlash {
        anchors.centerIn: parent
        width: 520; height: 520
        z: 80
        glow: root.eclipseGlow
        discP: root.discScale
    }

    // ── the song: its words, below them its buttons, both in the middle under the clock. A press beside a button closes nothing ──
    MouseArea {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + 284
        width: 440; height: keys.y + keys.height
        opacity: root.last * veil.clear(180)
        enabled: root.songKeys > 0
        Text { id: words; textFormat: Text.PlainText
            text: root.player ? [LunarConsoleState.playerCount > 1 ? LunarConsoleState.playerName : "", root.player.trackTitle, root.player.trackArtist].filter(Boolean).join("  —  ").replace(/\s*[\r\n]+\s*/g, " ") : ""
            Behavior on text { enabled: Motion.on && root.prog >= 1; SequentialAnimation {
                NumberAnimation { target: words; property: "opacity"; to: 0; duration: 90 }
                PropertyAction {}
                NumberAnimation { target: words; property: "opacity"; to: 1; duration: 180 } } }
            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11); font.weight: Font.Medium
            width: parent.width; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
            SoftShade {}
        }
        Row {
            id: keys
            y: words.height + 3; height: 24
            x: (parent.width - 3 * 30) / 2       // before, play, next stand in the middle, also with the fourth one
            Item {      // the ring of the button the keys are at
                width: 0; height: 24
                Rectangle {
                    id: songMark
                    readonly property bool here: root.focusRing === 3
                    property real lit: here ? 1 : 0
                    property real at: 0
                    Behavior on lit { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.InOutSine } }
                    Behavior on at { id: songGlide; SmoothedAnimation { velocity: -1; duration: 180 } }
                    function point() { if (!here) return; songGlide.enabled = Motion.on && lit > 0.05; at = root.focusItem }
                    onHereChanged: point()
                    Connections { target: root; function onFocusItemChanged() { songMark.point() } }
                    x: 3 + 30 * at; width: 24; height: 24; radius: 12; antialiasing: true; color: "transparent"; border.color: Theme.gold; border.width: 1.5; opacity: lit
                }
            }
            Repeater {
                model: [0xe045, 0xe037, 0xe044, 0xe8d4]
                Item {
                    id: xport
                    required property int index
                    required property int modelData
                    readonly property bool can: root.songCan(index)
                    readonly property bool kfocus: root.focusRing === 3 && root.focusItem === index
                    enabled: index < root.songKeys; opacity: enabled ? 1 : 0; visible: opacity > 0; width: 30; height: 24
                    Behavior on opacity { enabled: Motion.on && root.prog >= 1; NumberAnimation { duration: 180 } }
                    Text { textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: String.fromCharCode(xport.index === 1 && root.playing ? 0xe034 : xport.modelData)
                        font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(16)
                        font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 20 })
                        renderType: Text.CurveRendering       // the usual way draws the filled signs of this font with holes
                        color: !xport.can ? Theme.tint(Theme.mist, 0.3) : xh.hovered || xport.kfocus ? Theme.moonstone : Theme.crystal
                    }
                    HoverHandler { id: xh; enabled: xport.can }
                    MouseArea { anchors.fill: parent; enabled: xport.can; cursorShape: Qt.PointingHandCursor; onClicked: root.songDo(xport.index) }
                }
            }
        }
    }

    // ── footer hint ──
    HintLine {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + 340
        opacity: root.last * veil.clear(180)
        text: Config.t("console.footer-hint")
    }
    } }  // scaleWrap, veil
}
