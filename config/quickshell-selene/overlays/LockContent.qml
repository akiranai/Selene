import "."
import ".."   // shell-root module — resolves the Sounds singleton from any subdir
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Visual + input layer for the lock screen, shared by the real ext-session-lock surface
// (LockScreen.qml) and the safe preview window (LockPreview.qml). NO PAM and NO WlSessionLock
// here — the parent wires those. Deliberately light on GPU: no fullscreen layer-blur FBO and
// no blurred glow FBO (those hung the lock surface across two monitors); soft gradients instead.
//
// Parent contract:
//   active        — true while shown (gates clock timer, chibi playback, animations)
//   unlocking     — true → fade everything out (success)
//   status/failed — line under the password field (checking / wrong password)
//   password      — read the typed secret (alias to the field)
//   submitted()   — Return pressed → parent should authenticate
//   focusField()/clearField()/doShake() — parent drives these
Item {
    id: content
    anchors.fill: parent

    property bool active: true
    property bool unlocking: false
    property string status: ""
    property bool failed: false
    property alias password: passInput.text

    signal submitted()
    // the login screen (greeter.qml) reuses these visuals for another account: it overrides the
    // name, avatar and hint, and Tab / Shift+Tab ask it to switch user (ignored when locked)
    property string userName: Quickshell.env("USER") || ""
    property string faceSource: "file://" + Quickshell.env("HOME") + "/.face"
    property string hintText: Config.t("lock.hint")
    signal userCycle(int step)
    function focusField() { passInput.forceActiveFocus() }
    function clearField() { passInput.text = "" }
    function doShake()    { shakeAnim.restart() }

    onVisibleChanged: if (visible) WeatherData.fetch()   // refresh the top card whenever shown

    readonly property real bright: Math.max(0.4, Math.min(1.6, Config.lockBackdropBright))

    // ── sound visualizer feed ───────────────────────────────────────────────────
    // Run cava only while the lock is shown AND music plays (the `when:` keeps this from fighting
    // the Console's own cavaActive binding when the lock is hidden). The equalizer below reads
    // LunarConsoleState.spectrum (48 bands, 0..1) directly.
    Binding {
        target: LunarConsoleState; property: "cavaActive"
        value: content.visible && LunarConsoleState.mediaPlaying && Config.consoleCava
        when: content.visible
    }

    // ── moon-phase helpers (synodic age → 0=new … 0.5=full) ─────────────────────
    function moonFrac(date) {
        var jd = date.getTime() / 86400000.0 + 2440587.5
        var age = ((jd - 2451550.1) % 29.53058867 + 29.53058867) % 29.53058867
        return age / 29.53058867
    }
    function moonName(date) {
        var n = [Config.t("bar.moonNew"), Config.t("bar.moonWaxingCrescent"), Config.t("bar.moonFirstQuarter"),
                 Config.t("bar.moonWaxingGibbous"), Config.t("bar.moonFull"), Config.t("bar.moonWaningGibbous"),
                 Config.t("bar.moonLastQuarter"), Config.t("bar.moonWaningCrescent")]
        return n[Math.floor(content.moonFrac(date) * 8 + 0.5) % 8]
    }

    // live clock
    property string hh: "--"
    property string mm: "--"
    property string dateStr: ""
    function tickClock() {
        var d = new Date(), h = d.getHours()
        if (!Config.barClock24) { h = h % 12; if (h === 0) h = 12 }
        content.hh = Config.barClock24 ? (h < 10 ? "0" + h : "" + h) : ("" + h)
        content.mm = d.getMinutes() < 10 ? "0" + d.getMinutes() : "" + d.getMinutes()
        // lexicon day/month names — Qt.formatDateTime alone ignores the UI locale
        var ds = Config.t("calendar.weekday" + d.getDay()) + " " + d.getDate() + " " + Config.t("calendar.month" + d.getMonth())
        content.dateStr = ds.charAt(0).toUpperCase() + ds.slice(1)
    }
    Timer { interval: 1000; running: content.visible; repeat: true; triggeredOnStart: true; onTriggered: content.tickClock() }
    Component.onCompleted: {
        content.tickClock(); WeatherData.fetch()   // fetch on load (visible is already true → onVisibleChanged won't fire)
        if (Config.animations) duskAnim.restart(); else content.duskP = 1
    }

    // ── unlock dawn — on success the sky brightens while the centrepiece and clock
    // lift away, just ahead of the whole stage fading (releaseTimer fires at 340ms).
    property real dawnP: 0
    // ── engage "dusk" — the mirror of dawn: clock / weather / login rise in
    // staggered when the lock surface maps (duskF curve, like the bar's wakeP)
    property real duskP: 0
    NumberAnimation { id: duskAnim; target: content; property: "duskP"; from: 0; to: 1; duration: 750; easing.type: Easing.OutCubic }
    function duskF(k) { var t = Math.max(0, Math.min(1, (duskP - k * 0.16) / 0.55)); return 1 - Math.pow(1 - t, 3) }
    onUnlockingChanged: {
        if (unlocking) { if (Config.animations) { dawnAnim.restart(); unlockDust.burst() } Sounds.play("unlock") }
        else dawnP = 0
    }
    NumberAnimation { id: dawnAnim; target: content; property: "dawnP"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }

    Item {
        id: stage
        anchors.fill: parent
        opacity: content.unlocking ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        // ── blurred dark desktop base (the deep-void wallpaper, dimmed) ─────────
        Rectangle { anchors.fill: parent; color: Theme.void_ }
        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl("../assets/wallpaper-deep-void.png")
            fillMode: Image.PreserveAspectCrop
            // half-res decode (sits dimmed at 0.5 under a veil — invisible difference)
            // and no cache: the ~20MB full-res pixmap used to outlive the lock session
            sourceSize.width: 1920
            smooth: true; asynchronous: true; cache: false
            opacity: 0.5
        }
        Rectangle {   // brightness veil — darker backdrop setting → heavier veil
            anchors.fill: parent
            color: Theme.void_
            opacity: Math.max(0.0, Math.min(0.82, 1.05 - content.bright * 0.6))
        }

        // ── drifting nebula + procedural twinkle + shooting stars ───────────────
        SpaceBackdrop {
            anchors.fill: parent
            skyKind: "lock"            // dedicated lock/screensaver sky (falls back to the surfaces sky)
            tintPrimary: Theme.astral
            tintAccent: Theme.crystal
            // the lock lives at its own hour of the night (midnight, the crown, no meteors) and
            // barely moves: a held breath
            hour: SkyHours.hour("lock")
            driftScale: 1 / 3
            // dawn: the nebula flares brighter as the lock releases
            opacity: 0.85 * content.bright * (1 + 0.6 * content.dawnP)
        }

        // intensified twinkling starfield over the nebula
        Repeater {
            model: 120
            Rectangle {
                width: Math.random() < 0.18 ? 2.8 : 1.4; height: width; radius: width / 2
                color: Math.random() < 0.12 ? Theme.gold : Theme.starlight
                x: Math.random() * content.width
                y: Math.random() * content.height * 0.9
                SequentialAnimation on opacity {
                    loops: Animation.Infinite; running: content.visible
                    NumberAnimation { to: 0.15; duration: 1200 + Math.random() * 2200 }
                    NumberAnimation { to: 0.95; duration: 1200 + Math.random() * 2200 }
                }
            }
        }

        // (shooting stars come from the CosmicBackdrop shader in SpaceBackdrop — the nebula's
        // own procedural meteors; no hand-rolled QML comets here.)

        // soft top/bottom vignette
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0.024, 0.031, 0.055, 0.42) }
                GradientStop { position: 0.28; color: "transparent" }
                GradientStop { position: 0.74; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0.024, 0.031, 0.055, 0.5) }
            }
        }

        // ════════════════════════ SOUND — mirrored equalizer + sparks ══════════
        // Full-width spectrum along the bottom: bars rise from a baseline, mirror into a glassy
        // reflection below, and fling a spark off the tip on peaks. Reads LunarConsoleState.spectrum
        // (48 bands). Self-driving — each spectrum update dirties the bars → forces a lock render.
        Item {
            id: equalizer
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            width: parent.width * 0.4                       // centered 40% strip — clear of clock/login
            height: Math.min(150, content.height * 0.17)
            visible: LunarConsoleState.mediaActive
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

            readonly property int bars: LunarConsoleState.cavaBands
            readonly property real baseY: height * 0.62    // bars rise above; reflection below
            readonly property real maxBar: height * 0.52

            Repeater {
                model: equalizer.bars
                delegate: Item {
                    id: cell
                    required property int index
                    readonly property real amp: (LunarConsoleState.spectrum && index < LunarConsoleState.spectrum.length)
                                                ? LunarConsoleState.spectrum[index] : 0
                    width: equalizer.width / equalizer.bars
                    height: equalizer.height
                    x: index * width
                    property real bh: 2 + amp * equalizer.maxBar
                    Behavior on bh { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                    // main bar — rises up from the baseline (gold → crystal, glowing tip)
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(2, parent.width * 0.55); radius: width / 2
                        y: equalizer.baseY - cell.bh
                        height: cell.bh
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.95) }
                            GradientStop { position: 1.0; color: Theme.crystal }
                        }
                    }
                    // reflection — mirrored below the baseline, shorter + faded into a glassy floor
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(2, parent.width * 0.55); radius: width / 2
                        y: equalizer.baseY
                        height: cell.bh * 0.5
                        opacity: 0.22
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.gold }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                    // spark — flicks off the tip on a peak
                    Rectangle {
                        id: spark
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 3.5; height: 3.5; radius: 1.75
                        color: Theme.moonstone
                        y: equalizer.baseY - cell.bh
                        opacity: 0
                    }
                    onAmpChanged: if (amp > 0.8 && !sparkAnim.running) sparkAnim.start()
                    SequentialAnimation {
                        id: sparkAnim
                        ScriptAction { script: spark.y = equalizer.baseY - cell.bh }
                        ParallelAnimation {
                            NumberAnimation { target: spark; property: "opacity"; from: 0.95; to: 0.0; duration: 560 }
                            NumberAnimation { target: spark; property: "y"; to: equalizer.baseY - cell.bh - 46; duration: 560; easing.type: Easing.OutCubic }
                            NumberAnimation { target: spark; property: "scale"; from: 1.5; to: 0.5; duration: 560 }
                        }
                    }
                }
            }
        }

        // ════════════════════════ WEATHER — top centre ════════════════════════
        Rectangle {
            id: weatherCard
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.max(20, content.height * 0.042)
            // dusk: drifts down into place second
            opacity: content.duskF(1) * (1 - content.dawnP)
            transform: Translate { y: -10 * (1 - content.duskF(1)) }
            radius: 22
            color: Qt.rgba(1, 1, 1, 0.09)
            border.color: Qt.rgba(0.745, 0.804, 0.96, 0.3); border.width: 1
            width: wcol.implicitWidth + 60
            height: wcol.implicitHeight + 32

            Column {
                id: wcol
                anchors.centerIn: parent
                spacing: 12

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14
                    MoonWidget { anchors.verticalCenter: parent.verticalCenter
                        size: 24; glow: false; sparkle: false; autoPhase: true }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: WeatherData.live
                        text: Math.round(WeatherData.temp) + "°" + (Config.weatherUnit === "fahrenheit" ? "F" : "C")
                        color: Theme.moonstone; font.family: Theme.fontSans
                        font.pixelSize: 26; font.weight: Font.DemiBold
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: WeatherData.live
                        text: "·"; color: Qt.rgba(0.62, 0.66, 0.76, 1); font.pixelSize: 22
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: content.moonName(new Date())
                        color: Qt.rgba(0.78, 0.81, 0.89, 1); font.family: Theme.fontSans; font.pixelSize: 20
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 28
                    visible: WeatherData.live && WeatherData.daily.length > 0
                    Repeater {
                        model: Math.min(4, WeatherData.daily.length)
                        Column {
                            id: fday
                            required property int index
                            readonly property var d: WeatherData.daily[index]
                            readonly property var dayDate: {
                                var dt = new Date(); dt.setDate(dt.getDate() + index); dt.setHours(12, 0, 0, 0); return dt
                            }
                            spacing: 5
                            // the async fetch used to pop all 4 days at once — rise per day
                            opacity: 0
                            transform: Translate { id: fdayTr; y: 6 }
                            Component.onCompleted: if (Motion.on) fdayRise.restart(); else { opacity = 1; fdayTr.y = 0 }
                            SequentialAnimation {
                                id: fdayRise
                                PauseAnimation { duration: index * 70 }
                                ParallelAnimation {
                                    NumberAnimation { target: fday; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: fdayTr; property: "y"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: (fday.index === 0 ? Config.t("lock.today") : (fday.d ? fday.d.dow : "")).toUpperCase()
                                color: Qt.rgba(0.62, 0.66, 0.76, 1); font.family: Theme.fontSans
                                font.pixelSize: 12; font.weight: Font.DemiBold; font.letterSpacing: 1
                            }
                            MoonWidget {
                                anchors.horizontalCenter: parent.horizontalCenter
                                size: 18; glow: false; sparkle: false
                                autoPhase: false; phase: content.moonFrac(fday.dayDate)
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                textFormat: Text.RichText
                                text: "<b><font color='#eef1f8'>" + (fday.d ? fday.d.high : "") + "°</font></b> "
                                      + "<font color='#aab2c8'>" + (fday.d ? fday.d.low : "") + "°</font>"
                                font.family: Theme.fontSans; font.pixelSize: 15
                            }
                        }
                    }
                }
            }
        }

        // ════════════════════════ MUSIC — now playing (below weather) ══════════
        Rectangle {
            id: musicBar
            visible: opacity > 0.01
            opacity: LunarConsoleState.mediaActive ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 300 } }
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: weatherCard.bottom
            anchors.topMargin: 14
            radius: 22
            color: Qt.rgba(1, 1, 1, 0.09)
            border.color: Qt.rgba(0.745, 0.804, 0.96, 0.3); border.width: 1
            height: 50
            width: mrow.implicitWidth + 38

            Row {
                id: mrow
                anchors.centerIn: parent
                spacing: 14

                Text {   // previous
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(0xe045)
                    font.family: "Material Symbols Rounded"; font.pixelSize: 22
                    font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 24 })
                    readonly property bool en: !!LunarConsoleState.player && LunarConsoleState.player.canGoPrevious
                    color: en ? (ph.hovered ? Theme.moonstone : Theme.gold) : Qt.rgba(0.75, 0.82, 1, 0.3)
                    HoverHandler { id: ph; enabled: parent.en }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: parent.en
                        cursorShape: Qt.PointingHandCursor; onClicked: if (LunarConsoleState.player) LunarConsoleState.player.previous() }
                }
                Text {   // play / pause
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(LunarConsoleState.mediaPlaying ? 0xe034 : 0xe037)
                    font.family: "Material Symbols Rounded"; font.pixelSize: 26
                    font.variableAxes: ({ "FILL": 1, "wght": 600, "GRAD": 0, "opsz": 24 })
                    color: pph.hovered ? Theme.moonstone : Theme.gold
                    HoverHandler { id: pph }
                    MouseArea { anchors.fill: parent; anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { var p = LunarConsoleState.player; if (p) LunarConsoleState.mediaPlaying ? p.pause() : p.play() } }
                }
                Text {   // next
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(0xe044)
                    font.family: "Material Symbols Rounded"; font.pixelSize: 22
                    font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 24 })
                    readonly property bool en: !!LunarConsoleState.player && LunarConsoleState.player.canGoNext
                    color: en ? (nh.hovered ? Theme.moonstone : Theme.gold) : Qt.rgba(0.75, 0.82, 1, 0.3)
                    HoverHandler { id: nh; enabled: parent.en }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: parent.en
                        cursorShape: Qt.PointingHandCursor; onClicked: if (LunarConsoleState.player) LunarConsoleState.player.next() }
                }
                Text {   // title — artist
                    anchors.verticalCenter: parent.verticalCenter
                    text: [LunarConsoleState.mediaTitle, LunarConsoleState.mediaArtist].filter(Boolean).join("  —  ")
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 15; font.weight: Font.Medium
                    width: Math.min(implicitWidth, 420); elide: Text.ElideRight
                }
            }
        }

        // ════════════════════════ CHIBI — centre stage ════════════════════════
        Item {
            id: chibiStage
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(48, content.height * 0.09)
            width: Math.min(content.width * 0.36, 460)
            height: Math.min(content.height * 0.6, 700)
            // dawn: the centrepiece lifts and dissolves upward as the lock releases
            transform: Translate { y: -44 * content.dawnP }
            opacity: 1 - content.dawnP
            // unlock flourish — stardust bursts from the centrepiece as it ascends
            Stardust { id: unlockDust; anchors.centerIn: parent; tint: Theme.gold; count: 12; travel: 64; life: 330; sparkSize: 13; z: 5 }

            // AnimatedImage/QMovie does NOT repaint its frame on a WlSessionLock surface (even
            // though shader animations do), so we pre-explode the GIF to PNG frames once and
            // cycle a plain Image.source — the standard texture path that renders everywhere.
            property int frames: 0
            property int idx: 0
            property int delayMs: 40
            property string extractedFor: ""
            readonly property string dir: "/tmp/selene-lockchibi"
            readonly property bool hasChibi: Config.lockChibi !== "" && frames > 0
            function pad4(n) { var s = "" + n; while (s.length < 4) s = "0" + s; return s }
            function ensureFrames() {
                if (Config.lockChibi === "") { frames = 0; return }
                if (extractedFor === Config.lockChibi && frames > 0) return
                chibiExtract.running = false; chibiExtract.running = true
            }
            Component.onCompleted: ensureFrames()
            Connections { target: Config; function onLockChibiChanged() { chibiStage.frames = 0; chibiStage.ensureFrames() } }

            Process {
                id: chibiExtract
                command: ["bash", Quickshell.shellPath("scripts/lock-chibi-frames.sh"), Config.lockChibi]
                property string buf: ""
                stdout: SplitParser { onRead: function(l) { chibiExtract.buf += l + " " } }
                onExited: {
                    var parts = chibiExtract.buf.trim().split(/\s+/)
                    var n = parseInt(parts[0]), d = parseInt(parts[1])
                    chibiStage.frames = isNaN(n) ? 0 : n
                    chibiStage.delayMs = (isNaN(d) || d < 20) ? 40 : d
                    chibiStage.idx = 0
                    chibiStage.extractedFor = Config.lockChibi
                    chibiExtract.buf = ""
                }
            }

            // soft accent glow pooled under the centrepiece (plain gradient — no blur FBO)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -parent.height * 0.02
                width: parent.width * 1.15; height: parent.height * 0.5
                radius: height / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 0.22) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
                opacity: 0.6
            }

            Image {
                id: chibi
                anchors.fill: parent
                visible: chibiStage.hasChibi
                source: chibiStage.frames > 0
                        ? ("file://" + chibiStage.dir + "/f-" + chibiStage.pad4(chibiStage.idx) + ".png") : ""
                fillMode: Image.PreserveAspectFit
                cache: true; smooth: true
            }
            Timer {   // advance frames (event-loop timer → dirties Image.source → repaints on the lock)
                running: content.visible && chibiStage.frames > 1
                interval: chibiStage.delayMs
                repeat: true
                onTriggered: chibiStage.idx = (chibiStage.idx + 1) % chibiStage.frames
            }
            MoonWidget {   // fallback centrepiece only when no chibi is configured
                anchors.centerIn: parent
                visible: Config.lockChibi === ""
                size: Math.min(parent.width, parent.height * 0.5, 240)
            }
        }

        // ════════════════════════ CLOCK — bottom left ══════════════════════════
        Column {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.max(24, content.width * 0.04)
            anchors.bottomMargin: Math.max(28, content.height * 0.055)
            spacing: Math.max(6, content.height * 0.012)
            // dusk: rises in first · dawn: lifts away gently with the centrepiece
            transform: Translate { y: -26 * content.dawnP + 14 * (1 - content.duskF(0)) }
            opacity: (1 - content.dawnP) * content.duskF(0)

            Row {
                spacing: 0
                readonly property int clockPx: Math.round(Math.min(content.width * 0.115, 200))
                Text { text: content.hh; color: "#ffffff"; font.family: Theme.fontMono
                    font.pixelSize: parent.clockPx; font.weight: Font.Normal
                    style: Text.Raised; styleColor: Qt.rgba(0.59, 0.67, 1.0, 0.18) }
                Text { text: ":"; color: "#ffffff"; opacity: 0.55; font.family: Theme.fontMono
                    font.pixelSize: parent.clockPx; font.weight: Font.Light }
                Text { id: lockMM; text: content.mm; color: "#ffffff"; font.family: Theme.fontMono
                    font.pixelSize: parent.clockPx; font.weight: Font.Normal
                    style: Text.Raised; styleColor: Qt.rgba(0.59, 0.67, 1.0, 0.18)
                    // the giant minute digits breathe through the flip instead of snapping
                    onTextChanged: if (Motion.on && content.visible) mmDip.restart()
                    SequentialAnimation { id: mmDip
                        NumberAnimation { target: lockMM; property: "opacity"; to: 0.35; duration: 140 }
                        NumberAnimation { target: lockMM; property: "opacity"; to: 1; duration: 420; easing.type: Easing.OutCubic }
                    } }
            }
            Text {
                text: content.dateStr
                color: Qt.rgba(0.667, 0.698, 0.784, 1); font.family: Theme.fontSans
                font.pixelSize: Math.round(Math.min(content.width * 0.017, 30)); font.letterSpacing: 1
            }
        }

        // ════════════════════════ LOGIN — bottom right ═════════════════════════
        Row {
            id: loginRow
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.max(24, content.width * 0.04)
            anchors.bottomMargin: Math.max(30, content.height * 0.058)
            spacing: 18
            // dusk: rises in last
            opacity: content.duskF(2) * (1 - content.dawnP)
            transform: [ Translate { y: 14 * (1 - content.duskF(2)) }, Translate { id: shakeT; x: 0 } ]
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shakeT; property: "x"; to:  7; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to: -7; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to:  5; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to: -5; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to:  0; duration: 50 }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 9

                Text {
                    anchors.right: parent.right
                    text: content.userName
                    color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: 22; font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.right: parent.right
                    width: 200; height: 34; color: "transparent"
                    Rectangle {
                        id: passLine
                        anchors.bottom: parent.bottom; width: parent.width; height: 1.5
                        color: content.failed ? Theme.rose
                             : passInput.activeFocus ? Theme.gold : Qt.rgba(0.745, 0.804, 0.96, 0.28)
                        Behavior on color { ColorAnimation { duration: 200 } }
                        // rose pulse riding the shake on a failed attempt
                        Connections { target: content; function onFailedChanged() { if (content.failed && Motion.on) failPulse.restart() } }
                        SequentialAnimation { id: failPulse
                            NumberAnimation { target: passLine; property: "height"; to: 3; duration: 90; easing.type: Easing.OutCubic }
                            NumberAnimation { target: passLine; property: "height"; to: 1.5; duration: 260; easing.type: Easing.OutCubic }
                        }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 2; verticalCenter: passInput.verticalCenter }
                        text: "↵"; color: passInput.activeFocus ? Theme.gold : Qt.rgba(0.5, 0.53, 0.62, 1); font.pixelSize: Theme.textMD
                    }
                    // input capture only — bullets/caret hidden; the animated dot row below is the visual
                    TextInput {
                        id: passInput
                        anchors { left: parent.left; right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 7 }
                        echoMode: TextInput.Password
                        color: "transparent"
                        cursorVisible: false
                        horizontalAlignment: TextInput.AlignRight
                        font.family: Theme.fontSans; font.pixelSize: 15
                        clip: true
                        enabled: !content.unlocking
                        Keys.onPressed: function(e) {
                            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { content.submitted(); e.accepted = true }
                            else if (e.key === Qt.Key_Escape) { passInput.text = ""; e.accepted = true }
                            else if (e.key === Qt.Key_U && (e.modifiers & Qt.ControlModifier)) { passInput.text = ""; e.accepted = true }
                            else if (e.key === Qt.Key_Tab)     { content.userCycle(1);  e.accepted = true }
                            else if (e.key === Qt.Key_Backtab) { content.userCycle(-1); e.accepted = true }
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            visible: passInput.text === ""
                            text: Config.t("lock.placeholder")
                            color: Qt.rgba(0.5, 0.53, 0.62, 1); font.family: Theme.fontSans; font.pixelSize: 14
                        }
                    }

                    // animated password dots — each new char pops in with a gold glow + burst ring
                    Row {
                        anchors { right: parent.right; rightMargin: 20; verticalCenter: passInput.verticalCenter }
                        spacing: 7
                        layoutDirection: Qt.LeftToRight
                        Repeater {
                            model: passInput.text.length
                            delegate: Item {
                                width: 10; height: 10
                                // soft glow halo (two faint concentric discs → smooth falloff, no FBO)
                                Rectangle {
                                    id: halo1
                                    anchors.centerIn: parent; width: 16; height: 16; radius: 8
                                    color: Theme.gold; opacity: 0
                                    Component.onCompleted: opacity = 0.16
                                    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    id: halo2
                                    anchors.centerIn: parent; width: 12; height: 12; radius: 6
                                    color: Theme.gold; opacity: 0
                                    Component.onCompleted: opacity = 0.28
                                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                }
                                // core dot — scale-pop + fade in
                                Rectangle {
                                    id: core
                                    anchors.centerIn: parent; width: 8; height: 8; radius: 4
                                    color: Theme.moonstone; scale: 0; opacity: 0
                                    Component.onCompleted: coreIn.start()
                                    ParallelAnimation {
                                        id: coreIn
                                        NumberAnimation { target: core; property: "scale";   from: 0.2; to: 1.0; duration: 300; easing.type: Easing.OutBack }
                                        NumberAnimation { target: core; property: "opacity"; from: 0.0; to: 1.0; duration: 160 }
                                    }
                                }
                                // burst ring — expands once and fades on appear
                                Rectangle {
                                    id: ring
                                    anchors.centerIn: parent; width: 8; height: 8; radius: 4
                                    color: "transparent"; border.color: Theme.gold; border.width: 1.5
                                    scale: 0.8; opacity: 0
                                    Component.onCompleted: burst.start()
                                    ParallelAnimation {
                                        id: burst
                                        NumberAnimation { target: ring; property: "scale";   from: 0.8; to: 3.0; duration: 500; easing.type: Easing.OutCubic }
                                        NumberAnimation { target: ring; property: "opacity"; from: 0.7; to: 0.0; duration: 500; easing.type: Easing.OutCubic }
                                    }
                                }
                                // evaporating mist — soft irregular wisps drift up off the dot and
                                // dissipate. Several randomized, overlapping mist-puff sprites (not
                                // circles) → reads as smoke, not dots. Animation-driver based, so it
                                // advances on the lock via the forced renders (chibi/shader).
                                Repeater {
                                    model: 4
                                    delegate: Image {
                                        required property int index
                                        source: Qt.resolvedUrl("../assets/mist-puff.png")
                                        smooth: true; asynchronous: true; cache: true
                                        width: 20; height: 26
                                        transformOrigin: Item.Center
                                        anchors.centerIn: parent
                                        // per-wisp randoms (captured once at creation)
                                        property real rRise:  20 + Math.random() * 24
                                        property real rDx:    (Math.random() - 0.5) * 22
                                        property real rScale: 0.5 + Math.random() * 0.9
                                        property real rRot:   (Math.random() - 0.5) * 130
                                        property real rDur:   1500 + Math.random() * 1600
                                        property real rDelay: Math.random() * 2200
                                        property real rPeak:  0.10 + Math.random() * 0.12
                                        property real t: 0
                                        anchors.verticalCenterOffset: -rRise * t
                                        anchors.horizontalCenterOffset: rDx * t
                                        scale: 0.35 + rScale * t
                                        rotation: rRot * t
                                        opacity: (t < 0.18 ? t / 0.18 : (1 - t) / 0.82) * rPeak
                                        SequentialAnimation on t {
                                            running: true; loops: Animation.Infinite
                                            PauseAnimation { duration: rDelay }
                                            NumberAnimation { from: 0; to: 1; duration: rDur; easing.type: Easing.InOutSine }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    visible: content.status !== ""
                    text: content.status
                    color: content.failed ? Theme.rose : Qt.rgba(0.667, 0.698, 0.784, 1)
                    font.family: Theme.fontSans; font.pixelSize: 12
                }
            }

            // avatar in a gold ring (circular via MultiEffect mask — small, single instance)
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 76; height: 76
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.gold }
                        GradientStop { position: 1.0; color: Theme.deepgold }
                    }
                }
                Image {
                    id: face
                    anchors.fill: parent; anchors.margins: 3
                    source: content.faceSource
                    fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true; cache: true
                    visible: false
                }
                Rectangle { id: faceMask; anchors.fill: parent; anchors.margins: 3; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect { anchors.fill: parent; anchors.margins: 3; source: face; maskEnabled: true; maskSource: faceMask }
            }
        }

        // ════════════════════════ HINT — bottom centre ═════════════════════════
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(12, content.height * 0.024)
            text: content.hintText
            color: Qt.rgba(0.5, 0.53, 0.62, 0.8); font.family: Theme.fontSans; font.pixelSize: 12; font.letterSpacing: 1
        }
    }

    // ── unlock flash — gold ring blooming outward from the centrepiece at PAM
    // success (the gates opening). Sibling of the stage so it stays bright while
    // everything else dissolves; rides dawnP (glow = sine window over the dawn).
    EclipseFlash {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(48, content.height * 0.09) - 300 + Math.min(content.height * 0.6, 700) / 2
        width: 600; height: 600
        rim: 560
        glow: Math.sin(content.dawnP * Math.PI)
        discP: content.dawnP
    }
}
