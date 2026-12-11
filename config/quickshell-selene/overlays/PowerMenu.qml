import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Power menu (§4.12 · power-menu/POWER-MENU.md) — Alimentation, a centered-disc carousel
// surface aligned with the Almanach/Console family: 520px frosted disc, gold rim + rotating
// ticks, six action orbs on a ring (r=175), a live phase moon at centre, and the focused
// action's name as the title. Triggered by the bar power icon / console "Éteindre" via
// `power toggle` IPC. Arrow/letter navigation, Enter confirms (Éteindre double-confirms), Esc.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1   // span under the bar's 30px zone so the blur covers the full screen (no sharp top strip)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:power"

    IpcHandler { target: "power"; function toggle(): void { root.toggle() } }

    // ext-background-effect: frost the whole surface behind the dimmed scrim (was a layer rule)
    BackgroundEffect.blurRegion: Region { item: root.contentItem }

    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "power" && root.visible) root.close()
        }
    }

    // glyph from a hex codepoint string — keeps Material Symbols PUA chars out of the source
    function glyph(cp) { return String.fromCharCode(parseInt(cp, 16)) }

    // 6 actions at clock positions (screen coords, 0°=right, +clockwise, -90°=top).
    // Order is clockwise so arrow-stepping moves radially round the ring. key = letter shortcut.
    property var options: [
        { angle: -90,  cp: "e897", label: Config.t("power.lock"),       accent: Theme.crystal, hot: false, key: Qt.Key_L, kl: "L", cmd: ["loginctl", "lock-session"] },
        { angle: -30,  cp: "e51c", label: Config.t("power.suspend"),    accent: Theme.crystal, hot: false, key: Qt.Key_V, kl: "V", cmd: ["systemctl", "suspend"] },
        { angle:  30,  cp: "e8ac", label: Config.t("power.poweroff"),   accent: Theme.rose,    hot: true,  key: Qt.Key_E, kl: "E", cmd: ["systemctl", "poweroff"] },
        { angle:  90,  cp: "e5d5", label: Config.t("power.reboot"),     accent: Theme.crystal, hot: false, key: Qt.Key_R, kl: "R", cmd: ["systemctl", "reboot"] },
        { angle: 150,  cp: "e9ba", label: Config.t("power.logout"),     accent: Theme.crystal, hot: false, key: Qt.Key_D, kl: "D", cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },   // 0.56+: Lua dispatchers only
        { angle: -150, cp: "e855", label: Config.t("power.hibernate"),  accent: Theme.crystal, hot: false, key: Qt.Key_H, kl: "H", cmd: ["systemctl", "hibernate"] }
    ]
    // ── minuterie (sleep-timer) sub-mode — same six clock positions, timer chips.
    // T (or the pip under the moon) flips the ring; picking a chip arms
    // SleepTimerState and closes. Top half = Veille, bottom half = Arrêt.
    property bool timerMode: false
    readonly property var timerOptions: [
        { angle: -150, cp: "e51c", label: Config.t("power.timerSuspendIn") + "15" + Config.t("power.timerMin"),  accent: Theme.crystal, key: Qt.Key_1, kl: "1", act: "suspend",  min: 15 },
        { angle: -90,  cp: "e51c", label: Config.t("power.timerSuspendIn") + "30" + Config.t("power.timerMin"),  accent: Theme.crystal, key: Qt.Key_2, kl: "2", act: "suspend",  min: 30 },
        { angle: -30,  cp: "e51c", label: Config.t("power.timerSuspendIn") + "60" + Config.t("power.timerMin"),  accent: Theme.crystal, key: Qt.Key_3, kl: "3", act: "suspend",  min: 60 },
        { angle:  30,  cp: "e8ac", label: Config.t("power.timerPoweroffIn") + "60" + Config.t("power.timerMin"), accent: Theme.rose,    key: Qt.Key_6, kl: "6", act: "poweroff", min: 60 },
        { angle:  90,  cp: "e8ac", label: Config.t("power.timerPoweroffIn") + "30" + Config.t("power.timerMin"), accent: Theme.rose,    key: Qt.Key_5, kl: "5", act: "poweroff", min: 30 },
        { angle: 150,  cp: "e8ac", label: Config.t("power.timerPoweroffIn") + "15" + Config.t("power.timerMin"), accent: Theme.rose,    key: Qt.Key_4, kl: "4", act: "poweroff", min: 15 }
    ]
    readonly property var ringModel: timerMode ? timerOptions : options

    property int  selected: 0
    property bool arming: false               // Éteindre first-press → awaiting confirm
    readonly property real ringR: 175
    readonly property var  sel: ringModel[selected]
    readonly property string titleText: SleepTimerState.armed ? (Config.t("power.timerArmed") + " · " + SleepTimerState.mmss())
        : arming ? Config.t("power.confirm")
        : timerMode && !sel ? Config.t("power.timerTitle")
        : (sel ? sel.label : "")
    property real moonPhase: 0.5

    function open() {
        closeAnim.stop(); eclipseGlow = 0
        ModalState.requestOpen("power"); selected = 0; arming = false; timerMode = false
        moonPhase = LunarConsoleState.phaseAt(new Date())
        visible = true; openAnim.restart(); focusItem.forceActiveFocus()
    }
    function close()  { if (closeAnim.running) return; openAnim.stop(); ModalState.released("power"); arming = false; closeAnim.restart() }
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed
    function step(d)  { selected = (selected + d + ringModel.length) % ringModel.length; arming = false }
    function selectKey(k) { for (var i=0;i<ringModel.length;i++) if (ringModel[i].key === k) { selected = i; arming = false; return true } return false }
    function confirm() {
        var o = ringModel[selected]; if (!o) return
        if (root.timerMode) { SleepTimerState.arm(o.act, o.min); close(); return }
        if (o.hot && !arming) { arming = true; armTimer.restart(); return }   // dangerous → arm
        close(); if (o.cmd) Quickshell.execDetached(o.cmd)
    }
    Timer { id: armTimer; interval: 3000; onTriggered: root.arming = false }

    // open/close driver (prog 0=closed → 1=open), matching the disc family
    property real prog: 0
    property real eclipseGlow: 0   // gold rim flash while the disc collapses
    // shared phase clock for the card-life shader (0 -> 200 pi wraps seamlessly)
    property real lifeTime: 0
    NumberAnimation on lifeTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: root.visible && Motion.on
    }
    NumberAnimation { id: openAnim;  target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Easing.OutCubic }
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
    // staggered reveal window for orb i (moon rises first, orbs follow clockwise)
    function orbP(i) { var p = Math.min(prog, ringFlip); var t = Math.max(0, Math.min(1, (p - 0.12 - i * 0.06) / 0.45)); return 1 - Math.pow(1 - t, 3) }
    // T / pip flips power ↔ timer chips — replay the orb cascade so the swap reads
    property real ringFlip: 1
    onTimerModeChanged: if (Motion.on && visible) { ringFlipAnim.stop(); ringFlip = 0; ringFlipAnim.restart() }
    NumberAnimation { id: ringFlipAnim; target: root; property: "ringFlip"; from: 0; to: 1; duration: 420; easing.type: Easing.Linear }

    // ── shared ambience: pointer parallax (CosmicBackdropWindow reads ModalState) ──
    readonly property real parNX: parHover.hovered ? (parHover.point.position.x / width - 0.5) * 2 : 0
    readonly property real parNY: parHover.hovered ? (parHover.point.position.y / height - 0.5) * 2 : 0
    Binding { target: ModalState; property: "parX"; value: root.parNX; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: root.parNY; when: root.visible && Motion.on }

    FocusScope {
        id: focusItem
        anchors.fill: parent
        Keys.onPressed: function(e) {
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Right) { CarouselManager.next(); e.accepted = true; return }
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Left)  { CarouselManager.prev(); e.accepted = true; return }
            if (e.key === Qt.Key_T) { root.timerMode = !root.timerMode; root.selected = 0; root.arming = false; e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { if (root.timerMode) { root.timerMode = false; root.selected = 0 } else root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { root.confirm(); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { root.step(1); e.accepted = true }
            else if (e.key === Qt.Key_Left  || e.key === Qt.Key_Up)   { root.step(-1); e.accepted = true }
            else if (root.selectKey(e.key)) { e.accepted = true }
        }

        // backdrop is the shared CosmicBackdropWindow (continuous across carousel swaps)
        MouseArea { anchors.fill: parent; onClicked: root.close() }
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }

        // everything below scales together as one unit (per-menu scale)
        Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("power")

        // ── title: the focused action's name (serif, above the disc) ──────────
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 - 345
            text: root.titleText
            color: root.arming ? Theme.rose : Theme.moonstone
            font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(Theme.textTitle); font.weight: Theme.serifTitleWeight
            opacity: root.prog
            Behavior on color { ColorAnimation { duration: 180 } }
        }

        // ════════════════════ the disc ════════════════════
        Item {
            id: disc
            // opening surge — a gold flare laps the rim as the disc summons (card-life)
            DiscSurge { anchors.fill: parent; trigger: root.visible; z: 60 }
            anchors.centerIn: parent
            width: 520; height: 520
            readonly property real cx: 260
            readonly property real cy: 260
            // open: gentle settle · close: collapse toward the centre (eclipse)
            scale: (0.94 + root.prog * 0.06) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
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
                    angle: CarouselManager.tiltFor("power")
                }
            ]

            // disc interior is transparent — the shared SpaceBackdrop shows through, matching
            // the Almanach (no filled circle; only rings/ticks/orbs/moon are drawn).
            // decorative guide rings
            Repeater {
                model: [120, 180]
                Rectangle { anchors.centerIn: parent; width: modelData*2; height: width; radius: width
                    color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
            }
            // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
            DiscDecor { id: decor }
            DiscCrown { discSize: 520; prog: root.prog; hourIndex: CarouselManager.indexOf("power"); z: -1 }
            // outer gold rim
            Rectangle { visible: decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258
                color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
            // rotating tick ring (clock-face: major every 30°/6 ticks)
            Item {
                anchors.centerIn: parent; width: 516; height: 516
                RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
                Repeater {
                    model: 72
                    Rectangle { width: 1; height: index%6===0 ? 7 : 3
                        color: Theme.tint(Theme.gold, index%6===0 ? 0.5 : 0.25)
                        x: 258 - width/2; y: 0
                        transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } }
                }
            }

            // ── centre phase moon (painted surface + phase shader) ──
            MoonWidget {
                id: moonCanvas
                size: 92
                anchors.centerIn: parent
                opacity: Math.min(1, root.prog * 2)   // the moon rises first
                scale: 0.6 + 0.4 * Math.min(1, root.prog * 2)
                autoPhase: false
                phase: root.moonPhase
                sparkle: false
            }

            // ── minuterie pip (under the moon) — toggles the timer sub-mode;
            // rose while a timer is armed (clicking it then cancels)
            Rectangle {
                width: 32; height: 32; radius: 16
                x: disc.cx - 16; y: disc.cy + 64
                color: Theme.tint(Theme.indigo, 0.9)
                border.color: SleepTimerState.armed ? Theme.rose : (root.timerMode ? Theme.gold : Theme.crystal)
                border.width: root.timerMode ? 2 : 1
                Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 180 } }
                opacity: Math.min(1, root.prog * 2)
                HoverHandler { id: tph }
                HoverHalo { hovered: tph.hovered; tint: SleepTimerState.armed ? Theme.rose : Theme.crystal; pad: 4 }
                Text {
                    anchors.centerIn: parent
                    text: root.glyph("e425")   // timer
                    font.family: "Material Symbols Outlined"; font.pixelSize: 16
                    font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                    color: SleepTimerState.armed ? Theme.rose : (root.timerMode ? Theme.gold : Theme.crystal)
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (SleepTimerState.armed) SleepTimerState.cancel()
                        else { root.timerMode = !root.timerMode; root.selected = 0 }
                    }
                }
            }

            // ── armed countdown — a closing ring just inside the rim + mm:ss readout ──
            Shape {
                anchors.fill: parent
                visible: opacity > 0.01
                opacity: SleepTimerState.armed ? 1 : 0
                scale: SleepTimerState.armed ? 1 : 0.96
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 220 } }
                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                antialiasing: true; preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: SleepTimerState.action === "poweroff" ? Theme.rose : Theme.crystal
                    strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 260; centerY: 260; radiusX: 238; radiusY: 238; startAngle: -90; sweepAngle: 360 * SleepTimerState.frac }
                }
            }
            Text {
                visible: opacity > 0.01
                opacity: SleepTimerState.armed ? 1 : 0
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 220 } }
                anchors.horizontalCenter: parent.horizontalCenter
                y: disc.cy + 104
                text: SleepTimerState.mmss()
                color: SleepTimerState.action === "poweroff" ? Theme.rose : Theme.crystal
                font.family: Theme.fontMono; font.pixelSize: Theme.cfs(14); font.weight: Font.Bold
            }

            // ── six action orbs on the ring (power actions, or timer chips in timerMode) ──
            Repeater {
                model: root.ringModel
                Item {
                    id: orb
                    property bool seld: index === root.selected
                    property bool armed: seld && root.arming
                    // staggered reveal: each orb sweeps into its clock position on its beat
                    property real op: root.orbP(index)
                    property real rad: (modelData.angle - 10 * (1 - op)) * Math.PI / 180
                    property color accent: modelData.accent
                    width: 84; height: 84
                    x: disc.cx + Math.cos(rad) * root.ringR * (0.85 + 0.15 * op) - width/2
                    y: disc.cy + Math.sin(rad) * root.ringR * (0.85 + 0.15 * op) - height/2
                    opacity: op
                    scale: (0.8 + 0.2 * op) * (seld ? 1.0 : hov.lift)
                    HoverHalo { hovered: hov.hovered && !orb.seld; tint: orb.accent; pad: 2; strength: 0.22 }

                    // selection glow halo — same colour as the orb
                    Rectangle {
                        anchors.centerIn: body
                        width: 94; height: 94; radius: 47
                        color: Qt.rgba(orb.accent.r, orb.accent.g, orb.accent.b, 0.16)
                        // crossfade as the selection steps: visible no longer gates the
                        // fade-out, so the old orb's glow hands over to the new one
                        visible: opacity > 0.01; opacity: orb.seld ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        SequentialAnimation on scale {
                            running: orb.armed; loops: Animation.Infinite
                            NumberAnimation { to: 1.12; duration: 280; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0;  duration: 280; easing.type: Easing.InOutSine }
                        }
                    }
                    Rectangle {
                        anchors.centerIn: body; width: 74; height: 74; radius: 37
                        color: Qt.rgba(orb.accent.r, orb.accent.g, orb.accent.b, 0.22)
                        visible: orb.seld
                    }

                    // living rim (card-life): the ARMED orb literally catches fire in its own
                    // accent (rose for poweroff) while awaiting the confirming press;
                    // a flare laps the ring when the selection steps onto it
                    property real surgeP: 1
                    NumberAnimation { id: orbSurge; target: orb; property: "surgeP"; from: 0; to: 1
                                      duration: 600; easing.type: Easing.OutQuad }
                    onSeldChanged: if (seld && root.visible && Motion.on) orbSurge.restart()
                    property real fireOn: armed ? 1 : 0
                    Behavior on fireOn { NumberAnimation { duration: 300 } }
                    Image { id: orbRimSrc;  visible: false; anchors.fill: orbLife
                            source: Config.assetUrl("ui/orb-rim.png");  sourceSize: Qt.size(168, 168); asynchronous: true }
                    Image { id: orbMaskSrc; visible: false; anchors.fill: orbLife
                            source: Config.assetUrl("ui/orb-mask.png"); sourceSize: Qt.size(168, 168); asynchronous: true }
                    ShaderEffect {
                        id: orbLife
                        anchors.centerIn: body
                        width: 168; height: 168
                        visible: orb.fireOn > 0.01 || orbSurge.running
                        z: 3
                        fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
                        blending: true
                        property real time: root.lifeTime
                        property real seed: index
                        property real boost: 0.35
                        property real smokeAmp: 0
                        property real flash: 0
                        property real topExt: 0
                        property real surge: orb.surgeP
                        property real fireAmp: orb.fireOn
                        property real plumeAmp: 0.35 * orb.fireOn
                        property color goldC: Theme.gold
                        property color starC: Theme.starlight
                        property color astralC: Theme.astral
                        property color crystalC: orb.armed ? orb.accent : Theme.crystal
                        property var rimTex: orbRimSrc
                        property var maskTex: orbMaskSrc
                    }

                    // gem seat — baked neutral crystal under the live accent ring
                    // (idle/armed variants crossfade; accents stay procedural so
                    // Vision palette changes keep tracking)
                    Image {
                        anchors.fill: parent
                        source: Config.assetUrl("ui/orb-seat.png")
                        sourceSize: Qt.size(width, height)
                        smooth: true; asynchronous: true
                        opacity: orb.seld ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }
                    Image {
                        anchors.fill: parent
                        source: Config.assetUrl("ui/orb-seat-armed.png")
                        sourceSize: Qt.size(width, height)
                        smooth: true; asynchronous: true
                        opacity: orb.seld ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }

                    // orb body — accent ring + faint accent wash over the gem
                    Rectangle {
                        id: body
                        anchors.centerIn: parent
                        width: 58; height: 58; radius: 29
                        color: orb.seld ? Qt.rgba(orb.accent.r, orb.accent.g, orb.accent.b, 0.10)
                                        : "transparent"
                        border.color: orb.accent
                        border.width: 2
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }
                        Text {
                            anchors.centerIn: parent
                            text: root.glyph(modelData.cp)
                            font.family: "Material Symbols Outlined"; font.pixelSize: 26
                            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
                            color: orb.seld ? Theme.moonstone : orb.accent
                        }
                    }
                    // letter-shortcut keycap (top-right of the orb) — makes the
                    // L/V/E/R/D/H keys discoverable without hovering
                    Rectangle {
                        visible: modelData.kl !== undefined
                        anchors { horizontalCenter: body.right; verticalCenter: body.top }
                        width: 16; height: 16; radius: 4
                        color: Theme.void_
                        border.color: Theme.tint(Theme.gold, 0.78); border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData.kl || ""
                            color: Theme.gold
                            font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                        }
                    }
                    // label below the orb
                    Text {
                        anchors.horizontalCenter: body.horizontalCenter
                        anchors.top: body.bottom; anchors.topMargin: 6
                        text: modelData.label
                        color: orb.seld ? orb.accent : Theme.textSecondary
                        font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: orb.seld ? Font.Bold : Font.Normal
                    }

                    // shared lift; fill/rim invisible — the orb draws its own HoverHalo
                    HoverLift { id: hov; liftTo: 1.06; fillAlpha: 0; rimAlpha: 0 }
                    MouseArea {
                        anchors.fill: body
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: root.selected = index
                        onClicked: { root.selected = index; root.confirm() }
                    }
                }
            }
        }

        // eclipse flash — gold ring riding the collapsing rim (close only)
        EclipseFlash {
            anchors.centerIn: parent
            width: 520; height: 520
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
            minD: 96
        }

        // ── inline footer ─────────────────────────────────────────────────────
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 + 320
            text: Config.t("power.footer")
            color: Qt.rgba(0.75, 0.82, 1, 0.62); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
            opacity: root.prog
        }
        }  // scaleWrap
    }
}
