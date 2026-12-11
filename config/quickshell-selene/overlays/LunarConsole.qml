import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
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
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:console"

    IpcHandler { target: "console"; function toggle(): void { root.toggle() } }
    GlobalShortcut { name: "consoleToggle"; onPressed: root.toggle() }

    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "console" && root.visible) root.close()
        }
    }
    // close any status popover when we open (mutual exclusion)
    function open()   { closeAnim.stop(); eclipseGlow = 0; LunarConsoleState.requestRefresh(); PopoverManager.close(); ModalState.requestOpen("console"); visible = true; openAnim.restart(); focusSink.forceActiveFocus() }
    function close()  { if (closeAnim.running) return; openAnim.stop(); ModalState.released("console"); closeAnim.start() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed

    property real discScale: 0.0
    property real prog: 0.0          // linear reveal clock — staggers the ring rises
    property real eclipseGlow: 0.0   // gold rim flash while the disc collapses into the moon
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: root; property: "discScale"; from: 0.0; to: 1.0; duration: Motion.summonDur; easing.type: Motion.easeSummon }
        NumberAnimation { target: root; property: "prog"; from: 0.0; to: 1.0; duration: Motion.summonDur + Motion.beat * 5; easing.type: Easing.Linear }
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "discScale"; to: 0.0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            NumberAnimation { target: root; property: "prog"; to: 0.0; duration: Motion.eclipseDur; easing.type: Easing.InCubic }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1.0; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0.0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        ScriptAction { script: root.visible = false }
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
    // gate the console-only pollers (ssid / uptime) on the disc being open
    Binding { target: LunarConsoleState; property: "consoleOpen"; value: root.visible }

    // window-selector style backdrop + click-away
    MouseArea { anchors.fill: parent; onClicked: root.close() }
    // ── quick controls (vol/bright/mic): scroll an arc, or ←/→ select + ↑↓ / +- adjust ──
    property var ctrlArcs: [
        { key: "vol",    name: Config.t("console.ctrl-volume"),     start: 220, accent: Theme.crystal, cp: 0xe050, get: function(){ return LunarConsoleState.volume },        set: function(v){ LunarConsoleState.setVolume(v) } },
        { key: "bright", name: Config.t("console.ctrl-brightness"), start: 340, accent: Theme.gold,    cp: 0xe1ac, get: function(){ return LunarConsoleState.brightness/100 }, set: function(v){ LunarConsoleState.setBrightness(v*100) } },
        { key: "mic",    name: Config.t("console.ctrl-mic"),      start: 100, accent: Theme.magenta, cp: 0xe029, get: function(){ return LunarConsoleState.micLevel },        set: function(v){ LunarConsoleState.setMic(v) } }
    ]
    property var activeCtrl: null      // control being adjusted → drives the centre readout
    property int selCtrl: -1           // keyboard-selected arc index
    function showCtrl(c) { root.activeCtrl = c; ctrlFade.restart() }
    function bumpCtrl(i, d) { var c = root.ctrlArcs[i]; c.set(Math.max(0, Math.min(1, c.get() + d))); root.showCtrl(c) }
    Timer { id: ctrlFade; interval: 1300; onTriggered: root.activeCtrl = null }

    // ── full keyboard ring navigation (Tab cycles actionable rings) ──
    // 0 = toggles (Anneau 2) · 1 = control arcs (Anneau 3) · 2 = power (Anneau 4).
    // The status pips (Anneau 1) are informational, so they're not in the focus cycle.
    property int focusRing: -1
    property int focusItem: 0
    // hoisted models so both the Repeaters and the nav can read their lengths
    readonly property var toggleModel: [
        { deg: 0,   key: "wifi",  accent: Theme.crystal, cp: 0xe63e, label: Config.t("console.toggle-wifi") },
        { deg: 45,  key: "bt",    accent: Theme.aurora,  cp: 0xe1a7, label: Config.t("console.toggle-bluetooth") },
        { deg: 90,  key: "dnd",   accent: Theme.rose,    cp: 0xe7f4, label: Config.t("console.toggle-silence") },
        { deg: 135, key: "night", accent: Theme.gold,    cp: 0xe51c, label: Config.t("console.toggle-night") },
        { deg: 180, key: "mic",   accent: Theme.magenta, cp: 0xe02b, label: Config.t("console.toggle-mic") },
        { deg: 225, key: "cap",   accent: Theme.teal,    cp: 0xe412, label: Config.t("console.toggle-capture") },
        { deg: 270, key: "wake",  accent: Theme.cyan,    cp: 0xe8f4, label: Config.t("console.toggle-wake") },
        { deg: 315, key: "rec",   accent: Theme.rose,    cp: 0xe061, label: Config.t("console.toggle-record") }
    ]
    readonly property var powerModel: [
        { deg: 315, accent: Theme.crystal,   cp: 0xe897, cmd: ["loginctl","lock-session"] },
        { deg: 45,  accent: Theme.starlight, cp: 0xe51c, cmd: ["systemctl","suspend"] },
        { deg: 135, accent: Theme.rose,      cp: 0xe8ac, cmd: ["sh","-c","timeout 3 qs ipc -c selene call power toggle 2>/dev/null || true"] },
        { deg: 225, accent: Theme.aurora,    cp: 0xe8b8, cmd: ["sh","-c","timeout 3 qs ipc -c selene call settings toggle 2>/dev/null || true"] }
    ]
    function ringCount(r) { return r === 0 ? root.toggleModel.length : r === 1 ? root.ctrlArcs.length : r === 2 ? root.powerModel.length : 0 }
    function cycleRing() {
        root.focusRing = (root.focusRing + 1) % 3
        root.focusItem = 0
        if (root.focusRing === 1) { root.selCtrl = 0; root.showCtrl(root.ctrlArcs[0]) } else root.selCtrl = -1
    }
    function moveItem(d) {
        var n = root.ringCount(root.focusRing); if (!n) return
        root.focusItem = (root.focusItem + d + n) % n
        if (root.focusRing === 1) { root.selCtrl = root.focusItem; root.showCtrl(root.ctrlArcs[root.focusItem]) }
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
        } else if (root.focusRing === 2) {
            root.close(); Quickshell.execDetached(root.powerModel[root.focusItem].cmd)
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
    property color artAccent: Theme.cyan
    readonly property string artUrl: (Config.consoleAlbumArt && root.player) ? (root.player.trackArtUrl || "") : ""
    onArtUrlChanged: { if (artUrl === "") artAccent = Theme.cyan; else artCanvas.src = artUrl }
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
            if (src !== "") loadImage(src)
        }
        onImageLoaded: requestPaint()
        onPaint: {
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
            if (n < 1) { root.artAccent = Theme.cyan; return }
            root.artAccent = Qt.rgba(Math.min(1, r/n/255 * 1.15), Math.min(1, g/n/255 * 1.15), Math.min(1, b/n/255 * 1.15), 1)
        }
    }

    Item { id: focusSink; focus: true; Keys.onPressed: function(e){
        if ((e.modifiers & Qt.ControlModifier) && (e.key===Qt.Key_Right||e.key===Qt.Key_Left)) { CarouselManager.navigate(e.key===Qt.Key_Right?1:-1); e.accepted=true; return }
        if (e.key===Qt.Key_Tab || e.key===Qt.Key_Backtab) { root.cycleRing(); e.accepted=true; return }
        if (e.key===Qt.Key_Right || e.key===Qt.Key_Left) { if (root.focusRing<0) root.cycleRing(); else root.moveItem(e.key===Qt.Key_Right?1:-1); e.accepted=true; return }
        // ↑/↓ (and +/-) adjust the focused control arc
        if (root.focusRing===1 && (e.key===Qt.Key_Up   || e.key===Qt.Key_Plus || e.key===Qt.Key_Equal)) { root.bumpCtrl(root.focusItem,  0.05); e.accepted=true; return }
        if (root.focusRing===1 && (e.key===Qt.Key_Down || e.key===Qt.Key_Minus)) { root.bumpCtrl(root.focusItem, -0.05); e.accepted=true; return }
        if (e.key===Qt.Key_Return || e.key===Qt.Key_Enter || e.key===Qt.Key_Space) { root.activateFocused(); e.accepted=true; return }
        if (e.key === Qt.Key_Escape) { if (root.focusRing>=0) { root.focusRing=-1; root.selCtrl=-1 } else root.close(); e.accepted = true }
    } }

    // everything below scales together as one unit (per-menu scale)
    Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("console")
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }

    // ── title ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 - 345
        spacing: 2
        opacity: root.discScale
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: LunarConsoleState.username; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(22); font.weight: Theme.serifTitleWeight }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: orrery.clock; color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11); font.letterSpacing: 1 }

        // persistent connection readout — what you're actually connected to, at a glance
        // (Wi-Fi SSID · Bluetooth device · battery), instead of only on hover.
        component StatChip: Row {
            property int cp: 0
            property string value: ""
            property color tint: Theme.crystal
            spacing: 4
            Text { anchors.verticalCenter: parent.verticalCenter; text: String.fromCharCode(parent.cp)
                   font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(12); color: parent.tint
                   font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 20 }) }
            Text { anchors.verticalCenter: parent.verticalCenter; text: parent.value; color: Theme.starlight
                   font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); elide: Text.ElideRight }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 5; spacing: 16
            StatChip { visible: LunarConsoleState.wifiEnabled; cp: 0xe63e; tint: Theme.crystal
                       value: LunarConsoleState.wifiSsid || Config.t("console.toggle-wifi") }
            StatChip { visible: LunarConsoleState.btEnabled && !!LunarConsoleState.btConnected; cp: 0xe1a7
                       tint: Theme.aurora; value: LunarConsoleState.btLabel }
            StatChip { visible: LunarConsoleState.batteryPresent; cp: 0xe1a4; tint: Theme.gold
                       value: LunarConsoleState.batteryPct + "%" }
        }
    }

    // ════════════════════ the orrery ════════════════════
    Item {
        id: orrery
        anchors.centerIn: parent
        width: 520; height: 520
        scale: root.discScale

        // one wheel handler over the whole orrery: pick the arc under the pointer (band r≈200,
        // span 120°) and nudge it ±5% — the quick volume/brightness/mic gesture.
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(ev) {
                var dx = ev.x - 260, dy = ev.y - 260
                var dist = Math.sqrt(dx*dx + dy*dy)
                if (dist < 166 || dist > 234) return            // not on the slider ring
                var ang = Math.atan2(dy, dx) * 180/Math.PI
                for (var i = 0; i < root.ctrlArcs.length; i++) {
                    var c = root.ctrlArcs[i]
                    if (((ang - c.start) % 360 + 360) % 360 <= 100) {   // within this arc's sweep
                        c.set(Math.max(0, Math.min(1, c.get() + (ev.angleDelta.y > 0 ? 0.05 : -0.05))))
                        root.showCtrl(c)
                        return
                    }
                }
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
                angle: CarouselManager.tiltFor("console")
            }
        ]

        // faint orbital ring guides + slider-arc underlays — baked as one
        // luminous engraving (build-ui-assets.py console-guides); fades in on
        // the first ring's beat (the per-element pips/toggles still stagger)
        Image {
            anchors.centerIn: parent
            width: 520; height: 520
            source: Config.assetUrl("ui/console-guides.png")
            sourceSize: Qt.size(1040, 1040)
            smooth: true; asynchronous: true
            opacity: orrery.riseP(1)
            scale: 0.96 + 0.04 * orrery.riseP(1)
        }

        // ── aura — sound-reactive circular waveform (cava) when media plays ──
        Item {
            anchors.fill: parent
            visible: root.player !== null && Config.consoleCava
            // faint base ring so the rim still reads when amplitude is low
            Rectangle {
                anchors.centerIn: parent; width: 524; height: 524; radius: 262
                color: "transparent"; border.color: Qt.rgba(root.artAccent.r, root.artAccent.g, root.artAccent.b, 0.12); border.width: 8
            }
            Repeater {
                model: LunarConsoleState.cavaBands
                Item {
                    anchors.centerIn: parent
                    rotation: index * (360 / LunarConsoleState.cavaBands)
                    property real amp: (LunarConsoleState.spectrum && index < LunarConsoleState.spectrum.length) ? LunarConsoleState.spectrum[index] : 0
                    Rectangle {
                        width: 3; radius: 1.5
                        height: 3 + parent.amp * 52
                        x: -width / 2
                        y: -(260 + height)            // inner edge at the rim, grows outward
                        antialiasing: true
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(root.artAccent.r, root.artAccent.g, root.artAccent.b, 0.0) }
                            GradientStop { position: 1; color: root.artAccent }
                        }
                        Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
        DiscDecor { id: decor; opacity: orrery.riseP(5) }
        DiscCrown { discSize: 520; prog: root.prog; hourIndex: CarouselManager.indexOf("console"); z: -1 }
        // opening surge — a gold flare laps the rim as the disc summons (card-life)
        DiscSurge { anchors.centerIn: parent; width: 520; height: 520; trigger: root.visible; z: 60 }
        // ── outer rim + rotating degree ticks — last ring to rise ──
        Rectangle {
            visible: decor.frameUrl === ""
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
            RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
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
            Behavior on d { NumberAnimation { duration: 80; easing.type: Easing.OutQuad } }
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
            visible: Config.consoleParticles && Config.animations && root.playing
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

        // ── center moon + identity — first to rise ──
        MoonWidget {
            id: moon
            size: 78
            x: 260 - size / 2; y: 260 - size / 2
            opacity: orrery.riseP(0)
            scale: 0.6 + 0.4 * orrery.riseP(0)
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call calendar toggle 2>/dev/null || true"])
            }
        }

        // transient centre readout — appears under the moon while a control is adjusted
        Item {
            anchors.fill: parent; z: 60
            opacity: root.activeCtrl ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Column {
                x: 260 - width/2; y: 304; spacing: -1
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.activeCtrl ? String.fromCharCode(root.activeCtrl.cp) : ""
                        color: Theme.moonstone
                        font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(15)
                        font.variableAxes: ({ "FILL": 0, "wght": 500, "GRAD": 0, "opsz": 20 })
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.activeCtrl ? Math.round(root.activeCtrl.get()*100) + "%" : ""
                        color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(16); font.weight: Font.Bold
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.activeCtrl ? root.activeCtrl.name : ""
                    color: root.activeCtrl ? root.activeCtrl.accent : Theme.moonstone
                    font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.letterSpacing: 1
                }
            }
        }
        property string clock: ""
        // lexicon month name — Qt's "MMM" ignores the UI locale
        Timer { interval: 10000; running: root.visible; repeat: true; triggeredOnStart: true; onTriggered: { var d = new Date(); orrery.clock = Qt.formatDateTime(d, "HH:mm") + " · " + d.getDate() + " " + Config.t("calendar.month" + d.getMonth()) } }

        // ── Anneau 1 · status pips (r=78, N/E/S/W) ──
        Repeater {
            model: [
                { deg: 0,   key: "battery",  accent: Theme.aurora,  cp: 0xe1a4 },
                { deg: 90,  key: "network",  accent: Theme.crystal, cp: 0xe63e },
                { deg: 180, key: "mic",      accent: Theme.magenta, cp: 0xe029 },
                { deg: 270, key: "notif",    accent: Theme.gold,    cp: 0xe7f4 }
            ]
            Item {
                width: 26; height: 26
                x: orrery.px(orrery.rr(78, 1), modelData.deg) - 13
                y: orrery.py(orrery.rr(78, 1), modelData.deg) - 13
                opacity: orrery.riseP(1)
                property bool avail: {
                    if (modelData.key === "battery") return LunarConsoleState.batteryPresent
                    return true
                }
                Rectangle {
                    anchors.fill: parent; radius: 13
                    color: Theme.tint(Theme.indigo, 0.9)
                    border.color: parent.avail ? modelData.accent : Qt.rgba(0.5,0.5,0.55,0.4); border.width: 1
                    opacity: parent.avail ? 1 : 0.45
                    Text {
                        anchors.centerIn: parent
                        text: String.fromCharCode(modelData.cp)
                        font.family: "Material Symbols Outlined"; font.pixelSize: 13
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: parent.parent.avail ? modelData.accent : Qt.rgba(0.7,0.7,0.75,0.5)
                    }
                }
                // small badge: notif unread count / battery %
                Text {
                    anchors { bottom: parent.bottom; right: parent.right; bottomMargin: -6; rightMargin: -4 }
                    visible: (modelData.key === "notif" && JournalState.unread > 0) || (modelData.key === "battery" && parent.avail)
                    text: modelData.key === "notif" ? JournalState.unread : (LunarConsoleState.batteryPct + "")
                    color: modelData.accent; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10); font.weight: Font.Bold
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
                property bool avail: modelData.key !== "night" || LunarConsoleState.nightAvailable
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
                scale: (hov || kfocus) ? 1.06 : 1.0
                Behavior on scale { NumberAnimation { duration: 140 } }
                HoverHandler { id: th }
                HoverHalo { hovered: tog.hov; pressed: tma.pressed; tint: tog.modelData.accent }
                // keyboard focus = Genshin selection bloom (no boxy border)
                GlowBloom { active: tog.kfocus; tint: tog.modelData.accent; pad: 14; boost: 1.6 }

                Rectangle {
                    anchors.fill: parent; radius: 16
                    color: parent.on ? modelData.accent : Theme.tint(Theme.indigo, 0.95)
                    border.color: modelData.accent; border.width: parent.on ? 0 : 1
                    opacity: parent.avail ? 1 : 0.45
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Text {
                        anchors.centerIn: parent
                        text: String.fromCharCode(modelData.cp)
                        font.family: "Material Symbols Outlined"; font.pixelSize: 16
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: parent.parent.on ? Theme.void_ : modelData.accent
                    }
                }
                // persistent caption (below the tile) — brightens on hover/focus
                Text {
                    text: modelData.label
                    color: (tog.hov || tog.kfocus) ? Theme.moonstone : Theme.textSecondary
                    font.family: Theme.fontSans; font.pixelSize: Theme.cfs(Theme.textXS)
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom; anchors.topMargin: 3
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
                MouseArea {
                    id: tma
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(e) {
                        if (e.button === Qt.RightButton) {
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
                scale: 0.94 + 0.06 * orrery.riseP(3)
                property real value: modelData.get()
                // smooth the arc sweep + knob ride on every tweak (keys/wheel/drag)
                Behavior on value { enabled: Motion.on; NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                property bool kfocus: root.focusRing === 1 && root.focusItem === index
                readonly property real startA: modelData.start   // degrees, 0=3o'clock CW
                readonly property real span: 100   // 100° arcs with ~20° gaps so neighbours don't touch
                readonly property real knobAng: startA + span * Math.max(0, Math.min(1, value))

                // background 100° underlay now baked into console-guides.png
                Shape {
                    anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: modelData.accent; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 260; centerY: 260; radiusX: 200; radiusY: 200; startAngle: arc.startA; sweepAngle: arc.span * Math.max(0, Math.min(1, arc.value)) }
                    }
                }
                // knob
                Rectangle {
                    width: 12; height: 12; radius: 6; color: Theme.gold; border.color: Theme.moonstone; border.width: 1
                    x: 260 + 200 * Math.cos(arc.knobAng * Math.PI/180) - 6
                    y: 260 + 200 * Math.sin(arc.knobAng * Math.PI/180) - 6
                    scale: arc.kfocus ? 1.6 : 1.0
                    Behavior on scale { NumberAnimation { duration: 140 } }
                    GlowBloom { active: arc.kfocus; tint: Theme.gold; pad: 7; boost: 1.4 }
                }
                // name + value label outside the arc at mid-angle
                Column {
                    property real mid: arc.startA + arc.span/2
                    spacing: 0
                    x: 260 + 236 * Math.cos(mid * Math.PI/180) - width/2
                    y: 260 + 236 * Math.sin(mid * Math.PI/180) - height/2
                    // glyph + name — the Material codepoint needs its own font run
                    // (in fontSans it renders as a wrong fallback letter)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCharCode(modelData.cp)
                            color: modelData.accent
                            font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(11)
                            font.variableAxes: ({ "FILL": 0, "wght": 500, "GRAD": 0, "opsz": 20 })
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            color: modelData.accent; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10); font.weight: Font.Medium
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(arc.value * 100) + "%"
                        color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11)
                    }
                }
                // drag over the arc BAND only; presses elsewhere fall through (so toggles/
                // pips/power and the click-away scrim still receive them — fixes accidental close)
                property bool dragging: false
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

        // ── Anneau 4 · power sceptre (r=245, NW/NE/SE/SW) ──
        Repeater {
            model: root.powerModel
            Item {
                id: orb
                required property int index
                required property var modelData
                width: 22; height: 22
                x: orrery.px(orrery.rr(245, 4), modelData.deg) - 11
                y: orrery.py(orrery.rr(245, 4), modelData.deg) - 11
                opacity: orrery.riseP(4)
                property bool hov: ph.hovered
                property bool kfocus: root.focusRing === 2 && root.focusItem === index
                scale: (hov || kfocus) ? 1.1 : 1.0
                Behavior on scale { NumberAnimation { duration: 140 } }
                HoverHandler { id: ph }
                HoverHalo { hovered: orb.hov; pressed: oma.pressed; tint: orb.modelData.accent; pad: 5 }
                // keyboard focus = selection bloom, matching the toggle ring
                GlowBloom { active: orb.kfocus; tint: orb.modelData.accent; pad: 10; boost: 1.6 }
                Rectangle {
                    anchors.fill: parent; radius: 11
                    color: Theme.tint(Theme.indigo, 0.9)
                    border.color: modelData.accent; border.width: (parent.hov || parent.kfocus) ? 1.6 : 1
                    Text {
                        anchors.centerIn: parent
                        text: String.fromCharCode(modelData.cp)
                        font.family: "Material Symbols Outlined"; font.pixelSize: 12
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: modelData.accent
                    }
                }
                MouseArea { id: oma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.close(); Quickshell.execDetached(modelData.cmd) } }
            }
        }

        // ── media comet (r=168, angle = track progress) ──
        Item {
            id: comet
            anchors.fill: parent
            visible: root.player !== null
            property real frac: 0
            function refresh() { frac = (root.player && root.player.length > 0) ? Math.min(root.player.position / root.player.length, 1) : 0 }
            property real deg: frac * 360   // 0 = top, clockwise
            // trail
            Repeater {
                model: 12
                Rectangle {
                    property real t: comet.deg - index * 5
                    width: 5 - index * 0.3; height: width; radius: width/2
                    color: Theme.cyan
                    opacity: Math.max(0, 0.8 - index * 0.06)
                    x: orrery.px(168, t) - width/2
                    y: orrery.py(168, t) - width/2
                }
            }
            // head
            Rectangle {
                width: 8; height: 8; radius: 4; color: Theme.crystalEdge
                x: orrery.px(168, comet.deg) - 4
                y: orrery.py(168, comet.deg) - 4
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.player) (root.player.isPlaying ? root.player.pause() : root.player.play()) }
            }
            // refresh progress
            Timer { interval: 1000; running: root.visible && root.player !== null; repeat: true; triggeredOnStart: true; onTriggered: comet.refresh() }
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

    // clickable transport glyph for the now-playing row (prev / play-pause / next)
    component Xport: Text {
        property int cp: 0
        property bool active: true
        signal triggered()
        anchors.verticalCenter: parent.verticalCenter
        text: String.fromCharCode(cp)
        font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(16)
        font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 20 })
        color: !active ? Qt.rgba(0.75,0.82,1,0.3) : (xh.hovered ? Theme.moonstone : Theme.crystal)
        HoverHandler { id: xh; enabled: parent.active }
        MouseArea { anchors.fill: parent; anchors.margins: -3; enabled: parent.active
                    cursorShape: Qt.PointingHandCursor; onClicked: parent.triggered() }
    }

    // ── now-playing transport + title — bottom centre, ~20 px below the rim (r=258) ──
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + 258 + 20
        spacing: 10
        opacity: root.discScale
        visible: root.player !== null
        Xport { cp: 0xe045; active: !!root.player && root.player.canGoPrevious; onTriggered: if (root.player) root.player.previous() }
        Xport { cp: root.playing ? 0xe034 : 0xe037; onTriggered: { if (root.player) root.playing ? root.player.pause() : root.player.play() } }
        Xport { cp: 0xe044; active: !!root.player && root.player.canGoNext; onTriggered: if (root.player) root.player.next() }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.player ? [root.player.trackTitle, root.player.trackArtist].filter(Boolean).join("  —  ") : ""
            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11); font.weight: Font.Medium
            width: 420; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
        }
    }

    // ── footer hint ──
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + 320
        opacity: root.discScale
        text: Config.t("console.footer-hint")
        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11)
    }
    }  // scaleWrap
}
