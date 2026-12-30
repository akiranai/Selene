import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Io
import QtQuick

PanelWindow {
    id: bar
    // Do NOT re-declare 'screen' here — that would shadow PanelWindow's native screen
    // property and the C++ layer surface would never receive the monitor assignment.
    // shell.qml sets 'Bar { screen: modelData }' which writes to PanelWindow.screen directly.
    color: "transparent"
    anchors { top: true; left: true; right: true }
    // The moon hangs before the lower edge of the strip, its middle on the twig (y = barHeight), 7 px below the edge of the screen;
    // moon and blossoms need 40 px of room below the strip. exclusiveZone stays at barHeight: only the strip pushes windows down.
    implicitHeight: Theme.barHeight + 40
    exclusiveZone: Theme.barHeight
    WlrLayershell.namespace: "selene:bar"
    // takes the keyboard for the tenth of a second between calling a menu and its window
    EarlyKeys { id: ear; screen: bar.screen }
    // Input only on the strip (or the panes) and the moon. Without a mask the
    // transparent 40 px below the strip swallowed clicks on the top ~20 px of every window under it (menu bars,
    // tabs, CSD buttons) — windows start at barHeight + gaps_out = 50, the surface ends at 70.
    mask: glass ? glass.holds : stripHold
    readonly property Region stripHold: Region { Region { item: barStrip } Region { item: moonWidget } }
    contentItem.enabled: ModalState.dawn > 0      // before that the small windows a sign opens are not there yet: they would come up empty
    BackgroundEffect.blurRegion: glass ? glass.blur : null       // the strip has a surface of its own for that (BarBackdrop.qml)

    // Status popovers are now a separate focusable surface (overlays/StatusPopovers.qml)
    // driven by the PopoverManager singleton; pips below call PopoverManager.toggle().
    function pipX(item) { return item.mapToItem(null, item.width / 2, 0).x }

    // ── bar awakening — staggered left→right fade-in on shell start / unlock dawn;
    // the moon pendant descends into its seat. Re-runs when LockScreen bumps ModalState.dawn.
    property real wake: 0
    NumberAnimation { id: wakeAnim; target: bar; property: "wake"; from: 0; to: 1; duration: Math.round(900 / Math.max(0.25, Config.animSpeed)); easing.type: Easing.OutCubic }
    Component.onCompleted: { PopoverManager.bars = PopoverManager.bars.concat([bar]); if (ModalState.dawn > 0) rise() }      // at the start of the shell shell.qml says when
    Component.onDestruction: PopoverManager.bars = PopoverManager.bars.filter(function(b) { return b !== bar })
    Connections { target: ModalState; function onDawnChanged() { bar.rise() } }
    function wakeP(k) { var t = Math.max(0, Math.min(1, (wake - k * 0.18) / 0.55)); return 1 - Math.pow(1 - t, 3) }

    // …and the sleep counterpart — the clusters dim right→left under the
    // screensaver's 900ms fade-in (wake runs backwards through the same curve)
    NumberAnimation { id: sleepAnim; target: bar; property: "wake"; to: 0; duration: Motion.pace(700); easing.type: Easing.InCubic; onFinished: bar.settle() }
    Connections {
        target: IdleState
        function onActiveChanged() {
            if (!IdleState.active) bar.rise()
            else if (!Config.animations) bar.wake = 0
            else { wakeAnim.stop(); change.stop(); sleepAnim.restart() }
        }
    }
    function rise() { change.stop(); sleepAnim.stop(); wakeAnim.stop(); settle(); if (ModalState.dawn === 0) return; if (Config.animations) wakeAnim.start(); else wake = 1 }      // not before the rest is built: with three panes the settings called it sooner, and they came twice

    // ── one line, or three panes of glass (BarPanes.qml): what is there goes, the strip draws up behind the edge of the screen or comes down from
    // there, and the other one comes. Nothing changes its place while it can be seen ──
    readonly property bool wanted: twigs && Config.barShape === "panes"
    property bool panes: false           // what stands there now
    property real ground: 1              // the strip: 1 in its place, 0 out of sight
    readonly property int lift: Math.round((1 - ground) * (Theme.barHeight + 9))
    property bool been: false            // it was all there once: before that the settings are only just being read
    onWakeChanged: if (wake >= 1) been = true
    function settle() { panes = wanted; ground = wanted ? 0 : 1 }
    onWantedChanged: {
        if (IdleState.active) { if (!sleepAnim.running) settle(); return }
        if (!been || !Config.animations) { rise(); return }
        if (ModalState.active !== "") due = true; else swap()
    }
    property bool due: false             // chosen in Settings, which covers the bar: it waits until one can see it
    Timer { interval: Motion.shutDur + Motion.tail; running: bar.due && ModalState.active === "" && !IdleState.active; onTriggered: bar.swap() }
    function swap() {
        due = false; if (panes === wanted && !change.running) return
        wakeAnim.stop(); change.stop(); tipFor = null; PopoverManager.close(); TrayMenuState.close()
        var back = panes === wanted      // changed one's mind while it was still going
        going.to = back ? wake : 0; going.duration = back ? 0 : Motion.pace(460); lifting.to = wanted ? 0 : 1
        early.duration = back ? 0 : Motion.pace(wanted ? 400 : 340); late.duration = back ? 0 : Motion.pace(200); change.start()
    }
    ParallelAnimation {
        id: change
        SequentialAnimation { PauseAnimation { id: early } NumberAnimation { id: lifting; target: bar; property: "ground"; duration: Motion.pace(380); easing.type: Easing.InOutSine } }
        SequentialAnimation {
            NumberAnimation { id: going; target: bar; property: "wake"; easing.type: Easing.InOutSine }
            ScriptAction { script: bar.panes = lifting.to === 0 }
            PauseAnimation { id: late }
            NumberAnimation { target: bar; property: "wake"; to: 1; duration: wakeAnim.duration; easing.type: Easing.OutCubic }
        }
    }
    Loader {
        id: glassPlace
        z: -6; active: bar.panes
        Component.onCompleted: setSource("BarPanes.qml", { bar: bar, tide: tide, breeze: breeze, over: parent, leftSigns: leftCluster, timers: timers, clock: steady, moon: moonWidget, weather: weatherCluster, media: media, rightSigns: rightCluster })
    }
    readonly property var glass: glassPlace.item
    // what stands on a pane is uncovered as the pane spreads
    component Room: Item { property Item pane: null; x: pane ? pane.x : 0; width: pane ? pane.width : bar.width; height: bar.height; clip: !!pane }
    // the moon glints starlight when the active workspace changes — same
    // language as the hour chime (gold = notification, starlight = travel)
    Connections {
        target: Workspaces
        function onActiveChanged() { if (Motion.on && !Effects.gamesActive && !IdleState.active) moonWidget.glint(Theme.starlight) }
    }

    function call(menu) { Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", menu, "toggle"]) }

    // ── what every mark has in common: the light under the hand, its tip, and the whole height of the strip to press, so
    // that it is also hit at the very edge of the screen ──
    component Touch: MouseArea {
        id: touch
        property string tip: ""
        property bool comes: true        // on a pane a sign that comes lights up slowly, as the pane makes room for it
        readonly property bool there: parent.visible
        function come() { if (comes && there && bar.panes && Motion.on && bar.wake >= 1) { parent.opacity = 0; coming.restart() } }
        onThereChanged: come()
        Component.onCompleted: come()
        NumberAnimation { id: coming; target: touch.parent; property: "opacity"; to: 1; duration: Motion.pace(420); easing.type: Easing.InQuad }
        property string slider: ""       // instead of a tip the slider that hangs below it (FlyoutManager)
        property color tint: Theme.crystal
        property real strength: 0.38
        property int wide: 6             // how far it reaches to both sides
        property bool still: false       // a press does nothing
        signal act()
        signal other()                   // right button
        signal middle()
        anchors { fill: parent; leftMargin: -wide; rightMargin: -wide; topMargin: -Math.max(0, bar.level - parent.height / 2); bottomMargin: -Math.max(0, bar.paneLow - bar.level - parent.height / 2) }
        hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: still ? Qt.ArrowCursor : Qt.PointingHandCursor
        onPressed: bar.tipFor = null
        onClicked: function(e) { if (e.button === Qt.RightButton) other(); else if (e.button === Qt.MiddleButton) middle(); else act() }
        onContainsMouseChanged: {
            if (slider !== "") { if (containsMouse) FlyoutManager.open(slider, bar.pipX(parent), bar.screen); else FlyoutManager.requestClose(slider) }
            else if (!containsMouse) { if (bar.tipFor === touch) bar.tipFor = null } else if (!bar.hanging) bar.tipFor = touch
        }
        onWheel: function(w) { if (slider !== "") FlyoutManager.nudge(slider, w); else w.accepted = false }
        HoverHalo { parent: touch.parent; hovered: touch.containsMouse; pressed: touch.pressed && !touch.still; tint: touch.tint; pad: 6; strength: touch.strength }
    }

    // ── tips: one box for all. It comes when the hand has rested on a mark for a moment and then goes with it from mark to mark;
    // it stays inside the screen, and away while something hangs from the bar, until the hand comes back ──
    readonly property bool hanging: PopoverManager.active !== "" || TrayMenuState.open || panes && JournalState.open      // the last one: its branch would lie over the tip
    onHangingChanged: if (hanging) tipFor = null
    property Item tipFor: null
    property bool rested: false
    onTipForChanged: { tipWait.stop(); if (!tipFor) { rested = false; return } tipBox.say(); if (tipBox.opacity > 0) rested = true; else tipWait.restart() }
    Timer { id: tipWait; interval: 450; onTriggered: bar.rested = true }
    Connections { target: bar.tipFor; function onTipChanged() { tipBox.say() } }
    Rectangle {
        id: tipBox
        property real mid: 0
        // it keeps its words while it fades. There is room for one line: the lines of a tray program stand side by side
        function say() { if (bar.tipFor.tip === "") return; tipText.text = bar.tipFor.tip.trim().replace(/\s*\n\s*/g, " · "); mid = bar.pipX(bar.tipFor.parent) }
        visible: opacity > 0
        opacity: bar.rested && bar.tipFor && bar.tipFor.tip !== "" ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
        readonly property real off: mid - bar.width / 2      // clock and temperature: beside the moon, not over it
        z: 200; y: Theme.barHeight + 8
        x: Math.round(Math.max(off > 30 ? bar.width / 2 + 36 : 8, Math.min((off < -30 ? bar.width / 2 - 36 : bar.width - 8) - width, mid - width / 2)))
        width: tipText.width + 16; height: Math.max(22, tipText.height + 5); radius: 6
        color: Theme.panelFill; border.color: Theme.panelBorder; border.width: 1
        Text { textFormat: Text.PlainText; id: tipText; anchors.centerIn: parent; width: Math.min(implicitWidth, bar.width / 3); elide: Text.ElideRight; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
    }


    // ── live data ───────────────────────────────────────────────────────
    property string clock: ""
    readonly property bool wifiConnected: NetState.wifiConnected   // live (Quickshell Networking)
    readonly property bool ethConnected: NetState.ethConnected
    // native Pipewire bindings (LunarConsoleState tracks the default sink) —
    // instant mute/volume refresh, unlike the old 5s wpctl poll
    readonly property int  volumePct: Math.round(LunarConsoleState.volume * 100)
    readonly property bool volumeMuted: LunarConsoleState.muted
    property string kbLayout: "BE"
    // weather: fetched once for every bar (WeatherData), "--" until it answers
    readonly property string tempText: WeatherData.live ? Math.round(WeatherData.temp) + "°" + (Config.weatherUnit === "fahrenheit" ? "F" : "C") : "--°"
    readonly property int    wxCode: WeatherData.live ? WeatherData.code : -1      // WMO weather code (-1 = unknown)
    readonly property bool   wxIsDay: WeatherData.isDay
    readonly property real   wxWind: WeatherData.windSpeed                          // km/h
    readonly property real   wxFeels: Math.round(WeatherData.feels)
    // the weather's sign, at night with a moon
    function wxSign(c, day) { return c < 0 ? "" : c < 2 ? (day ? "\ue81a" : "\uf159") : c === 2 ? (day ? "\uf172" : "\uf174") : c === 3 ? "\uf15c" : c < 50 ? "\ue818" : c > 94 ? "\uebdb" : (c > 70 && c < 78) || c === 85 || c === 86 ? "\ue2cd" : "\uf176" }

    // clock — every second (also chimes the moon pendant on the hour)
    property int _lastHour: -1
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            var now = new Date()
            var f = Config.barClock24 ? "HH:mm" : "h:mm"
            if (Config.barClockSeconds) f += ":ss"
            if (!Config.barClock24) f += " AP"
            bar.clock = Qt.formatDateTime(now, f)
            var h = now.getHours()
            if (bar._lastHour >= 0 && h !== bar._lastHour && Motion.on && !Effects.gamesActive)
                { moonWidget.glint(Theme.starlight); bar.run(Theme.starlight) }
            bar._lastHour = h
            interval = 1060 - Date.now() % 1000      // the next one just behind the full second (a timer may strike a little early): left alone it showed a second up to a second late
        }
    }

    // the moon glints gold when a new notification arrives (not for the old ones that are read back from the disk)
    property int _lastUnread: 0
    Connections {
        target: JournalState
        Component.onCompleted: bar._lastUnread = JournalState.unread
        function onUnreadChanged() {
            if (JournalState._ready && JournalState.unread > bar._lastUnread && Motion.on && !Effects.gamesActive)
                { moonWidget.glint(Theme.gold); bar.run(Theme.gold) }
            bar._lastUnread = JournalState.unread
        }
    }

    // keyboard layout: refreshed on Hyprland's activelayout event (one per device — coalesced)
    // and when keyboard-layout.sh writes $XDG_RUNTIME_DIR/selene-keyboard (Japanese on/off has
    // no Hyprland event); the slow tick is only a safety net (needs jq for the hyprctl parse)
    Timer {
        interval: 60000; running: Config.has("jq"); repeat: true; triggeredOnStart: true
        onTriggered: kbProc.running = true
    }
    Timer { id: kbRefresh; interval: 120; onTriggered: kbProc.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "activelayout") kbRefresh.restart() }
    }
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-keyboard"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); kbRefresh.restart() }
    }

    // keyboard layout: hypr/scripts/keyboard-layout.sh --current gives a code (be, us…, or ja
    // when fcitx5's Mozc is on); without the script, the main keyboard's xkb keymap name.
    Process {
        id: kbProc
        command: ["sh", "-c",
            "s=\"$HOME/.config/hypr/scripts/keyboard-layout.sh\"; [ -x \"$s\" ] && exec \"$s\" --current; "
          + "hyprctl devices -j | jq -r '[.keyboards[] | select(.main)][0].active_keymap // empty'"]
        stdout: SplitParser {
            onRead: function(line) {
                line = line.trim()
                if (!line) return
                if      (line === "ja")             bar.kbLayout = "あ"
                else if (/^[a-z]{2,3}$/.test(line)) bar.kbLayout = line.toUpperCase()
                else if (/belgi/i.test(line))       bar.kbLayout = "BE"
                else if (/french/i.test(line))      bar.kbLayout = "FR"
                else if (/german/i.test(line))      bar.kbLayout = "DE"
                else if (/dutch/i.test(line))       bar.kbLayout = "NL"
                else if (/english|^us$/i.test(line))bar.kbLayout = "US"
                else                                 bar.kbLayout = line.slice(0, 2).toUpperCase()
            }
        }
    }

    // ── the strip. Its frosted ground is a surface of its own (BarBackdrop.qml); along its lower edge runs a blossoming twig.
    // With the classic ornaments it is a fine golden line instead. ──
    readonly property bool twigs: Ornaments.engraved
    readonly property color calm: Painted.ink      // signs at rest; gold: on, rose: needs you
    readonly property color faint: Qt.alpha(calm, 0.42)
    // the panes hang a little lower than the strip does; the windows stay where they are
    readonly property int paneTop: panes ? 5 : 0
    readonly property int paneLow: panes ? 33 : Theme.barHeight
    readonly property real level: (paneTop + paneLow) / 2       // the middle of the signs
    function halfOf(l) { return Math.ceil(Math.floor(l) / 2) }      // as Qt's own anchors do it: what is centred stands on whole pixels, or it is not sharp
    Rectangle {
        id: barStrip
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: Theme.barHeight; color: "transparent"
        MouseArea { width: parent.width; height: bar.paneLow; enabled: PopoverManager.active !== "" || TrayMenuState.open; onClicked: { PopoverManager.close(); TrayMenuState.close() } }     // beside the icons: what hangs from the bar closes
        Rectangle {
            visible: !bar.twigs && bar.ground > 0
            y: parent.height - 1 - bar.lift; width: parent.width; height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0;  color: Theme.tint(Theme.gold, 0.12) }
                GradientStop { position: 0.32; color: Theme.tint(Theme.gold, 0.35) }
                GradientStop { position: 0.5;  color: Theme.tint(Theme.gold, 0.9) }
                GradientStop { position: 0.68; color: Theme.tint(Theme.gold, 0.35) }
                GradientStop { position: 1.0;  color: Theme.tint(Theme.gold, 0.12) }
            }
        }
    }
    // under the twig: the shadow of the strip's edge, and the edge itself, light where the moon hangs
    Rectangle {
        visible: bar.twigs && bar.ground > 0; z: -5; y: Theme.barHeight - 1 - bar.lift; width: parent.width; height: 9
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.14; color: Qt.alpha(Painted.sky[0], 0.36) }
            GradientStop { position: 0.45; color: Qt.alpha(Painted.sky[0], 0.12) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
    Rectangle {
        id: rim
        readonly property color pale: Qt.tint(Painted.sky[2], Qt.alpha(Painted.tones[2], 0.45))
        readonly property real near: 260 / Math.max(1, width)       // how far the moon's light reaches
        visible: bar.twigs && bar.ground > 0; z: -5; y: Theme.barHeight - bar.lift; width: parent.width; height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(rim.pale, 0.10) }
            GradientStop { position: Math.max(0.01, 0.5 - 2 * rim.near); color: Qt.alpha(rim.pale, 0.14) }
            GradientStop { position: Math.max(0.02, 0.5 - 0.7 * rim.near); color: Qt.alpha(rim.pale, 0.24) }
            GradientStop { position: 0.5; color: Qt.alpha(rim.pale, 0.40) }
            GradientStop { position: Math.min(0.98, 0.5 + 0.7 * rim.near); color: Qt.alpha(rim.pale, 0.24) }
            GradientStop { position: Math.min(0.99, 0.5 + 2 * rim.near); color: Qt.alpha(rim.pale, 0.14) }
            GradientStop { position: 1.0; color: Qt.alpha(rim.pale, 0.10) }
        }
    }

    // the twig: out of the moon to both sides, and in from both ends of the bar. Blossoms hang before the moon too. News runs along it as a light.
    SlowPhase { id: tide; calm: true; wrap: false; rate: 1; running: bar.twigs && !Effects.gamesActive && !Motion.covered }
    Timer { interval: 5000; running: Motion.covered && tide.p > 100000; onTriggered: tide.p %= 43000 }      // the shader counts in 32 bits: after some days its steps grew to jerks. Back it goes while nobody sees it, by whole rounds of the petal
    property real gleam: 0
    property color news: Theme.gold
    function run(tint) { news = tint; gleaming.restart() }
    NumberAnimation { id: gleaming; target: bar; property: "gleam"; from: 0; to: 1; duration: Motion.pace(1500); easing.type: Easing.OutSine; onStopped: bar.gleam = 0 }
    component Twig: ShaderEffect {
        id: twig
        property string piece: ""
        property var source: Image { source: twig.visible ? Quickshell.shellPath("assets/painted/bar-twig-" + twig.piece + ".png") : ""; smooth: true; mipmap: true }
        property size res: Qt.size(width, height)
        property real from: x - bar.width / 2
        property real dir: 1
        property real root: 0
        property real time: 200 + tide.p
        property real flash: bar.gleam
        property real far: bar.width * 0.56
        property real grown: bar.wake
        property real tip: 9999
        property color shade: Painted.tones[0]
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color gold: Theme.gold
        property color ink: bar.calm
        property color news: bar.news
        visible: bar.twigs && !bar.panes; z: -4; opacity: change.running ? bar.wakeP(1) : 1      // with the moon, or one sees where it is cut off behind it
        fragmentShader: Quickshell.shellPath("shaders/bar-twig.frag.qsb")
    }
    Twig { piece: "mid"; width: 700; height: 70; x: Math.round(bar.width / 2 - 350); root: 0.5; tip: 290 }
    Twig { piece: "end"; width: 380; height: 60; y: Theme.barHeight - 26; tip: 338 }
    Twig { piece: "end"; width: 380; height: 60; y: Theme.barHeight - 26; x: bar.width - width; dir: -1; tip: 338 }
    Twig { piece: "front"; width: 76; height: 56; x: Math.round(bar.width / 2 - 47); y: Theme.barHeight - 12; z: 11; root: 0.5; opacity: bar.wakeP(1) }
    // now and then a petal lets go
    Rectangle {
        readonly property real p: Math.min(1, breeze.p * 11)
        readonly property int turn: Math.floor(tide.p / 43)
        readonly property var spots: [-104, 118, 40 - bar.width / 2, -152, bar.width / 2 - 190, 202, 190 - bar.width / 2, bar.width / 2 - 60]
        SlowPhase { id: breeze; calm: true; period: 43000; running: tide.running && Motion.on }
        visible: bar.twigs && !bar.panes && p < 1 && p > 0; z: -3; width: 5.4; height: 3; radius: 1.5; antialiasing: true; color: Painted.tones[2]
        x: bar.width / 2 + spots[turn % spots.length] - 16 * p + 5 * Math.sin(p * 8); y: Theme.barHeight + 3 + 32 * p * (0.4 + 0.6 * p); rotation: 20 + 260 * p; opacity: Math.min(1, p * 9) * (1 - p) * 1.4
        transform: Scale { origin.y: 1.5; yScale: 0.4 + 0.6 * Math.abs(Math.cos(8 * breeze.p * 11)) }
    }

    // a sign of the icon font, and one whose picture changes
    component Sign: Text {
        textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter
        font.family: "Material Symbols Outlined"; font.pixelSize: 17; font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
        color: bar.calm
        Behavior on color { enabled: Motion.on; ColorAnimation { duration: Motion.pace(260) } }
    }
    component DipSign: DipText {
        low: 0.35; down: 60; up: 140
        anchors.verticalCenter: parent.verticalCenter
        font.family: "Material Symbols Outlined"; font.pixelSize: 17; font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
        Behavior on color { enabled: Motion.on; ColorAnimation { duration: 200 } }
    }
    // what belongs together stands close; between the groups there is air
    component Group: Row { anchors.verticalCenter: parent.verticalCenter; spacing: rightCluster.tight ? 9 : 15 }

    // ── left: where you are, what is put away, which programs run ──
    Room { pane: bar.glass ? bar.glass.leftPane : null; Row {
        id: leftCluster
        x: bar.panes ? 22 : 24; y: bar.level - bar.halfOf(height)
        readonly property bool tight: bar.width < 1500
        spacing: tight ? 16 : 26
        component Glide: Transition { enabled: bar.panes && Motion.on && bar.wake >= 1; SmoothedAnimation { properties: "x"; velocity: -1; duration: Motion.pace(420) } }      // together with the end of the pane (BarPanes)
        move: Glide {}
        opacity: bar.wakeP(0)
        transform: Translate { y: -5 * (1 - bar.wakeP(0)) }
        // ── workspaces of this screen: blossoms on the twig, open where you are, half open where windows are, a bud where nothing is ──
        Item {
            id: spaces
            anchors.verticalCenter: parent.verticalCenter
            readonly property string mon: bar.screen ? bar.screen.name : ""
            readonly property int now: Workspaces.active[mon] || -1
            readonly property var all: Workspaces.byMon[mon] || []
            readonly property int each: leftCluster.tight ? 26 : 32
            width: Math.max(1, all.length) * each - (each - 20); height: 24
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.NoButton; z: -1
                onWheel: function(w) {
                    var n = FlyoutManager.steps("spaces", w, 120); if (n === 0) return
                    var mon = bar.screen ? bar.screen.name : ""
                    var list = Workspaces.listFor(mon)
                    if (!list.length) return
                    var act = Workspaces.active[mon] || -1
                    var i = 0
                    for (var k = 0; k < list.length; k++) if (list[k].id === act) { i = k; break }
                    i = (i + (n > 0 ? -1 : 1) + list.length) % list.length
                    Workspaces.go(list[i].id)
                }
            }
            // classic ornaments: moons, and a ring round the one you are at, which glides to the next
            Rectangle {
                readonly property int i: spaces.all.findIndex(function(w) { return w.id === spaces.now })
                visible: !bar.twigs && i >= 0; width: 24; height: 24; radius: 12; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.7); border.width: 1; antialiasing: true
                x: Math.max(0, i) * spaces.each + 10 - 12; Behavior on x { enabled: Motion.on && bar.wake >= 1; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutCubic } }
            }
            Repeater {
                model: ScriptModel { values: spaces.all; objectProp: "id" }      // a new list made every mark anew: they jumped instead of opening and closing
                Item {
                    id: place
                    required property var modelData
                    required property int index
                    readonly property bool act: modelData.id === spaces.now
                    property bool fresh: bar.panes && Motion.on && bar.wake >= 1      // on a pane a new one opens out of a bud while the others make room
                    Component.onCompleted: fresh = false
                    readonly property real full: fresh ? 0 : act ? 1 : modelData.windows > 0 ? 0.5 : 0
                    x: index * spaces.each; width: 20; height: 24
                    Behavior on x { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                    Loader { anchors.centerIn: parent; sourceComponent: bar.twigs ? bloomMark : moonMark }
                    Component { id: moonMark; MoonWidget { size: place.act ? 17 : 15; Behavior on size { enabled: Motion.on; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.InOutCubic } } autoPhase: false; glow: false; phase: place.full * 0.5; opacity: place.act ? 1 : place.modelData.windows > 0 ? 0.92 : 0.60 } }
                    Component { id: bloomMark; BarBloom { open: place.full; index: place.index } }
                    HoverHalo { hovered: dotMa.containsMouse; pressed: dotMa.pressed; tint: bar.calm; pad: 5; strength: 0.26 }
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: dotMa.containsMouse; text: place.modelData.name; style: Text.Outline; styleColor: Theme.void_; color: bar.calm; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
                    MouseArea { id: dotMa; anchors { fill: parent; topMargin: -3; bottomMargin: -3; leftMargin: (20 - spaces.each) / 2; rightMargin: anchors.leftMargin }
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Workspaces.go(place.modelData.id) }
                }
            }
        }
        Group {
            Item {
                id: hiddenPip
                visible: Config.barHidden && HiddenState.windows.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: hiddenRow.width; height: 16
                Row {
                    id: hiddenRow
                    height: parent.height; spacing: 4
                    Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: "\ue3e0"; color: bar.calm; font.family: "Material Symbols Outlined"; font.pixelSize: 16 }
                    Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: HiddenState.windows.length; color: bar.calm; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
                Touch { tint: bar.calm; tip: Config.t("hidden.title"); onAct: PopoverManager.toggle("hidden", bar.pipX(hiddenPip), bar.screen) }
            }
            Row {
                id: trayRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: leftCluster.tight ? 6 : 10
                move: Glide {}
                visible: Config.barTray
                // left-click: if the app already has a window somewhere, jump to it (focus by
                // address switches to its workspace/monitor). SNI activate() alone lets the app
                // decide, which often raises nothing visible. No matching window → activate().
                property var pendingSni: null
                property Item pendingItem: null
                function jumpOrActivate(sni, item) { pendingSni = sni; pendingItem = item; trayClients.running = true }
                Process {
                    id: trayClients
                    command: ["hyprctl", "-j", "clients"]
                    stdout: StdioCollector { id: clientsOut }      // whole: a letter cut in two between pieces came out broken
                    onExited: function() {
                        var sni = trayRow.pendingSni
                        trayRow.pendingSni = null
                        if (!sni) return
                        // token matching — raw SNI ids rarely contain the window class verbatim
                        // (WhatsApp: id "whatsapp-desktop-linux1" vs class
                        // "io.github.mimbrero.WhatsAppDesktop"), so compare alnum tokens instead
                        var toks = [], squashedKeys = []
                        // generic words that appear in many SNI ids/titles and would false-match
                        var stop = ["desktop","linux","status","icon","tray","item","application","client"]
                        var fields = [sni.id, sni.title, sni.tooltipTitle]
                        for (var f = 0; f < fields.length; f++) {
                            if (!fields[f] || /^chrome_status_icon/.test(fields[f])) continue      // every Electron program calls itself so: not the browser's window
                            var low = ("" + fields[f]).toLowerCase()
                            squashedKeys.push(low.replace(/[^a-z0-9]/g, ""))
                            var parts = low.split(/[^a-z0-9]+/)
                            for (var p = 0; p < parts.length; p++)
                                if (parts[p].length >= 4 && stop.indexOf(parts[p]) < 0 && toks.indexOf(parts[p]) < 0)
                                    toks.push(parts[p])
                        }
                        // the class says whose window it is. A title counts only when it is the name and nothing else: a page
                        // about Steam is not Steam, and a game of it (steam_app_…) is not either
                        var best = null, most = 0
                        function squash(t) { return ("" + (t || "")).toLowerCase().replace(/[^a-z0-9]/g, "") }
                        try {
                            var cs = JSON.parse(clientsOut.text)
                            for (var i = 0; i < cs.length; i++) {
                                var c = cs[i]
                                if (!c.mapped || !c.workspace) continue
                                var squashedHay = squash((c.class || "") + " " + (c.initialClass || ""))
                                var squashedCls = squash(c.class || c.initialClass), squashedTitle = squash(c.title)
                                var hit = false
                                for (var k = 0; k < toks.length && !hit; k++)
                                    if (squashedHay.indexOf(toks[k]) >= 0) hit = true
                                if (!hit && squashedCls.length >= 4)
                                    for (var q = 0; q < squashedKeys.length && !hit; q++)
                                        if (squashedKeys[q].indexOf(squashedCls) >= 0) hit = true
                                if (/^steam_app_/.test(c.class || "")) hit = false
                                var rank = hit ? 2 : squashedTitle && squashedKeys.indexOf(squashedTitle) >= 0 ? 1 : 0
                                if (rank && c.workspace.id > 0) rank += 0.5
                                if (rank > most) { best = c; most = rank }
                            }
                        } catch(e) {}
                        if (best) Workspaces.goWindow(best.address)
                        else if (sni.onlyMenu && sni.hasMenu && trayRow.pendingItem) trayRow.pendingItem.openMenu()      // it has nothing else
                        else sni.activate()
                    }
                }
                Repeater {
                    // the input method's own sign would only repeat the keyboard's, which stands beside it
                    model: ScriptModel { values: SystemTray.items.values.filter(function(i) { return i.id !== "Fcitx" }) }
                    delegate: Item {
                        id: trayItem
                        width: 18; height: 18
                        // Quickshell's image://icon provider doesn't fall back to hicolor here, so many
                        // tray icons (xembedsniproxy apps etc.) render as a magenta placeholder. Resolve
                        // the icon NAME to a real file via IconResolver (GTK theme lookup) and load that.
                        // SNI items with a custom IconThemePath ("…?path=<dir>") load directly from it.
                        Image {
                            id: trayImg
                            anchors.fill: parent
                            source: {
                                var raw = "" + modelData.icon
                                var i = raw.indexOf("?path=")
                                if (i >= 0) {
                                    var nm = raw.substring(0, i); nm = nm.substring(nm.lastIndexOf("/") + 1)
                                    return Config.fileUrl(raw.substring(i + 6) + "/" + nm)
                                }
                                if (raw.indexOf("image://icon/") === 0) {
                                    var name = raw.substring(13).split("?")[0], url = Config.iconUrl(name)
                                    return url || name in Config.iconCache ? url : shown      // the file is still being looked for
                                }
                                return raw   // a pixmap URL from a native SNI app — use as-is
                            }
                            // the old picture stays until the new one is there, or the letter would flash in between
                            property string shown: ""
                            readonly property bool there: status === Image.Ready || status === Image.Loading && shown !== ""
                            onStatusChanged: if (status !== Image.Loading) shown = status === Image.Ready ? source : ""
                            retainWhileLoading: true
                            fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true
                            visible: false
                        }
                        // silver like the rest of the bar, until it is pointed at; a red mark on it (something is waiting there) stays red
                        ShaderEffect {
                            anchors.fill: parent; visible: trayImg.there
                            property var source: trayImg
                            property real own: trayTouch.containsMouse ? 1 : 0
                            Behavior on own { enabled: Motion.on; NumberAnimation { duration: Motion.pace(200) } }
                            property color silver: bar.calm
                            fragmentShader: Quickshell.shellPath("shaders/bar-silver.frag.qsb")
                        }
                        // last-resort fallback when the icon truly can't resolve — the app's initial
                        Text { textFormat: Text.PlainText
                            anchors.centerIn: parent
                            visible: !trayImg.there
                            text: (modelData.tooltipTitle || modelData.title || modelData.id || "?").charAt(0).toUpperCase()
                            color: bar.calm
                            font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.weight: Font.Bold
                            opacity: trayTouch.containsMouse ? 1 : 0.85
                        }
                        function openMenu() {
                            if (modelData.hasMenu) TrayMenuState.openAt(modelData.menu, bar.pipX(trayItem), bar.screen)
                            else modelData.secondaryActivate()
                        }
                        Touch {
                            id: trayTouch
                            wide: 4; tint: Theme.starlight; tip: modelData.tooltipTitle || modelData.title || modelData.id || Config.t("bar.trayFallback")
                            onAct: { TrayMenuState.close(); trayRow.jumpOrActivate(modelData, trayItem) }
                            onOther: trayItem.openMenu()
                            onMiddle: modelData.secondaryActivate()
                            onWheel: function(w) { var v = w.angleDelta.y; modelData.scroll(v || w.angleDelta.x, v === 0) }
                        }
                    }
                }
            }
        }
    } }

    // ── middle: clock, tonight's moon, weather ──
    Room { id: midRoom; pane: bar.glass ? bar.glass.midPane : null; z: 10
    Item {
        id: centerCluster
        x: bar.halfOf(bar.width) - midRoom.x - bar.halfOf(width); y: bar.level - Theme.barHeight / 2
        width: 46 + 2 * 18 + 2 * Math.max(clockLabel.implicitWidth, weatherCluster.visible ? weatherCluster.width : 0); height: Theme.barHeight
        z: 10
        opacity: bar.wakeP(1)
        Item {
            id: clockLabel
            anchors { verticalCenter: parent.verticalCenter; right: moonWidget.left; rightMargin: 18 }
            implicitWidth: Config.barClockSeconds ? ticking.width : steady.implicitWidth; implicitHeight: steady.implicitHeight
            DipText {
                id: steady; visible: !Config.barClockSeconds; low: 0.55; down: 110; up: 320; calm: visible
                words: visible ? bar.clock : ""
                color: bar.calm
                font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(16); font.weight: Theme.serifTitleWeight; font.letterSpacing: 0.4
            }
            // the figures of this font are not equally wide: with seconds each one gets the same room, so nothing trembles
            Row {
                id: ticking
                visible: Config.barClockSeconds
                readonly property real room: Math.ceil(Math.max.apply(null, "0123456789".split("").map(function(d) { return figures.advanceWidth(d) })))
                FontMetrics { id: figures; font: steady.font }
                Repeater {
                    model: ticking.visible ? bar.clock.length : 0
                    Text {
                        required property int index
                        readonly property bool figure: text >= "0" && text <= "9"
                        textFormat: Text.PlainText; text: bar.clock.charAt(index); width: figure ? ticking.room : implicitWidth; horizontalAlignment: Text.AlignHCenter
                        color: bar.calm; font: steady.font
                    }
                }
            }
            Touch { wide: 8; tint: Theme.gold; strength: 0.24; tip: Config.t("bar.clockTip"); onAct: bar.call("calendar"); onOther: bar.call("console") }       // calendar, right click: console
        }
        // classic ornaments: the ring of the decor pack
        Image {
            id: cradle
            readonly property string url: bar.twigs ? "" : Config.decorUrl("moon-cradle")
            anchors.centerIn: moonWidget; width: 62; height: 62; z: 50
            source: url; visible: url !== ""; asynchronous: true; smooth: true; mipmap: true; opacity: 0.55
            // the id matters: a bare `visible` in here means the WINDOW's, so the hidden ring kept spinning and redrew the whole bar
            SlowPhase { id: spin; calm: true; period: 240000; running: cradle.visible && !Effects.gamesActive && !Motion.covered }
            rotation: -360 * spin.p
        }
        MoonWidget {
            id: moonWidget
            size: bar.panes ? 42 : 46
            glow: !Effects.gamesActive       // stop the breathing halo behind fullscreen games
            live: !Motion.covered
            // pulse with the music (persistent low-rate cava; 0 when barPulse off / no audio / games)
            pulse: (Config.barPulse && !Effects.gamesActive) ? LunarConsoleState.barAvgAmp : 0
            anchors.horizontalCenter: parent.horizontalCenter
            // its middle on the lower edge of the strip, or so low in its pane that it does not reach the windows; while the bar awakens it comes down from above into its seat
            y: (bar.panes ? 27 - 21 - centerCluster.y : Theme.barHeight - 23) - 14 * (1 - bar.wakeP(1))
            z: 100
            Touch { anchors.topMargin: -7; anchors.bottomMargin: 0; tint: Theme.moonstone; strength: 0.24; onAct: bar.call("console"); onOther: bar.call("console") }
        }
        Item {
            id: weatherCluster
            visible: Config.barWeather
            anchors { verticalCenter: parent.verticalCenter; left: moonWidget.right; leftMargin: 18 }
            width: (wxMark.visible ? wxMark.width + 6 : 0) + tempLabel.width; height: tempLabel.implicitHeight
            Sign { id: wxMark; text: bar.wxSign(bar.wxCode, bar.wxIsDay); visible: text !== "" }
            DipText {
                id: tempLabel; low: 0.45; down: 90; up: 260
                anchors { left: wxMark.right; leftMargin: wxMark.visible ? 6 : 0; verticalCenter: parent.verticalCenter }
                words: bar.tempText
                color: bar.calm; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Medium
            }
            Touch { id: tempTouch; wide: 8; strength: 0.24; tip: bar.wxCode < 0 ? "" : Config.t("bar.weatherTip").replace("%1", bar.wxFeels).replace("%2", bar.wxWind); onAct: bar.call("meteore"); onOther: bar.call("console") }
        }
    }

    // ── left of the clock: timers, and the sleep timer (a click ends it). On a pane they never lie over the clock while they come ──
    Item { width: centerCluster.x + (centerCluster.width - moonWidget.width) / 2 - 18 - clockLabel.width - 8; height: bar.height; clip: bar.panes; Row {
        id: timers
        // no room for the minutes between what stands on the left and the clock: the moons alone say how much is left
        readonly property bool brief: (bar.glass ? bar.glass.timersFrom : leftCluster.x + leftCluster.width + 14) > midRoom.x + centerCluster.x - 24 - (eggTimer.on ? eggTimer.full + 16 : 0) - (sleepTimer.on ? sleepTimer.full + 16 : 0)
        x: bar.panes ? 18 : centerCluster.x - 24 - width; y: bar.level - bar.halfOf(height)      // on the end of the pane that makes room for them
        spacing: 16; opacity: bar.wakeP(1)
        // time that runs out: a moon that wanes, and the minutes
        component Waning: Item {
            id: wane
            property bool on: false
            property real frac: 0
            property real secs: 0
            property color tone: bar.calm
            // it keeps its words while it fades: a timer that was ended said "0 s" for a moment
            property var said: ({ frac: 0, secs: 0 })
            function say() { if (on) said = { frac: frac, secs: secs } }
            onOnChanged: Qt.callLater(say)
            onFracChanged: Qt.callLater(say)
            onSecsChanged: Qt.callLater(say)
            readonly property real full: 21 + waneText.implicitWidth
            anchors.verticalCenter: parent.verticalCenter
            visible: opacity > 0.01; opacity: on ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.InCubic } }
            width: waneRow.width; height: 18
            Row {
                id: waneRow
                anchors.verticalCenter: parent.verticalCenter; spacing: 6
                MoonWidget { anchors.verticalCenter: parent.verticalCenter; size: 15; autoPhase: false; glow: false; phase: 0.5 + 0.5 * (1 - wane.said.frac) }
                Text { id: waneText; visible: !timers.brief; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: wane.said.secs < 60 ? Math.ceil(wane.said.secs) + " s" : Math.ceil(wane.said.secs / 60) + " min"; color: wane.tone; font.family: Theme.fontMono; font.pixelSize: Theme.textSM; font.features: ({ "tnum": 1 }) }
            }
        }
        Waning {
            id: eggTimer
            on: !!AlmanacState.next; frac: AlmanacState.nextFrac; secs: AlmanacState.next ? AlmanacState.left(AlmanacState.next) / 1000 : 0
            tone: AlmanacState.next && AlmanacState.next.kind === "focus" ? Theme.rose : bar.calm
            Touch { comes: false; tint: Theme.gold; tip: AlmanacState.next ? AlmanacState.next.label : ""; onAct: bar.call("calendar") }
        }
        Waning {
            id: sleepTimer
            on: SleepTimerState.armed; frac: SleepTimerState.frac; secs: SleepTimerState.remaining; tone: SleepTimerState.action === "poweroff" ? Theme.rose : bar.calm
            Touch { comes: false; tint: Theme.rose; tip: Config.t("bar.sleepCancelHint"); onAct: SleepTimerState.cancel() }
        }
    } }

    // ── what plays, right of the weather ──
    MediaComet {
        id: media
        anchors.left:           centerCluster.right
        anchors.leftMargin:     26
        room: (bar.glass ? bar.glass.mediaTo : rightRoom.x + rightCluster.x) - midRoom.x - x - 26
        y: bar.level - bar.halfOf(height)
        active:     LunarConsoleState.mediaShown
        playing:    LunarConsoleState.mediaPlaying
        title:      LunarConsoleState.mediaTitle.replace(/\s*\n\s*/g, " ")      // one line, whatever the player says
        artist:     LunarConsoleState.mediaArtist.replace(/\s*\n\s*/g, " ")
        progress:   LunarConsoleState.mediaProgress
        ink:        bar.calm
        onCometClicked: bar.call("console")
    }
    }

    // ── right: what happens now | sound and screen | connections | keyboard and batteries | news and the way out ──
    Room { id: rightRoom; pane: bar.glass ? bar.glass.rightPane : null; Row {
        id: rightCluster
        anchors { right: parent.right; rightMargin: bar.panes ? 22 : 24 }
        y: bar.level - bar.halfOf(height)
        property bool tight: bar.width < 1500
        // no room: the least important gives way, one after the other (name of the light effect, speed of the net, numbers and words beside signs)
        property int less: 0
        readonly property real most: bar.glass ? bar.glass.most : bar.width - 24 - spacing - (centerCluster.x + centerCluster.width / 2 + 23 + (weatherCluster.visible ? 18 + weatherCluster.width : 0))
        function fit() {
            var gives = [syncPill.nameRoom, Config.barNet ? netPill.width + 15 : 0, devPip.numberRoom, 0], full = width - syncPill.width + syncPill.goal, k = 0
            for (var c = 0; c < chipList.count; c++) if (chipList.itemAt(c)) gives[3] += chipList.itemAt(c).room
            for (var i = 0; i < less; i++) full += gives[i]
            while (k < gives.length && full > most) full -= gives[k++]
            less = k
        }
        onWidthChanged: Qt.callLater(fit)
        onMostChanged: Qt.callLater(fit)
        spacing: tight ? 16 : 28
        opacity: bar.wakeP(2)
        transform: Translate { y: -5 * (1 - bar.wakeP(2)) }
        Group {
            Text {
                id: sharePip
                // screen-share active — Material Symbols Outlined U+E0E2 (screen_share).
                // Shown only while a cast is live (Effects.screencasting); clicking opens the
                // workspace/window switcher so the user can reach the shared surface — Hyprland's
                // screencast event carries no window address, so we can't focus it directly.
                visible: Effects.screencasting
                text: ""
                font.family: "Material Symbols Outlined"
                font.pixelSize: 16
                font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                color: Theme.rose
                // gentle breathing pulse while sharing (quiet in games / reduced motion)
                SlowPhase { id: sharing; calm: true; period: 1556; running: sharePip.visible && !Effects.gamesActive && !Motion.covered }      // 2 x 900 ms, as fast as Qt ran them at 144 Hz (see MoonWidget)
                opacity: 1 - 0.6 * sharing.wave
                anchors.verticalCenter: parent.verticalCenter
                Touch { comes: false; tint: Theme.rose; tip: Config.t("bar.tipShare"); onAct: bar.call("overview") }
            }
            Text { textFormat: Text.PlainText
                id: recPip
                visible: LunarConsoleState.recording || ReplayState.running
                anchors.verticalCenter: parent.verticalCenter
                text: LunarConsoleState.recording ? "\ue061" : "\ue05a"; color: LunarConsoleState.recording ? Theme.rose : Theme.starlight
                font.family: "Material Symbols Outlined"; font.pixelSize: 16; font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                Touch { tint: recPip.color; tip: Config.t(LunarConsoleState.recording ? "bar.tipRec" : "bar.tipReplay"); onAct: LunarConsoleState.recording ? LunarConsoleState.toggleRecord() : ReplayState.save() }
            }
            Repeater {
                model: ScriptModel { objectProp: "cp"; values: [ { on: Devices.micOn, cp: "\ue029", tip: "bar.tipMic", who: Devices.micApps },
                                                                 { on: Devices.camOn, cp: "\ue04b", tip: "bar.tipCam", who: Devices.camApps } ] }      // a new list made both anew: on a pane they lit up again
                Text { textFormat: Text.PlainText
                    required property var modelData
                    visible: modelData.on
                    text: modelData.cp; color: Theme.rose
                    font.family: "Material Symbols Outlined"; font.pixelSize: 16
                    font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                    anchors.verticalCenter: parent.verticalCenter
                    Touch { still: true; tint: Theme.rose; tip: Config.t(modelData.tip) + (modelData.who.length ? " · " + modelData.who.join(", ") : "") }
                }
            }
            Repeater {
                id: chipList
                model: ScriptModel { values: OrbitState.chips; objectProp: "id" }
                Item {
                    id: orbChip
                    readonly property real room: modelData.icon !== "" ? orbText.implicitWidth + 4 : Math.max(0, orbText.implicitWidth - 48)
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: orbRow.width; height: 16
                    readonly property color tone: modelData.color[0] === "#" ? modelData.color : Theme[modelData.color]
                    Row {
                        id: orbRow
                        height: parent.height; spacing: 4
                        Text { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: orbChip.modelData.icon; textFormat: Text.PlainText; color: orbChip.tone; font.family: "Material Symbols Outlined"; font.pixelSize: 16 }
                        Text { id: orbText; readonly property bool short_: rightCluster.less > 3; visible: text !== "" && !(short_ && orbChip.modelData.icon !== ""); width: short_ ? Math.min(implicitWidth, 48) : implicitWidth; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: orbChip.modelData.text; textFormat: Text.PlainText; color: orbChip.tone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                    }
                    Touch { tint: orbChip.tone; onAct: OrbitState.dropChip(orbChip.modelData.id) }
                }
            }
            Repeater {
                model: OrbitState.loaded.filter(function(x) { return !!x.item.chip })
                Item {
                    required property var modelData
                    width: Math.min(220, extChip.item ? extChip.item.implicitWidth || extChip.item.width : 0); height: 20; clip: true
                    Loader { id: extChip; anchors.verticalCenter: parent.verticalCenter; sourceComponent: parent.modelData.item.chip }
                }
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: syncPill.width; height: syncPill.height; visible: width > 1
                SyncWidget { id: syncPill; ink: bar.calm; nameless: rightCluster.less > 0 }
                Touch {
                    tint: Theme.gold; tip: syncPill.tip; onAct: SeleneSyncState.togglePlay()
                    onWheel: function(w) { var n = FlyoutManager.steps("sync", w, 24); if (n) SeleneSyncState.setBrightness(SeleneSyncState.brightness + n) }
                }
            }
            Item {
                id: claudePip
                visible: Config.barClaude && ClaudeState.marks.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: claudeDots.width; height: 16
                Row { id: claudeDots; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Repeater {
                    model: ClaudeState.marks.slice(0, 5)
                    Rectangle {
                        required property var modelData
                        readonly property color tone: ClaudeState.tint(modelData.state)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 9; height: 9; radius: 5
                        color: modelData.state === "busy" ? "transparent" : tone
                        border.color: tone; border.width: 1.5
                    }
                }
                Text { textFormat: Text.PlainText; visible: ClaudeState.marks.length > 5; anchors.verticalCenter: parent.verticalCenter; text: "+" + (ClaudeState.marks.length - 5); color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
                }
                Touch {
                    tint: Theme.gold; onAct: PopoverManager.toggle("claude", bar.pipX(claudePip), bar.screen)
                    tip: { var c = ClaudeState.counts, out = []; ["waiting", "busy", "done"].forEach(function(k) { if (c[k]) out.push(c[k] + " " + Config.t("claude." + k)) }); return "Claude · " + out.join(" · ") }
                }
            }
            Sign {
                id: drivePip
                visible: Config.barDrives && DriveState.drives.length > 0
                text: "\ue1e0"; color: bar.calm
                Touch { tip: DriveState.drives.map(DriveState.label).join(", "); onAct: PopoverManager.toggle("drive", bar.pipX(drivePip), bar.screen) }
            }
        }
        Group {
            DipSign {
                id: volIcon
                // volume — Material Symbols Outlined codepoints: volume_up E050,
                // volume_down E04D, volume_mute (waveless) E04E, volume_off (crossed) E04F.
                // The old map had E04D/E04F swapped: mid volume showed the crossed
                // "muted" speaker, and muted showed a normal speaker in red.
                words: bar.volumeMuted ? "\ue04f"
                    : bar.volumePct > 60 ? "\ue050"
                    : bar.volumePct > 20 ? "\ue04d"
                    :                      "\ue04e"
                color: bar.volumeMuted ? Theme.rose : bar.calm
                // the slider under the hand; a press opens the whole sound window, the middle button mutes
                Touch { slider: "vol"; onAct: PopoverManager.toggle("audio", bar.pipX(parent), bar.screen); onMiddle: LunarConsoleState.toggleMute(); onOther: bar.call("console") }
            }
            DipSign {
                id: micIcon
                words: LunarConsoleState.micMuted ? "\ue02b" : "\ue029"
                color: LunarConsoleState.micMuted ? Theme.rose : bar.calm
                // as the speaker beside it: a press opens the sound window, the middle button mutes
                Touch { slider: "mic"; tint: Theme.magenta; onAct: PopoverManager.toggle("audio", bar.pipX(parent), bar.screen); onMiddle: LunarConsoleState.toggleMic(); onOther: bar.call("console") }
            }
            Sign {
                text: "\ue1ac"
                Touch { slider: "bright"; tint: Theme.gold; still: true; onOther: bar.call("console") }
            }
            Text {
                id: nightPip
                // night-light quick-toggle — Material Symbols Outlined dark_mode (U+E51C).
                // Only shown when gammastep is present; FILL/gold when warm, click flips manual↔off.
                visible: LunarConsoleState.nightAvailable
                text: ""
                font.family: "Material Symbols Outlined"
                font.pixelSize: 16
                font.variableAxes: ({ "FILL": LunarConsoleState.nightOn ? 1 : 0, "wght": 400, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                color: LunarConsoleState.nightOn ? Theme.gold : bar.calm
                Behavior on color { enabled: Motion.on; ColorAnimation { duration: Motion.pace(260) } }
                anchors.verticalCenter: parent.verticalCenter
                Touch { tint: Theme.gold; tip: Config.t("bar.tipNight"); onAct: LunarConsoleState.toggleNight(); onOther: bar.call("console") }
            }
        }
        Group {
            Rectangle {
                visible: Config.barNet && rightCluster.less < 2
                id: netPill
                height: 16; width: netRow.width + 12; radius: 3
                color: "transparent"
                anchors.verticalCenter: parent.verticalCenter
                function fmtRate(kbs) { var m = kbs / 1024; return kbs < 999.5 ? Math.round(kbs) + "k" : (m < 9.95 ? m.toFixed(1) : Math.round(m)) + "M" }
                // each number has its room and grows outward: neither the other one nor a neighbour moves
                TextMetrics { id: netRoom; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.features: ({ "tnum": 1 }); text: "↓888M" }
                Row {
                    id: netRow
                    anchors.centerIn: parent; spacing: 6
                    Repeater {
                        model: 2
                        Text { textFormat: Text.PlainText; required property int index; width: Math.ceil(netRoom.advanceWidth); horizontalAlignment: index ? Text.AlignLeft : Text.AlignRight; text: index ? "↑" + netPill.fmtRate(SystemTelemetry.barTx) : "↓" + netPill.fmtRate(SystemTelemetry.barRx); color: bar.calm; font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.features: ({ "tnum": 1 }) }
                    }
                }
                Touch { tip: Config.t("bar.netIp") + (SystemTelemetry.ipv4 || Config.t("bar.netNoIp")); onAct: bar.call("astrolabe") }
            }
                Sign {
                    text: bar.wifiConnected ? "\ue63e" : "\ue648"; color: bar.wifiConnected ? bar.calm : bar.faint
                    visible: bar.wifiConnected || !bar.ethConnected || !Config.barEthernet
                    Touch { tip: "Wi-Fi · " + (bar.wifiConnected ? NetState.ssid || Config.t("status.connected") : Config.t("bar.netNoIp")); onAct: PopoverManager.toggle("wifi", bar.pipX(parent), bar.screen); onOther: bar.call("console") }
                }
            Sign {
                // ethernet — Material Symbols Outlined: lan U+EB2F, dim when down
                visible: Config.barEthernet && bar.ethConnected
                text: "\ueb2f"
                Touch { still: true; tip: "Ethernet · " + Config.t(bar.ethConnected ? "status.connected" : "bar.netNoIp"); onOther: bar.call("console") }
            }
            Sign {
                id: btPip
                // bluetooth — Material Symbols Outlined U+E1A7
                text: "\ue1a7"
                Touch { tip: Config.t("bar.tipBt"); onAct: PopoverManager.toggle("bt", bar.pipX(btPip), bar.screen); onOther: bar.call("console") }
            }
        }
        Group {
            Rectangle {
                height: 16; width: kbLabel.widest + 2; radius: 3
                color: "transparent"
                anchors.verticalCenter: parent.verticalCenter
                // a click goes to the next layout, a right click lists them
                Touch {
                    tint: Theme.gold; tip: Config.t("bar.tipKb")
                    onAct: Quickshell.execDetached(["sh", "-c",
                        "s=\"$HOME/.config/hypr/scripts/keyboard-layout.sh\"; [ -x \"$s\" ] && exec \"$s\"; "
                      + "hyprctl switchxkblayout all next"])
                    onOther: PopoverManager.toggle("keyboard", bar.pipX(parent), bar.screen)
                }
                DipText {
                    id: kbLabel; low: 0.3; down: 70; up: 180
                    anchors.centerIn: parent
                    words: bar.kbLayout
                    property real widest: 0      // the marks beside it do not move from one layout to the next
                    onImplicitWidthChanged: widest = Math.max(widest, implicitWidth)
                    color: words === "あ" ? Theme.gold : bar.calm
                    font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.DemiBold
                }
            }
            Item {
                id: devPip
                readonly property real numberRoom: low ? devNumber.implicitWidth + 4 : 0
                readonly property var dev: Devices.lowest
                readonly property bool low: !!dev && !dev.charging && dev.pct <= 20
                readonly property color tone: low ? Theme.rose : bar.calm
                // what it is: BlueZ says so, devices.sh names headsets, the rest of the kernel's list is taken for mice
                readonly property string sign: {
                    var d = dev && dev.bt ? LunarConsoleState.btDevices.find(function(x) { return (x.name || x.address) === dev.name }) : null, what = d ? d.icon || "" : dev && dev.kind || "mouse"
                    return /head|audio/.test(what) ? "\uf01f" : /keyboard/.test(what) ? "\ue312" : /gaming/.test(what) ? "\uea28" : /phone/.test(what) ? "\ue324" : "\ue323"
                }
                visible: Config.deviceBattery && !!dev
                anchors.verticalCenter: parent.verticalCenter
                width: devRow.width; height: 16
                Row {
                    id: devRow
                    height: parent.height; spacing: 4
                    Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: devPip.sign; color: devPip.tone
                           font.family: "Material Symbols Outlined"; font.pixelSize: 16; font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 }) }
                    Text { textFormat: Text.PlainText; visible: devPip.low && rightCluster.less < 3; id: devNumber; anchors.verticalCenter: parent.verticalCenter; text: devPip.dev ? devPip.dev.pct + "%" : ""; color: devPip.tone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                }
                Touch { tint: Theme.gold; tip: Devices.batteries.map(function(b) { return b.name + " " + b.pct + (b.charging ? "%+" : "%") }).join(" · "); onAct: PopoverManager.toggle("devices", bar.pipX(devPip), bar.screen); onOther: bar.call("console") }
            }
            Item {
                id: batPip
                // laptop only — a small charge dial and its number; click opens the battery popover
                visible: Laptop.present
                anchors.verticalCenter: parent.verticalCenter
                width: batRow.width; height: 16
                Row {
                    id: batRow
                    height: parent.height; spacing: 5
                    MoonWidget { anchors.verticalCenter: parent.verticalCenter; size: 14; autoPhase: false; glow: false; phase: Laptop.pct / 200 }
                    Text { textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        text: Laptop.pct + (Laptop.charging ? "%+" : "%"); color: Laptop.low ? Laptop.tint : bar.calm
                        font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    }
                }
                Touch { tint: Laptop.tint; tip: Config.t("laptop.title") + " · " + Laptop.stateText; onAct: PopoverManager.toggle("battery", bar.pipX(batPip), bar.screen); onOther: bar.call("console") }
            }
        }
        Group {
            Sign {
                id: bellPip
                // notifications — Material Symbols Outlined U+E7F4, crossed U+E7F6 while they are not shown
                readonly property bool quiet: LunarConsoleState.dndEffective
                text: quiet ? "\ue7f6" : "\ue7f4"
                color: quiet ? bar.faint : bar.calm
                Rectangle {
                    // scale/fade in-out instead of popping (visible gates rendering at rest)
                    property bool on: JournalState.unread > 0
                    visible: opacity > 0.01
                    opacity: on ? 1 : 0
                    scale: on ? 1 : 0.4
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 180 } }
                    Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    width: 6; height: 6; radius: 3; color: Theme.rose
                    anchors { top: parent.top; right: parent.right; topMargin: 1; rightMargin: 0 }
                }
                // quiet hours and the focus timer end by themselves: there a right click changes nothing, the tip says why
                Touch { tint: Theme.gold; tip: LunarConsoleState.dndWhy || Config.t(bellPip.quiet ? "bar.tipQuiet" : "bar.tipBell"); onAct: JournalState.toggle(); onOther: if (LunarConsoleState.dndWhy === "") LunarConsoleState.toggleDnd() }
            }
            Sign {
                // power_settings_new — Material Symbols Outlined U+E8AC
                text: "\ue8ac"
                Touch { tint: Theme.rose; tip: Config.t("bar.tipPower"); onAct: bar.call("power") }
            }
        }
    } }
}
