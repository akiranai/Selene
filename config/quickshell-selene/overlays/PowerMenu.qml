import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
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
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:power"

    IpcHandler { target: "power"; function toggle(): void { root.toggle() } }


    Connections {
        target: ModalState
        function onCall(name) { if (name === "power") root.open() }
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "power" && root.visible) root.close()
        }
    }

    // glyph from a hex codepoint string — keeps Material Symbols PUA chars out of the source
    function glyph(cp) { return String.fromCharCode(parseInt(cp, 16)) }

    // clockwise, so stepping with the arrows goes round the ring. key = letter shortcut. hot = ends what is open: asks for a second press
    property var options: [
        { cp: "e897", label: Config.t("power.lock"),       accent: "crystal", hot: false, key: Qt.Key_L, kl: "L", cmd: ["loginctl", "lock-session"] },
        { cp: "e213", label: Config.t("power.suspend"),    accent: "crystal", hot: false, key: Qt.Key_V, kl: "V", cmd: ["systemctl", "suspend"] },
        { cp: "e8ac", label: Config.t("power.poweroff"),   accent: "rose",    hot: true,  key: Qt.Key_E, kl: "E", cmd: ["systemctl", "poweroff"] },
        { cp: "e5d5", label: Config.t("power.reboot"),     accent: "crystal", hot: true,  key: Qt.Key_R, kl: "R", cmd: ["systemctl", "reboot"] },
        { cp: "e9ba", label: Config.t("power.logout"),     accent: "crystal", hot: true,  key: Qt.Key_D, kl: "D", cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },   // 0.56+: Lua dispatchers only
        { cp: "e855", label: Config.t("power.hibernate"),  accent: "crystal", hot: false, key: Qt.Key_H, kl: "H", cmd: ["systemctl", "hibernate"] }
    ]
    // degrees: 0 = right, clockwise, -90 = top. Evenly round the clock, however many there are; the lowest place stays free for the timer's button
    function ring(l) { var n = l.length, first = n % 2 ? -90 : -90 - 180 / n; return l.map(function(o, i) { return Object.assign({}, o, { angle: first + i * 360 / n }) }) }
    // ── the sleep timer: T (or the button under the moon) puts its six times on the ring; choosing one arms
    // SleepTimerState and closes. Suspend on the left, power off on the right, the longer the higher.
    property bool timerMode: false             // wanted
    property bool timerShown: false            // on the ring: the old seats go before the new ones come
    function turnRing() { if (timerShown !== timerMode) { timerShown = timerMode; selected = 0 } }
    function timerKey() { if (SleepTimerState.armed) SleepTimerState.cancel(); else timerMode = !timerMode }
    readonly property var timerOptions: [
        { angle: 120, cp: "e213", label: Config.t("power.timerSuspendIn") + "15" + Config.t("power.timerMin"),  accent: "crystal", key: Qt.Key_1, kl: "1", act: "suspend",  min: 15 },
        { angle: 180, cp: "e213", label: Config.t("power.timerSuspendIn") + "30" + Config.t("power.timerMin"),  accent: "crystal", key: Qt.Key_2, kl: "2", act: "suspend",  min: 30 },
        { angle: 240, cp: "e213", label: Config.t("power.timerSuspendIn") + "60" + Config.t("power.timerMin"),  accent: "crystal", key: Qt.Key_3, kl: "3", act: "suspend",  min: 60 },
        { angle: 300, cp: "e8ac", label: Config.t("power.timerPoweroffIn") + "60" + Config.t("power.timerMin"), accent: "rose",    key: Qt.Key_6, kl: "6", act: "poweroff", min: 60 },
        { angle: 360, cp: "e8ac", label: Config.t("power.timerPoweroffIn") + "30" + Config.t("power.timerMin"), accent: "rose",    key: Qt.Key_5, kl: "5", act: "poweroff", min: 30 },
        { angle: 420, cp: "e8ac", label: Config.t("power.timerPoweroffIn") + "15" + Config.t("power.timerMin"), accent: "rose",    key: Qt.Key_4, kl: "4", act: "poweroff", min: 15 }
    ]
    // no hibernation without enough swap: logind knows
    property bool canHibernate: true
    Process { running: true; command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "CanHibernate"]
        stdout: StdioCollector { onStreamFinished: root.canHibernate = !/"(na|no)"/.test(text) } }
    readonly property var ringModel: timerShown ? timerOptions : ring(options.filter(function(o) { return o.kl !== "H" || root.canHibernate }))

    property int  selected: 0
    PointerSense { id: ptr }
    // another seat, or the timer view: nothing stays armed, whoever moved the choice (keys, mouse, code)
    onSelectedChanged: { arming = false; firmware = false }
    property bool firmware: false              // restart goes to the firmware settings (F)
    property bool arming: false               // first press on a hot one (power off, restart, log out) → awaiting confirm
    readonly property real ringR: crown.lake ? 194 : 175
    readonly property var  sel: ringModel[selected]
    // above the clock: what is chosen, always. Below that: that it wants a second press, or the timer that runs
    readonly property string titleText: firmware ? Config.t("power.firmware") : sel ? sel.label : ""
    readonly property string noteText: arming ? Config.t("power.confirm")
        : SleepTimerState.armed ? Config.t(SleepTimerState.action === "poweroff" ? "power.timerRunsOff" : "power.timerRunsSuspend").arg(SleepTimerState.mmss())
        : timerShown ? Config.t("power.timerTitle") : ""

    function open() {
        closeAnim.stop(); eclipseGlow = 0; ptr.reset()
        ModalState.requestOpen("power"); if (CarouselManager.styled) prog = 1; timerMode = false; ringFlipAnim.stop(); ringFlip = 1; turnRing(); selected = 0; arming = false; firmware = false
        visible = true; openAnim.restart(); focusItem.forceActiveFocus()
    }
    function close()  { if (closeAnim.running) return; openAnim.stop(); armTimer.stop(); ModalState.released("power"); closeAnim.restart() }      // the words stay as they are until it is gone
    function toggle() { (visible && !closeAnim.running) ? close() : open() }   // mid-eclipse counts as closed
    function choose(i) { if (!closeAnim.running) selected = i }
    function step(d)  { selected = (selected + d + ringModel.length) % ringModel.length; arming = false; firmware = false }
    function selectKey(k) { for (var i=0;i<ringModel.length;i++) if (ringModel[i].key === k) { selected = i; arming = false; firmware = false; return true } return false }
    function confirm() {
        if (closeAnim.running || timerShown !== timerMode) return      // chosen already, on its way out, or the seats are changing
        var o = ringModel[selected]; if (!o) return
        if (timerShown) { SleepTimerState.arm(o.act, o.min); close(); return }
        var fw = firmware && o.key === Qt.Key_R
        if ((o.hot || fw) && !arming) { arming = true; armTimer.restart(); return }   // dangerous → arm
        close(); if (o.cmd) Quickshell.execDetached(fw ? o.cmd.concat(["--firmware-setup"]) : o.cmd)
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
    NumberAnimation { id: openAnim;  target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Motion.easeOpen }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : 1; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0 } }
    }
    // staggered reveal window for orb i (moon rises first, orbs follow clockwise)
    function orbP(i) { var p = Math.min(prog, ringFlip); var t = Math.max(0, Math.min(1, (p - 0.12 - i * 0.06) / 0.45)); return 1 - Math.pow(1 - t, 3) }
    // actions ↔ times: the seats go one after the other, then the others come the same way
    property real ringFlip: 1
    onTimerModeChanged: { arming = false; firmware = false; ringFlipAnim.stop(); if (Motion.on && visible) ringFlipAnim.start(); else { turnRing(); ringFlip = 1 } }
    SequentialAnimation { id: ringFlipAnim
        NumberAnimation { target: root; property: "ringFlip"; to: 0; duration: 190 }
        ScriptAction { script: root.turnRing() }
        NumberAnimation { target: root; property: "ringFlip"; to: 1; duration: Motion.pace(420) }
    }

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
            if (e.isAutoRepeat && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].indexOf(e.key) < 0) { e.accepted = true; return }      // a held key is one press: it must not confirm
            if (e.key === Qt.Key_T) { root.arming = false; root.timerKey(); e.accepted = true; return }
            if (e.key === Qt.Key_F && LunarConsoleState.canFirmware && !root.timerMode) { var was = root.firmware; root.selectKey(Qt.Key_R); root.firmware = !was; e.accepted = true; return }
            if (e.key === Qt.Key_Escape) { if (root.timerMode) root.timerMode = false; else root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { root.confirm(); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { root.step(1); e.accepted = true }
            else if (e.key === Qt.Key_Left  || e.key === Qt.Key_Up)   { root.step(-1); e.accepted = true }
            else if (root.selectKey(e.nativeScanCode >= 10 && e.nativeScanCode <= 19 && !(e.key >= Qt.Key_A && e.key <= Qt.Key_Z) ? Qt.Key_0 + (e.nativeScanCode - 9) % 10 : e.key)) { e.accepted = true }      // the number row by its place: & é " on a Belgian keyboard
        }

        // backdrop is the shared CosmicBackdropWindow (continuous across carousel swaps)
        MouseArea { anchors.fill: parent; onClicked: root.close() }
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }

        // everything below scales together as one unit (per-menu scale)
        DiscVeil {
            id: veil; menu: "power"; shown: root.visible; prog: root.prog; closing: closeAnim.running; zoom: Theme.discScale("power", root.height)
            DiscCrown { id: crown; host: veil; choice: root.sel ? (root.sel.angle + 450) % 360 : -1; jewel: true }
        Item {
            id: scaleWrap
            anchors.fill: parent; scale: veil.zoom
            opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true        // one picture while they come or go
        layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

        // ── title: the focused action's name (serif, above the disc) ──────────
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 - 294 - height
            spacing: 2; opacity: Math.max(0, (10 * root.prog - 1) / 9) * veil.clear(0) * root.ringFlip        // not before the lake is there; actions ↔ times: its words change while nothing is seen of them
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.titleText
                color: root.arming ? Theme.rose : Theme.moonstone
                font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight
                Behavior on color { enabled: Motion.on; ColorAnimation { duration: 180 } }
            }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.noteText || " "          // its place is always kept: the title never moves
                color: root.arming || SleepTimerState.armed && SleepTimerState.action === "poweroff" ? Theme.rose : Theme.tint(Theme.cyan, 0.85)
                font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 0.5
                SoftShade {}
            }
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
            scale: (0.94 + root.prog * 0.06) * Motion.grow(root.prog, closeAnim.running)
            opacity: root.prog
            // pointer-depth parallax — the disc drifts a touch opposite the cursor
            transform: [
                Translate { x: Dial.leanX; y: Dial.leanY },
                // while menus change the things turn one hour (without the lake the whole disc tilts like a page)
                Rotation { origin.x: 260; origin.y: 260; axis { x: 0; y: CarouselManager.lake ? 0 : 1; z: CarouselManager.lake ? 1 : 0 } angle: veil.tilt }
            ]

            // disc interior is transparent — the shared SpaceBackdrop shows through, matching
            // the Almanach (no filled circle; only rings/ticks/orbs/moon are drawn).
            // decorative guide rings
            Repeater {
                model: [120, 180]
                Rectangle { visible: !crown.lake; anchors.centerIn: parent; width: modelData*2; height: width; radius: width
                    color: "transparent"; border.color: Theme.tint(Theme.crystal, 0.10); border.width: 1 }
            }
            // decor pack ornaments (rune ring / frame) — rim hides when a frame PNG is active
            DiscDecor { id: decor; visible: !crown.lake }
            // outer gold rim
            Rectangle { visible: !crown.lake && decor.frameUrl === ""; anchors.centerIn: parent; width: 516; height: 516; radius: 258
                color: "transparent"; border.color: Theme.tint(Theme.gold, 0.78); border.width: 1 }
            // rotating tick ring (clock-face: major every 30°/6 ticks)
            Item {
                anchors.centerIn: parent; width: 516; height: 516
                visible: !crown.lake
                RotationAnimation on rotation { running: root.visible && Motion.on; loops: Animation.Infinite; from: 0; to: 360; duration: 60000 }
                Repeater {
                    model: 72
                    Rectangle { width: 1; height: index%6===0 ? 7 : 3
                        color: Theme.tint(Theme.gold, index%6===0 ? 0.5 : 0.25)
                        x: 258 - width/2; y: 0
                        transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index*5 } }
                }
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
                Text { textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: root.glyph("e425")   // timer
                    font.family: "Material Symbols Outlined"; font.pixelSize: 16
                    font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                    color: SleepTimerState.armed ? Theme.rose : (root.timerMode ? Theme.gold : Theme.crystal)
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.timerKey()
                }
            }

            // ── armed countdown — a closing ring: on the lake round the timer's button, else just inside the rim (its time: under the title) ──
            Shape {
                anchors.fill: parent
                visible: opacity > 0.01
                opacity: SleepTimerState.armed ? 1 : 0
                scale: SleepTimerState.armed || crown.lake ? 1 : 0.96
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220) } }
                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                antialiasing: true; preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: SleepTimerState.action === "poweroff" ? Theme.rose : Theme.crystal
                    strokeWidth: crown.lake ? 2.5 : 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 260; centerY: crown.lake ? 340 : 260; radiusX: crown.lake ? 20.5 : 238; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * SleepTimerState.frac }
                }
            }
            // with Restart chosen: go to the firmware settings instead (F)
            Text { textFormat: Text.PlainText
                visible: LunarConsoleState.canFirmware && !root.timerShown && !!root.sel && root.sel.key === Qt.Key_R
                anchors.horizontalCenter: parent.horizontalCenter
                y: disc.cy + (crown.lake ? -92 : 104)      // on the lake above the moon, under the words of the upper seats: the hand points down to Restart
                WordPlate {}
                text: (root.firmware ? "✦ " : "F · ") + Config.t("power.firmware")
                color: root.firmware ? Theme.gold : Theme.textSecondary
                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11)
                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: { root.arming = false; root.firmware = !root.firmware } }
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
                    property color accent: Theme.hue(modelData.accent)
                    width: 84; height: 84
                    x: disc.cx + Math.cos(rad) * root.ringR * (0.85 + 0.15 * op) - width/2
                    y: disc.cy + Math.sin(rad) * root.ringR * (0.85 + 0.15 * op) - height/2
                    opacity: op
                    scale: (0.8 + 0.2 * op) * (seld ? 1.0 : hov.lift)
                    HoverHalo { hovered: hov.hovered && !orb.seld; tint: orb.accent; pad: 2; strength: 0.22 }

                    // on the lake: the seat that waits for the second press glows and breathes
                    RectangularShadow {
                        anchors.centerIn: body
                        width: 56; height: 56; radius: 28; spread: 6; blur: 34
                        color: orb.accent
                        property real breath: 1
                        visible: crown.lake && orb.fireOn > 0.01; opacity: 0.85 * orb.fireOn * breath
                        SequentialAnimation on breath {
                            running: orb.armed && Motion.on; loops: Animation.Infinite
                            NumberAnimation { to: 0.5; duration: 560; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0; duration: 560; easing.type: Easing.InOutSine }
                        }
                    }
                    // selection glow halo — same colour as the orb
                    Rectangle {
                        anchors.centerIn: body
                        width: 94; height: 94; radius: 47
                        color: Theme.tint(orb.accent, 0.16)
                        // crossfade as the selection steps: visible no longer gates the
                        // fade-out, so the old orb's glow hands over to the new one
                        visible: !crown.lake && opacity > 0.01; opacity: orb.seld ? 1 : 0
                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } }
                        SequentialAnimation on scale {
                            running: orb.armed && !crown.lake && Motion.on; loops: Animation.Infinite
                            NumberAnimation { to: 1.12; duration: 280; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0;  duration: 280; easing.type: Easing.InOutSine }
                        }
                    }
                    Rectangle {
                        anchors.centerIn: body; width: 74; height: 74; radius: 37
                        color: Qt.rgba(orb.accent.r, orb.accent.g, orb.accent.b, 0.22)
                        visible: orb.seld && !crown.lake
                    }

                    // living rim (card-life): the ARMED orb literally catches fire in its own
                    // accent (rose for poweroff) while awaiting the confirming press;
                    // a flare laps the ring when the selection steps onto it
                    property real surgeP: 1
                    NumberAnimation { id: orbSurge; target: orb; property: "surgeP"; from: 0; to: 1
                                      duration: Motion.pace(600); easing.type: Easing.OutQuad }
                    onSeldChanged: if (seld && root.visible && Motion.on) orbSurge.restart()
                    property real fireOn: armed ? 1 : 0
                    Behavior on fireOn { enabled: Motion.on; NumberAnimation { duration: Motion.pace(300) } }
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

                    HouseMoon {
                        visible: crown.lake; anchors.centerIn: parent; radius: 28; chosen: orb.seld; outward: modelData.angle + 90
                        glyph: root.glyph(modelData.cp); unit: scaleWrap.scale; ink: orb.armed || modelData.accent === "rose" ? Qt.lighter(orb.accent, 1.15) : defaultInk
                        accent: Theme.tint(orb.accent, modelData.accent === "rose" ? 1 : orb.seld ? 0.55 : 0.0)
                    }
                    // gem seat — baked neutral crystal under the live accent ring
                    // (idle/armed variants crossfade; accents stay procedural so
                    // Vision palette changes keep tracking)
                    Image {
                        anchors.fill: parent
                        visible: !crown.lake
                        source: Config.assetUrl("ui/orb-seat.png")
                        sourceSize: Qt.size(width, height)
                        smooth: true; asynchronous: true
                        opacity: orb.seld ? 0 : 1
                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160 } }
                    }
                    Image {
                        anchors.fill: parent
                        visible: !crown.lake
                        source: Config.assetUrl("ui/orb-seat-armed.png")
                        sourceSize: Qt.size(width, height)
                        smooth: true; asynchronous: true
                        opacity: orb.seld ? 1 : 0
                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160 } }
                    }

                    // orb body — accent ring + faint accent wash over the gem
                    Rectangle {
                        id: body
                        anchors.centerIn: parent
                        width: 58; height: 58; radius: 29
                        color: orb.seld ? Qt.rgba(orb.accent.r, orb.accent.g, orb.accent.b, 0.10)
                                        : "transparent"
                        border.color: orb.accent
                        border.width: crown.lake ? 0 : 2
                        Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                        Text { textFormat: Text.PlainText
                            anchors.centerIn: parent; visible: !crown.lake
                            text: root.glyph(modelData.cp)
                            font.family: "Material Symbols Outlined"; font.pixelSize: 26
                            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
                            color: orb.seld ? Theme.moonstone : orb.accent
                        }
                    }
                    // letter-shortcut keycap — makes the L/V/E/R/D/H keys discoverable without hovering.
                    // On the lake on the side of the middle, away from the band and from the seat's own words
                    readonly property real stands: modelData.angle * Math.PI / 180
                    readonly property bool low: crown.lake && Math.sin(stands) > 0.3
                    Rectangle {
                        visible: modelData.kl !== undefined
                        readonly property bool atTop: crown.lake && Math.abs(Math.cos(orb.stands)) < 0.1 && !orb.low       // up there the corner would lie on the band
                        x: (crown.lake && Math.cos(orb.stands) > 0.1 ? body.x : body.x + body.width) - 8 + (atTop ? 7 : 0)
                        y: (orb.low ? body.y + body.height : body.y) - 8 + (atTop ? 19 : 0)
                        width: 16; height: 16; radius: 4
                        color: Theme.void_
                        border.color: Theme.tint(Theme.gold, 0.78); border.width: 1
                        Text { textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: modelData.kl || ""
                            color: Theme.gold
                            font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Bold
                        }
                    }
                    // label below the orb
                    Text { textFormat: Text.PlainText
                        // on the lake towards the middle, clear of the band; the chosen one is named by the title
                        y: orb.low ? body.y - height - 8 : body.y + body.height + (crown.lake ? 9 : 6)
                        readonly property real far: Math.cos(orb.stands) * root.ringR
                        x: (parent.width - width) / 2 + (crown.lake ? Dial.keepIn(far, Math.sin(orb.stands) * root.ringR + y + height / 2 - parent.height / 2, width, height, 0) - far : 0)
                        visible: !(crown.lake && orb.seld)
                        text: modelData.label
                        WordPlate {}
                        color: orb.seld ? orb.accent : crown.lake ? Theme.moonstone : Theme.textSecondary
                        font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: orb.seld ? Font.Bold : Font.Normal
                    }

                    // shared lift; fill/rim invisible — the orb draws its own HoverHalo
                    HoverLift { id: hov; liftTo: 1.04; fillAlpha: 0; rimAlpha: 0 }
                    MouseArea {
                        anchors.fill: body
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: if (ptr.moved(this, mouseX, mouseY)) root.choose(index)
                        onPositionChanged: function(e) { if (ptr.moved(this, e.x, e.y)) root.choose(index) }
                        onClicked: { root.choose(index); root.confirm() }
                        onDoubleClicked: {}          // a double click is one press: it must not confirm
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
        HintLine {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 + 320
            // F only where it does something
            text: Config.t("power.footer").split("  ·  ").filter(function(w) { return w[0] !== "F" || LunarConsoleState.canFirmware && !root.timerShown }).join("  ·  ")
            opacity: Math.max(0, 2 * root.prog - 1) * veil.clear(180) * root.ringFlip
        }
        } }  // scaleWrap, veil
    }
}
