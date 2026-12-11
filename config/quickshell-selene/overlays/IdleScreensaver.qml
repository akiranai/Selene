import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Idle screensaver (§4.14) — the "Vitrine arcanum". Per-monitor full-screen overlay
// shown while IdleState.active. Fades the desktop to deep void, intensifies the
// starfield, breathes a large central moon with a soft grey clock + weather line,
// and ORBITS the open windows around the moon as crystal cards (the switcher's art)
// on two counter-rotating elliptical rings with pseudo-3D depth. A WeatherFX layer
// renders the live conditions (rain, snow, lightning, fog, clouds, golden daylight).
// Any pointer activity dismisses instantly (hypridle on-resume also fires the
// `idle exit` IPC, covering keyboard). `screen` is set by shell.qml.
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "selene:idle"
    exclusiveZone: -1
    // hold the window through a brief exit fade — waking used to one-frame pop
    // (input is released instantly either way; only the pixels ease out)
    property bool closing: false
    visible: (IdleState.active && Config.screensaver) || closing
    Connections {
        target: IdleState
        function onActiveChanged() {
            if (!IdleState.active && Motion.on) { root.closing = true; closeHold.restart() }
            else closeHold.stop(), root.closing = false
        }
    }
    Timer { id: closeHold; interval: 160; onTriggered: root.closing = false }

    property string clock: Config.t("idle.clock_placeholder")
    property string dateLine: ""
    function tick() {
        var d = new Date()
        var h = d.getHours(), m = d.getMinutes()
        clock = (h < 10 ? "0" + h : h) + ":" + (m < 10 ? "0" + m : m)
        // lexicon day/month names — Qt.formatDate alone ignores the UI locale
        var ds = Config.t("calendar.weekday" + d.getDay()) + " " + d.getDate() + " " + Config.t("calendar.month" + d.getMonth())
        dateLine = ds.charAt(0).toUpperCase() + ds.slice(1)
    }
    Timer { interval: 5000; running: IdleState.active; repeat: true; triggeredOnStart: true; onTriggered: root.tick() }
    // refresh the forecast when the vitrine wakes (the weather line + FX read it live)
    Connections { target: IdleState; function onActiveChanged() { if (IdleState.active) WeatherData.fetch() } }

    // the heavens wander — a very slow figure-eight drift of the whole nebula
    // (skyOffset is a shader uniform: the band, clouds and procedural stars all move)
    property real driftPhase: 0
    NumberAnimation on driftPhase {
        from: 0; to: 6.2831853; duration: 600000
        loops: Animation.Infinite
        running: IdleState.active && Config.animations
    }
    // orbit clock for the vitrine — decoupled from the sky drift so the circling
    // actually READS: inner ring one revolution ≈ 80s, outer ≈ 145s (Kepler-ish)
    property real orbitPhase: 0
    NumberAnimation on orbitPhase {
        from: 0; to: 6.2831853; duration: 80000
        loops: Animation.Infinite
        running: IdleState.active && Config.animations
    }
    // shared phase clock for the card-life shader (traveling rim light + haze) —
    // 0 → 200π so the head angle and the sin/cos drift wrap near-seamlessly
    property real cardTime: 0
    NumberAnimation on cardTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: IdleState.active && Config.animations
    }
    // the night's walk clock, in minutes since the screensaver woke (9 hours ≈ 9 min, then again);
    // animations off → a still frame at nightfall
    property real walkMin: 0
    NumberAnimation on walkMin {
        id: walkAnim
        from: 0; to: 9; duration: 540000
        loops: Animation.Infinite
        running: IdleState.active && Config.animations
    }
    Connections {
        target: IdleState
        function onActiveChanged() { if (IdleState.active) { root.walkMin = 0; if (walkAnim.running) walkAnim.restart() } }
    }
    // vitrine materialisation clock — cards cascade in when the stage wakes
    property real reveal: 1
    Connections {
        target: IdleState
        function onActiveChanged() {
            if (IdleState.active) { if (Motion.on) { root.reveal = 0; revealAnim.restart() } else root.reveal = 1 }
        }
    }
    NumberAnimation { id: revealAnim; target: root; property: "reveal"; from: 0; to: 1; duration: 1800; easing.type: Easing.Linear }

    // any pointer activity wakes the desktop — set hoverEnabled so motion alone counts.
    // In preview mode (Settings test pill) motion is ignored so the user can look around;
    // click or wheel still exits.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPositionChanged: if (!IdleState.preview) IdleState.exit()
        onPressed: IdleState.exit()
        onWheel: IdleState.exit()
    }

    // ── content: fades in as a whole ───────────────────────────────────
    Item {
        id: stage
        anchors.fill: parent
        opacity: IdleState.active ? 1 : 0
        // slow dusk in, quick (but not instant) wake out
        Behavior on opacity { NumberAnimation { duration: IdleState.active ? 900 : 150; easing.type: Easing.OutCubic } }

        // opaque base hides the desktop; the cosmic nebula drifts on top (the bright starfield
        // below layers over it). Falls back to a flat deep-space gradient if the nebula is off.
        Rectangle { anchors.fill: parent; color: Theme.void_ }
        SpaceBackdrop {
            anchors.fill: parent
            skyKind: "lock"            // dedicated lock/screensaver sky (falls back to the surfaces sky)
            tintPrimary: Theme.astral; tintAccent: Theme.crystal
            opacity: 0.92
            intensityScale: 1.15   // milky-way band + clouds read stronger against the void
            skyOffset: Qt.vector2d(0.05 * Math.sin(root.driftPhase), 0.03 * Math.cos(root.driftPhase * 0.7))
            // the screensaver walks the whole night (SkyHours.walk: ~52 s per hour, 8 s to turn,
            // pre-dawn dips to near-black back into nightfall); nothing sits in the middle, so
            // the aurora keeps no calm hole and shows a little more
            hour: SkyHours.walk(root.walkMin)
            auroraScale: 1.3
            calmRadius: 0
        }
        // ── sidereal starfield — three parallax layers inside one slowly turning
        // wheel (40 min/rev). Per-LAYER drift instead of per-star: ~220 stars from
        // 33 running animations (the old flat field ran 150).
        Item {
            id: wheel
            anchors.centerIn: parent
            width: Math.ceil(Math.hypot(root.width, root.height))   // corners stay populated while rotating
            height: width
            RotationAnimation on rotation {
                from: 0; to: 360; duration: 2400000
                loops: Animation.Infinite
                running: stage.visible && Config.animations
            }
            Repeater {
                model: [
                    { n: 120, amp: 6,  size: 1.2, tw: false },   // far
                    { n: 70,  amp: 14, size: 1.6, tw: false },   // mid
                    { n: 30,  amp: 26, size: 2.6, tw: true }     // near — the only twinklers
                ]
                Item {
                    id: starLayer
                    required property var modelData
                    anchors.fill: parent
                    property real sway: 0
                    SequentialAnimation on sway {
                        loops: Animation.Infinite; running: stage.visible && Config.animations
                        NumberAnimation { to: 1;  duration: 60000 + starLayer.modelData.amp * 2400; easing.type: Easing.InOutSine }
                        NumberAnimation { to: -1; duration: 60000 + starLayer.modelData.amp * 2400; easing.type: Easing.InOutSine }
                    }
                    transform: Translate { x: starLayer.sway * starLayer.modelData.amp; y: starLayer.sway * starLayer.modelData.amp * 0.6 }
                    Repeater {
                        model: starLayer.modelData.n
                        Rectangle {
                            width: starLayer.modelData.size * (0.7 + Math.random() * 0.6); height: width; radius: width / 2
                            color: Math.random() < 0.12 ? Theme.gold : Theme.starlight
                            x: Math.random() * wheel.width
                            y: Math.random() * wheel.height
                            opacity: starLayer.modelData.tw ? 0.9 : 0.25 + Math.random() * 0.55
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite; running: stage.visible && starLayer.modelData.tw && Config.animations
                                NumberAnimation { to: 0.2;  duration: 1400 + Math.random() * 2200 }
                                NumberAnimation { to: 0.95; duration: 1400 + Math.random() * 2200 }
                            }
                        }
                    }
                }
            }
        }

        // ── majestic comet — a rare slow traveller (9-12s) crossing the vitrine,
        // the screensaver's "did you see that?" moment. Random 45-120s intervals.
        Item {
            id: bigComet
            property real p: 1.0                  // 1 = landed/idle (invisible)
            property real fromX: 0; property real fromY: 0
            property real toX: 1; property real toY: 1
            visible: opacity > 0.01
            x: fromX + (toX - fromX) * p
            y: fromY + (toY - fromY) * p
            rotation: Math.atan2(toY - fromY, toX - fromX) * 180 / Math.PI
            opacity: p < 0.08 ? p / 0.08 : p > 0.85 ? Math.max(0, (1 - p) / 0.15) : 1
            Rectangle {   // tapering starlight tail
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                width: 220; height: 2.5; radius: 1.2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.7; color: Theme.tint(Theme.starlight, 0.35) }
                    GradientStop { position: 1.0; color: Theme.tint(Theme.moonstone, 0.9) }
                }
            }
            Rectangle {   // head
                width: 5; height: 5; radius: 2.5; color: Theme.moonstone
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right; anchors.rightMargin: -2
            }
        }
        Timer {
            running: IdleState.active && Config.screensaver && Motion.on
            repeat: true
            interval: 45000 + Math.random() * 75000
            onTriggered: {
                interval = 45000 + Math.random() * 75000
                var fy = root.height * (0.08 + Math.random() * 0.3)
                bigComet.fromX = -260
                bigComet.fromY = fy
                bigComet.toX = root.width + 260
                bigComet.toY = fy + root.height * (0.15 + Math.random() * 0.3)
                cometFlight.restart()
            }
        }
        NumberAnimation { id: cometFlight; target: bigComet; property: "p"; from: 0; to: 1; duration: 9000 + Math.random() * 3000 }

        // ── weather ambience · background slice (fog banks, cloud wisps, sun glow) ──
        WeatherFX {
            anchors.fill: parent
            code: WeatherData.code; wind: WeatherData.windSpeed
            active: IdleState.active && Config.screensaver
        }

        // ── the vitrine — open windows as crystal cards orbiting the moon on two
        // counter-rotating elliptical rings; depth (sin of the orbit angle) drives
        // z / scale / opacity so cards pass behind the moon at the top of the
        // ellipse and in front at the bottom ──
        readonly property real orbitCx: root.width / 2
        readonly property real orbitCy: root.height / 2
        readonly property real minDim: Math.min(root.width, root.height)

        // ── golden orbit rings — the exact paths the crystal cards ride. The card
        // math squashes the circle ×0.42 then applies the tiltC/tiltS matrix, which
        // is a pure rotation of −18°: an Item rotation reproduces it exactly.
        // Static geometry → one cached MSAA texture; do NOT bind the angles to
        // orbitPhase (that would re-tessellate every frame, for hours). ──
        Repeater {
            model: [0.30, 0.44]
            Shape {
                id: ring
                required property real modelData
                readonly property real ringR: stage.minDim * modelData
                width: ringR * 2 + 8; height: ringR * 0.42 * 2 + 8
                x: stage.orbitCx - width / 2; y: stage.orbitCy - height / 2
                rotation: -18
                z: 0
                opacity: 0.9 * root.reveal
                layer.enabled: true
                layer.samples: 4
                ShapePath {   // whisper-thin full ellipse
                    strokeColor: Theme.tint(Theme.gold, 0.10); strokeWidth: 1.1
                    fillColor: "transparent"
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2
                                   radiusX: ring.ringR; radiusY: ring.ringR * 0.42
                                   startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {   // near-side emphasis (the bottom arc, where cards pass in front)
                    strokeColor: Theme.tint(Theme.gold, 0.20); strokeWidth: 1.4
                    fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2
                                   radiusX: ring.ringR; radiusY: ring.ringR * 0.42
                                   startAngle: 25; sweepAngle: 130 }
                }
            }
        }
        // ── energy pulses on the rings — a bright bead occasionally swooshes a
        // 100° arc of each orbit (same ellipse+tilt math as the cards) ──
        Repeater {
            model: [ {f: 0.30, dur: 2200}, {f: 0.44, dur: 2800} ]
            Item {
                id: ringPulse
                required property var modelData
                required property int index
                property real p: 1
                property real a0: 0
                readonly property real ang: a0 + p * 1.745329          // 100° sweep
                readonly property real rr: stage.minDim * modelData.f
                readonly property real pex: Math.cos(ang) * rr
                readonly property real pey: Math.sin(ang) * rr * 0.42
                x: stage.orbitCx + pex * 0.95106 - pey * -0.30902 - width / 2
                y: stage.orbitCy + pex * -0.30902 + pey * 0.95106 - height / 2
                width: 16; height: 16
                z: 0.03
                visible: p > 0.01 && p < 0.99
                opacity: Math.sin(Math.PI * Math.max(0, Math.min(1, p))) * 0.85 * root.reveal
                Image { anchors.fill: parent; source: Config.assetUrl("switcher/mote.png"); sourceSize: Qt.size(16, 16); smooth: true }
                NumberAnimation { id: ringFlight; target: ringPulse; property: "p"; from: 0; to: 1 }
                Timer {
                    running: IdleState.active && Config.animations
                    repeat: true
                    interval: 10000 + Math.random() * 10000
                    onTriggered: {
                        interval = 10000 + Math.random() * 10000
                        ringPulse.a0 = Math.random() * 6.2831853
                        ringFlight.duration = ringPulse.modelData.dur
                        ringFlight.restart()
                    }
                }
            }
        }

        // ── small distant worlds adrift on the orbit plane — always behind the
        // cards (z 0.02), riding the same ellipse+tilt math on the orbitPhase clock ──
        Repeater {
            model: [ {f: 0.44, ph: 0.9, spd: 0.22, d: 64}, {f: 0.44, ph: 3.6, spd: 0.22, d: 42},
                     {f: 0.30, ph: 2.2, spd: 0.30, d: 30} ]
            Image {
                required property var modelData
                readonly property real ang: modelData.ph + root.orbitPhase * modelData.spd
                readonly property real rr: stage.minDim * modelData.f
                readonly property real pex: Math.cos(ang) * rr
                readonly property real pey: Math.sin(ang) * rr * 0.42
                x: stage.orbitCx + pex * 0.95106 - pey * -0.30902 - width / 2
                y: stage.orbitCy + pex * -0.30902 + pey * 0.95106 - height / 2
                width: modelData.d; height: width
                z: 0.02
                source: Config.assetUrl("switcher/world.png")
                smooth: true; mipmap: true; asynchronous: true
                opacity: (0.35 + 0.30 * ((Math.sin(ang) + 1) / 2)) * root.reveal
            }
        }

        // ── gold dust motes adrift through the vitrine (hashed rest positions,
        // gentle sway + twinkle) ──
        Repeater {
            model: 8
            Image {
                required property int index
                source: Config.assetUrl("switcher/mote.png")
                sourceSize: Qt.size(16, 16)
                width: 4 + (index % 3) * 2; height: width
                z: 0.05
                property real ph: 0
                x: root.width  * ((index * 0.618034 + 0.21) % 1) + Math.sin(ph + index * 2.4) * 20
                y: root.height * ((index * 0.381966 + 0.11) % 0.85) + Math.cos(ph * 0.7 + index) * 14
                opacity: (0.2 + 0.45 * Math.abs(Math.sin(ph * 0.9 + index * 1.3))) * root.reveal
                NumberAnimation on ph { from: 0; to: 6.2831853; duration: 13000 + (index % 5) * 2800
                    loops: Animation.Infinite; running: IdleState.active && Config.animations }
            }
        }

        // ── launch streaks — the moon deals the cards: as the vitrine wakes, a
        // comet streak flies from the moon to each card slot (first 40% of the
        // card's cascade window; the card materialises where it lands). Derived
        // entirely from the shared reveal clock — no timers of its own. ──
        Repeater {
            model: ToplevelManager ? Math.min(8, ToplevelManager.toplevels.values.length) : 0
            delegate: Item {
                id: streak
                required property int index
                // mirror of the card delegate's orbit math (ring/ellipse/tilt)
                readonly property bool inner: index < 3
                readonly property int  ringCount: inner ? Math.min(3, ToplevelManager.toplevels.values.length)
                                                        : Math.max(1, Math.min(8, ToplevelManager.toplevels.values.length) - 3)
                readonly property real ringR: stage.minDim * (inner ? 0.30 : 0.44)
                readonly property real ang: ((inner ? index : index - 3) / ringCount) * 6.2831853
                                            + root.orbitPhase * (inner ? 1.0 : 0.55)
                readonly property real ex: Math.cos(ang) * ringR
                readonly property real ey: Math.sin(ang) * ringR * 0.42
                readonly property real toX: stage.orbitCx + ex * 0.95106 - ey * -0.30902
                readonly property real toY: stage.orbitCy + ex * -0.30902 + ey * 0.95106
                readonly property real sp: Math.min(1, streakCas.p / 0.4)
                Cascade { id: streakCas; index: streak.index; progress: root.reveal; lead: 0.1; beat: 0.07; span: 0.5 }
                visible: sp > 0.02 && sp < 0.98
                x: stage.orbitCx + (toX - stage.orbitCx) * sp
                y: stage.orbitCy + (toY - stage.orbitCy) * sp
                rotation: Math.atan2(toY - stage.orbitCy, toX - stage.orbitCx) * 180 / Math.PI
                z: 0.45   // under the moon column (0.5), over the rings
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    width: 110; height: 2; radius: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.65; color: Theme.tint(Theme.cyan, 0.45) }
                        GradientStop { position: 1.0; color: Theme.tint(Theme.moonstone, 0.9) }
                    }
                }
                Rectangle {
                    width: 4; height: 4; radius: 2; color: Theme.moonstone
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right; anchors.rightMargin: -1.5
                }
            }
        }

        Repeater {
            model: ToplevelManager ? Math.min(8, ToplevelManager.toplevels.values.length) : 0
            delegate: Item {
                id: card
                required property int index
                property var modelData: ToplevelManager.toplevels.values[index] || null
                // ring assignment: first 3 inner (larger, faster), rest outer (counter-rotating)
                readonly property bool inner: index < 3
                readonly property int  ringCount: inner ? Math.min(3, ToplevelManager.toplevels.values.length)
                                                        : Math.max(1, Math.min(8, ToplevelManager.toplevels.values.length) - 3)
                readonly property int  ringIdx: inner ? index : index - 3
                readonly property real ringR: stage.minDim * (inner ? 0.30 : 0.44)
                // planets share a direction; the outer ring is slower (Kepler-ish)
                readonly property real ringSpeed: inner ? 1.0 : 0.55
                readonly property real ang: (ringIdx / ringCount) * 6.2831853 + root.orbitPhase * ringSpeed
                // depth 0 (far side, behind the moon) → 1 (near side, in front)
                readonly property real depth: (Math.sin(ang) + 1) / 2
                // one inclined system: squash the orbit into an ellipse, then tilt
                // the whole plane −18° — the crystals sweep a planet-like axis
                readonly property real tiltC: 0.95106   // cos(−18°)
                readonly property real tiltS: -0.30902  // sin(−18°)
                readonly property real ex: Math.cos(ang) * ringR
                readonly property real ey: Math.sin(ang) * ringR * 0.42
                width: inner ? 152 : 118
                height: width * 1.9
                x: stage.orbitCx + ex * tiltC - ey * tiltS - width / 2
                y: stage.orbitCy + ex * tiltS + ey * tiltC - height / 2
                // cards passing over the clock/date block melt into the moonlight —
                // proximity of the FINAL position (the tilt moved the crossing point)
                readonly property real textShade: Math.max(0, 1 - Math.hypot((x + width / 2 - stage.orbitCx) / 300,
                                                                             (y + height / 2 - (stage.orbitCy + 150)) / 230))
                z: depth                        // moon/clock column sits at z 0.5
                scale: (0.72 + 0.46 * depth) * (IdleState.active ? 1 : 0.92)
                // the card materialises only once its launch streak lands (cascade p > 0.35);
                // landFlash is the rim flare bell around the landing, fed to the shader
                readonly property real landP: Math.max(0, (cardCas.p - 0.35) / 0.65)
                readonly property real landFlash: Math.max(0, 1 - Math.abs((cardCas.p - 0.5) / 0.2))
                opacity: (0.50 + 0.45 * depth) * (1 - 0.8 * textShade) * landP
                Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.InCubic } }
                transform: IdleBob { phase: card.index; amp: 4; period: 6200; active: stage.visible }

                // staggered materialisation when the vitrine wakes
                Cascade { id: cardCas; index: card.index; progress: root.reveal; lead: 0.1; beat: 0.07; span: 0.5 }

                // radiant backglow — depth-weighted, breathing on the card-life clock
                Image {
                    anchors.fill: parent
                    anchors.margins: -Math.round(parent.width * 0.45)
                    source: Config.assetUrl("switcher/card-halo.png")
                    fillMode: Image.Stretch
                    sourceSize: Qt.size(240, 410)
                    smooth: true; asynchronous: true
                    opacity: (0.15 + 0.45 * card.depth) * (0.75 + 0.25 * Math.sin(root.cardTime * 1.2))
                }

                // crystal art + masked frozen capture — the switcher idiom (glow
                // margin baked at 26% of the card width on every side)
                Image {
                    anchors.fill: parent
                    anchors.margins: -Math.round(parent.width * 0.26)
                    source: Config.assetUrl("switcher/crystal-card.png")
                    fillMode: Image.Stretch
                    sourceSize: Qt.size(237, 456)
                    smooth: true; mipmap: true; asynchronous: true
                }
                // living border + inner haze — the card-life shader lights a gold
                // highlight traveling around the rim, pops sparkles along it and
                // drifts a nebula haze inside the hex; front cards are loudest
                Image { id: rimSrc;  visible: false; anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
                        source: Config.assetUrl("switcher/crystal-rim.png")
                        sourceSize: Qt.size(237, 456); mipmap: true; asynchronous: true }
                Image { id: maskSrc; visible: false; anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
                        source: Config.assetUrl("switcher/crystal-mask.png")
                        sourceSize: Qt.size(237, 456); mipmap: true; asynchronous: true }
                Loader {
                    id: memLoader
                    anchors.fill: parent
                    anchors.margins: -Math.round(parent.width * 0.26)   // same canvas as the card art → mask aligns
                    active: IdleState.active && Config.screensaver
                    source: Qt.resolvedUrl("ArcanumPreview.qml")
                }
                Binding { target: memLoader.item; property: "win"; value: card.modelData; when: memLoader.status === Loader.Ready }
                Binding { target: memLoader.item; property: "revealed"; value: true; when: memLoader.status === Loader.Ready }
                Binding { target: memLoader.item; property: "dim"; value: 1.0; when: memLoader.status === Loader.Ready }
                Binding { target: memLoader.item; property: "maskUrl"; value: Config.assetUrl("switcher/crystal-mask.png"); when: memLoader.status === Loader.Ready }
                property bool memShown: memLoader.item ? memLoader.item.showing : false

                // (declared after the preview Loader so it paints above the capture,
                // below the icon/label that follow)
                ShaderEffect {
                    anchors.fill: parent
                    anchors.margins: -Math.round(parent.width * 0.26)
                    // extra sky above the texture canvas so the crown plume can
                    // bloom to full height (the shader remaps sampling via topExt)
                    anchors.topMargin: -Math.round(parent.width * 0.66)
                    property real topExt: Math.round(parent.width * 0.40) / Math.max(1, height)
                    fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
                    blending: true
                    property real time: root.cardTime
                    property real seed: card.index
                    property real boost: 0.2 + 0.8 * card.depth
                    property real smokeAmp: 0.9
                    property real flash: card.landFlash
                    property real surge: 0
                    property real fireAmp: 1
                    property real plumeAmp: 1
                    property color goldC: Theme.gold
                    property color starC: Theme.starlight
                    property color astralC: Theme.astral
                    property color crystalC: Theme.crystal
                    property var rimTex: rimSrc
                    property var maskTex: maskSrc
                }

                // occasional glint sweep — only near-front cards arm their timer,
                // sparse cadence for an hours-long surface
                CardGlint {
                    anchors.fill: parent
                    anchors.margins: -Math.round(parent.width * 0.26)
                    maskUrl: Config.assetUrl("switcher/crystal-mask.png")
                    armed: card.depth > 0.78 && IdleState.active && Config.animations
                    minDelay: 14000
                    spread: 20000
                }
                // loose sparkles around the card as it swings to the front;
                // the phase animations self-suspend when it recedes
                Repeater {
                    model: 3
                    Image {
                        required property int index
                        readonly property real frontness: Math.max(0, (card.depth - 0.7) / 0.3)
                        visible: card.depth > 0.7
                        source: Config.assetUrl("switcher/sparkle.png")
                        sourceSize: Qt.size(22, 22)
                        width: index % 2 ? 7 : 10; height: width
                        property real ph: 0
                        x: card.width * (0.02 + index * 0.42) - 16 + Math.sin(ph + index * 2.1) * 12
                        y: card.height * (0.12 + index * 0.30) + Math.cos(ph * 0.8 + index) * 9
                        opacity: frontness * (0.25 + 0.4 * Math.abs(Math.sin(ph + index)))
                        NumberAnimation on ph {
                            from: 0; to: 6.2831853; duration: 8000 + index * 2100
                            loops: Animation.Infinite
                            running: card.depth > 0.7 && IdleState.active && Config.animations
                        }
                    }
                }

                // themed app icon with first-letter fallback; recedes to a small
                // crest at the card's foot once the capture shows
                Image {
                    id: cardIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: parent.memShown ? parent.height * 0.33 : 0
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    width: parent.memShown ? 30 : 46; height: width
                    Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    source: {
                        var e = DesktopEntries.heuristicLookup(card.modelData && card.modelData.appId ? card.modelData.appId : "")
                        return (e && e.icon) ? Config.iconUrl(e.icon) : ""
                    }
                    fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
                    visible: status === Image.Ready
                    opacity: 0.92
                }
                Text {
                    anchors.centerIn: parent
                    visible: cardIcon.status !== Image.Ready && !card.memShown
                    text: (card.modelData && card.modelData.appId ? card.modelData.appId : "?").substring(0, 1).toUpperCase()
                    color: Theme.moonstone
                    font.pixelSize: 34
                    font.family: Theme.fontSerif
                    opacity: 0.8
                }
                // name beneath the crystal (collection style), fading with depth
                Text {
                    anchors.top: parent.bottom; anchors.topMargin: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width + 44; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: card.modelData && card.modelData.appId ? card.modelData.appId : ""
                    color: Qt.rgba(0.97, 0.98, 1.0, 1.0)
                    style: Text.Raised; styleColor: Qt.rgba(0, 0, 0.05, 0.8)
                    font.family: Theme.fontSerif; font.pixelSize: 12; font.weight: Font.Medium
                    opacity: 0.25 + 0.65 * card.depth
                }
            }
        }

        // ── central breathing moon + clock + weather line ──────────────
        // z 0.5: orbit cards pass behind (depth < 0.5) and in front (depth > 0.5)
        Column {
            anchors.centerIn: parent
            spacing: 26
            z: 0.5
            MoonWidget {
                size: 260
                anchors.horizontalCenter: parent.horizontalCenter
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.clock
                color: Theme.moonstone                  // warm ivory (was flat grey)
                opacity: 0.62
                font.pixelSize: 60
                font.family: Theme.fontSerif
                font.letterSpacing: 4
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.dateLine
                color: Theme.moonstone
                opacity: 0.45
                font.pixelSize: 17
                font.family: Theme.fontSans
                font.letterSpacing: 2
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                visible: WeatherData.temp !== undefined && WeatherData.code >= 0
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: WeatherData.decode(WeatherData.code).g
                    color: WeatherData.decode(WeatherData.code).col
                    font.pixelSize: 16
                    opacity: 0.75
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(WeatherData.temp) + "°  ·  " + Config.weatherPlace
                    color: Qt.rgba(0.82, 0.85, 0.92, 1.0)
                    opacity: 0.45
                    font.pixelSize: 14
                    font.family: Theme.fontSans
                    font.letterSpacing: 1.5
                }
            }
        }

        // ── weather ambience · foreground slice (rain, snow, lightning, motes) ──
        WeatherFX {
            anchors.fill: parent
            z: 2
            foreground: true
            code: WeatherData.code; wind: WeatherData.windSpeed
            active: IdleState.active && Config.screensaver
        }
    }
}
