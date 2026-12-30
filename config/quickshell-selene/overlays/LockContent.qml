import "."
import ".."   // shell-root module — resolves the Sounds singleton from any subdir
import Quickshell
import Quickshell.Io
import QtQuick
import "../almanac-logic.js" as Almanac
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
    property int waiting: 0          // notifications that arrived unseen (a number only, never their text)
    property string layout: ""       // the keyboard layout that is on ("be", "us intl"), when there is more than one
    // Caps Lock, read from the keyboard's own light when a key is pressed
    property bool caps: false
    onActiveChanged: if (active) capsRead.running = true
    Timer { id: capsSoon; interval: 60; onTriggered: capsRead.running = true }
    Process {
        id: capsRead
        command: ["sh", "-c", "cat /sys/class/leds/*capslock/brightness 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: content.caps = /[1-9]/.test(text) }
    }
    function focusField() { passInput.forceActiveFocus() }
    readonly property int letters: Math.min(passInput.text.length, 99)      // drawn: more would only cover the first ones, and something may lie on the keyboard for hours
    property int sent: -1            // letters that are being checked, set by the parent: a refusal takes only these, not what was typed meanwhile
    function clearField() { passInput.text = sent < 0 ? "" : passInput.text.slice(sent); sent = -1 }
    function word() { return passInput.text.slice(Math.max(0, sent)) || passInput.text }      // for Enter: a check that hangs, and the word typed again behind the sent one
    function doShake()    { shakeAnim.restart() }

    onVisibleChanged: if (visible) WeatherData.fetch()   // refresh the top card whenever shown

    // the painted night or the own picture (off = the drifting nebula, the earlier lock screen)
    readonly property bool painted: Painted.lockScene !== "nebula"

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

    // the low notes, for the rings on the painted water
    readonly property real beat: {
        var s = LunarConsoleState.spectrum; if (!painted || !s || s.length < 8) return 0
        var sum = 0; for (var i = 0; i < 8; i++) sum += s[i]
        return sum / 8
    }
    function dayPhase(n) { var d = new Date(); d.setDate(d.getDate() + n); d.setHours(12, 0, 0, 0); return moonFrac(d) }

    // ── moon-phase helpers ── 0 new … 0.5 full
    function moonFrac(date) { return Almanac.phaseAt(date.getTime()) }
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
    Component.onDestruction: LockNature.leave()
    Component.onCompleted: {
        already = Painted.same
        capsRead.running = true
        LockNature.enter()
        content.tickClock(); WeatherData.fetch()   // fetch on load (visible is already true → onVisibleChanged won't fire)
        if (!Config.animations) content.duskP = 1; else if (!Painted.closing) duskAnim.restart()
    }
    // while the night closes over the desktop, all this waits; then it comes, piece by piece
    Connections { target: Painted; function onClosingChanged() { if (!Painted.closing && content.duskP === 0) duskAnim.restart() } }

    // ── unlock dawn — on success the sky brightens while the centrepiece and clock
    // lift away, just ahead of the whole stage fading (releaseTimer fires at 340ms).
    property real dawnP: 0
    // ── engage "dusk" — the mirror of dawn: clock / weather / login rise in
    // staggered when the lock surface maps (duskF curve, like the bar's wakeP)
    property real duskP: 0
    NumberAnimation { id: duskAnim; target: content; property: "duskP"; from: 0; to: 1; duration: 750; easing.type: Easing.OutCubic }
    property bool already: false      // the screensaver showed this night: its clock and slips are there
    function duskF(k) { if (already && (k === 0 || k === 1)) return 1; var t = Math.max(0, Math.min(1, (duskP - k * 0.16) / 0.55)); return 1 - Math.pow(1 - t, 3) }
    onUnlockingChanged: {
        if (unlocking) { if (Config.animations) { dawnAnim.restart(); if (painted) { _farewell(); Painted.part(Screen.name) } else unlockDust.burst() } }
        else { dawnP = 0; gone = null }
    }
    // painted: everything in front of the lake leaves as dust. The lock lets go long before that is over, so
    // pictures of the pieces are handed on to the layer that parts above the desktop (LockFarewell).
    property var gone: null
    readonly property real stay: painted ? (farewell.ready ? 0 : 1) : 1 - dawnP
    readonly property real lift: painted ? 0 : dawnP
    function _farewell() {
        var who = [[loginArt, 120], [slips, 180], [clockColumn, 250], [chibi, 380]], parts = [], open = 0, start = Date.now(), screen = Screen.name
        function done() { if (--open > 0) return; gone = { start: start, parts: parts }; Painted.leave(screen, gone) }
        who = who.filter(function(w) { return w[0].visible && w[0].width > 0 }); open = who.length
        who.forEach(function(w) {
            var at = w[0].mapToItem(content, 0, 0)
            var ok = w[0].grabToImage(function(r) { parts.push({ url: r.url, keep: r, x: at.x, y: at.y, w: w[0].width, h: w[0].height, wait: w[1], whole: w[0] === chibi }); done() })
            if (!ok) done()
        })
    }
    NumberAnimation { id: dawnAnim; target: content; property: "dawnP"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }

    Item {
        id: stage
        anchors.fill: parent
        opacity: content.unlocking && !content.painted ? 0 : 1
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        // ── blurred dark desktop base (the deep-void wallpaper, dimmed) ─────────
        Rectangle { anchors.fill: parent; color: Theme.void_; visible: !content.painted }
        Image {
            anchors.fill: parent
            visible: !content.painted
            source: content.painted ? "" : Qt.resolvedUrl("../assets/wallpaper-deep-void.png")
            fillMode: Image.PreserveAspectCrop
            // half-res decode (sits dimmed at 0.5 under a veil — invisible difference)
            // and no cache: the ~20MB full-res pixmap used to outlive the lock session
            sourceSize.width: 1920
            smooth: true; asynchronous: true; cache: false
            opacity: 0.5
        }
        Rectangle {   // brightness veil — darker backdrop setting → heavier veil
            visible: !content.painted
            anchors.fill: parent
            color: Theme.void_
            opacity: Math.max(0.0, Math.min(0.82, 1.05 - content.bright * 0.6))
        }

        // ── drifting nebula + procedural twinkle + shooting stars ───────────────
        // (only built when it shows: hidden, it still loaded its picture and moved it at every frame)
        Loader { anchors.fill: parent; active: !content.painted; sourceComponent: SpaceBackdrop {
            skyKind: "lock"            // dedicated lock/screensaver sky (falls back to the surfaces sky)
            tintPrimary: Theme.astral
            tintAccent: Theme.crystal
            // the lock lives at its own hour of the night (midnight, the crown, no meteors) and
            // barely moves: a held breath
            hour: SkyHours.hour("lock")
            driftScale: night.watched ? 1 / 3 : 0
            // dawn: the nebula flares brighter as the lock releases
            opacity: 0.85 * content.bright * (1 + 0.6 * content.dawnP)
        } }

        // intensified twinkling starfield over the nebula
        Repeater {
            model: content.painted ? 0 : 120
            Rectangle {
                width: Math.random() < 0.18 ? 2.8 : 1.4; height: width; radius: width / 2
                color: Math.random() < 0.12 ? Theme.gold : Theme.starlight
                x: Math.random() * content.width
                y: Math.random() * content.height * 0.9
                SequentialAnimation on opacity {
                    loops: Animation.Infinite; running: content.visible && night.watched
                    NumberAnimation { to: 0.15; duration: 1200 + Math.random() * 2200 }
                    NumberAnimation { to: 0.95; duration: 1200 + Math.random() * 2200 }
                }
            }
        }

        // (shooting stars come from the CosmicBackdrop shader in SpaceBackdrop — the nebula's
        // own procedural meteors; no hand-rolled QML comets here.)

        PaintedNight { id: night; anchors.fill: parent; visible: content.painted; running: content.visible && content.painted; dawn: content.dawnP
                       sound: content.beat; life: life }
        LockLife { id: life; anchors.fill: parent; visible: chibiStage.byWater; running: visible && content.visible; time: night.time; k: night.fit; moon: night.moon
                   beat: night.lean ? night.heard : content.beat; music: LunarConsoleState.mediaPlaying; opacity: content.duskF(1) * (1 - content.dawnP) }
        LockSlips { id: slips; anchors.fill: parent; visible: chibiStage.byWater && there > 0; time: night.time; k: night.fit
                    property real there: WeatherData.live ? 1 : 0      // the numbers may come or grow old while one looks
                    Behavior on there { enabled: Motion.on; NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }
                    days: WeatherData.daily; phaseOf: content.dayPhase; family: nightClock.family; opacity: content.duskF(1) * content.stay * there }

        // soft top/bottom vignette
        Rectangle {
            visible: !content.painted
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.tint(Theme.void_, 0.42) }
                GradientStop { position: 0.28; color: "transparent" }
                GradientStop { position: 0.74; color: "transparent" }
                GradientStop { position: 1.0; color: Theme.tint(Theme.void_, 0.5) }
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
            visible: LunarConsoleState.mediaActive && !content.painted
            opacity: visible ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

            readonly property int bars: LunarConsoleState.cavaBands
            readonly property real baseY: height * 0.62    // bars rise above; reflection below
            readonly property real maxBar: height * 0.52

            Repeater {
                model: content.painted ? 0 : equalizer.bars
                delegate: Item {
                    id: cell
                    required property int index
                    readonly property real amp: (LunarConsoleState.spectrum && index < LunarConsoleState.spectrum.length)
                                                ? LunarConsoleState.spectrum[index] : 0
                    width: equalizer.width / equalizer.bars
                    height: equalizer.height
                    x: index * width
                    property real bh: 2 + amp * equalizer.maxBar
                    Behavior on bh { enabled: Motion.on; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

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
            visible: !content.painted
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.max(20, content.height * 0.042)
            // dusk: drifts down into place second
            opacity: content.duskF(1) * content.stay
            transform: Translate { y: -10 * (1 - content.duskF(1)) }
            radius: 22
            color: Qt.rgba(1, 1, 1, 0.09)
            border.color: Theme.tint(Theme.mist, 0.3); border.width: 1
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
                        size: 24; glow: false; autoPhase: true }
                    Text { textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        visible: WeatherData.live
                        text: Math.round(WeatherData.temp) + "°" + (Config.weatherUnit === "fahrenheit" ? "F" : "C")
                        color: Theme.moonstone; font.family: Theme.fontSans
                        font.pixelSize: Theme.cfs(26); font.weight: Font.DemiBold
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: WeatherData.live
                        text: "·"; color: Qt.rgba(0.62, 0.66, 0.76, 1); font.pixelSize: 22
                    }
                    Text { textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        text: content.moonName(new Date())
                        color: Qt.rgba(0.78, 0.81, 0.89, 1); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(20)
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
                            Text { textFormat: Text.PlainText
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: (fday.index === 0 ? Config.t("lock.today") : (fday.d ? fday.d.dow : "")).toUpperCase()
                                color: Qt.rgba(0.62, 0.66, 0.76, 1); font.family: Theme.fontSans
                                font.pixelSize: Theme.cfs(12); font.weight: Font.DemiBold; font.letterSpacing: 1
                            }
                            MoonWidget {
                                anchors.horizontalCenter: parent.horizontalCenter
                                size: 18; glow: false
                                autoPhase: false; phase: content.moonFrac(fday.dayDate)
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                textFormat: Text.RichText
                                text: "<b><font color='#eef1f8'>" + (fday.d ? fday.d.high : "") + "°</font></b> "
                                      + "<font color='#aab2c8'>" + (fday.d ? fday.d.low : "") + "°</font>"
                                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(15)
                            }
                        }
                    }
                }
            }
        }

        // ════════════════════════ MUSIC — now playing (below weather) ══════════
        Rectangle {
            id: musicBar
            visible: opacity > 0.01 && !content.painted
            opacity: LunarConsoleState.mediaActive ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 300 } }
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: weatherCard.bottom
            anchors.topMargin: 14
            radius: 22
            color: Qt.rgba(1, 1, 1, 0.09)
            border.color: Theme.tint(Theme.mist, 0.3); border.width: 1
            height: 50
            width: mrow.implicitWidth + 38

            Row {
                id: mrow
                anchors.centerIn: parent
                spacing: 14

                Text { textFormat: Text.PlainText;   // previous
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(0xe045)
                    font.family: "Material Symbols Rounded"; font.pixelSize: 22
                    font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                    readonly property bool en: !!LunarConsoleState.player && LunarConsoleState.player.canGoPrevious
                    color: en ? (ph.hovered ? Theme.moonstone : Theme.gold) : Theme.tint(Theme.mist, 0.3)
                    HoverHandler { id: ph; enabled: parent.en }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: parent.en
                        cursorShape: Qt.PointingHandCursor; onClicked: if (LunarConsoleState.player) LunarConsoleState.player.previous() }
                }
                Text { textFormat: Text.PlainText;   // play / pause
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(LunarConsoleState.mediaPlaying ? 0xe034 : 0xe037)
                    font.family: "Material Symbols Rounded"; font.pixelSize: 26
                    font.variableAxes: ({ "FILL": 1, "wght": 600, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                    color: pph.hovered ? Theme.moonstone : Theme.gold
                    HoverHandler { id: pph }
                    MouseArea { anchors.fill: parent; anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { var p = LunarConsoleState.player; if (p) LunarConsoleState.mediaPlaying ? p.pause() : p.play() } }
                }
                Text { textFormat: Text.PlainText;   // next
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(0xe044)
                    font.family: "Material Symbols Rounded"; font.pixelSize: 22
                    font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering
                    readonly property bool en: !!LunarConsoleState.player && LunarConsoleState.player.canGoNext
                    color: en ? (nh.hovered ? Theme.moonstone : Theme.gold) : Theme.tint(Theme.mist, 0.3)
                    HoverHandler { id: nh; enabled: parent.en }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: parent.en
                        cursorShape: Qt.PointingHandCursor; onClicked: if (LunarConsoleState.player) LunarConsoleState.player.next() }
                }
                Text { textFormat: Text.PlainText;   // title — artist
                    anchors.verticalCenter: parent.verticalCenter
                    text: [LunarConsoleState.mediaTitle, LunarConsoleState.mediaArtist].filter(Boolean).join("  —  ")
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(15); font.weight: Font.Medium
                    width: Math.min(implicitWidth, 420); elide: Text.ElideRight
                }
            }
        }

        // ════════════════════════ CHIBI — centre stage ════════════════════════
        Item {
            id: chibiStage
            readonly property bool byWater: content.painted && !night.own       // floats on the water, a little left of the middle
            readonly property real size: content.painted ? 0.86 : 1
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: byWater ? -content.width * 0.03 : 0
            anchors.bottom: parent.bottom
            // where he stands is written in PaintedNight.seatY too (rings on the water)
            anchors.bottomMargin: content.painted ? content.height * 0.060 : Math.max(48, content.height * 0.09)
            width: Math.min(content.width * 0.36, 460) * size
            height: Math.min(content.height * 0.6, 700) * size
            // dawn: the centrepiece lifts and dissolves upward as the lock releases
            transform: Translate { y: -44 * content.lift }
            opacity: content.painted ? 1 : 1 - content.dawnP
            // unlock flourish — stardust bursts from the centrepiece as it ascends
            Stardust { id: unlockDust; anchors.centerIn: parent; tint: Theme.gold; count: 12; travel: 64; life: 330; sparkSize: 13; z: 5 }

            // AnimatedImage/QMovie does NOT repaint its frame on a WlSessionLock surface (even
            // though shader animations do), so we pre-explode the GIF to PNG frames once and
            // cycle a plain Image.source — the standard texture path that renders everywhere.
            property int frames: 0
            readonly property real foot: 0.10     // empty share under the picture
            property int idx: 0
            property int delayMs: 40
            property string extractedFor: ""
            readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-lockchibi"
            readonly property bool hasChibi: Config.lockChibi !== "" && frames > 0
            function picture(n) { var s = "" + n; while (s.length < 4) s = "0" + s; return "file://" + dir + "/f-" + s + ".png" }
            function ensureFrames() {
                if (Config.lockChibi === "") { frames = 0; return }
                if (extractedFor === Config.lockChibi && frames > 0) return
                chibiExtract.running = false; chibiExtract.running = true
            }
            Component.onCompleted: {
                var s = LockNature.sleeper
                if (s.of === Config.lockChibi && s.frames > 0) { frames = s.frames; delayMs = s.delay }      // at once; the script below only looks again
                ensureFrames()
            }
            Connections { target: Config; function onLockChibiChanged() { chibiStage.frames = 0; chibiStage.ensureFrames() } }

            Process {
                id: chibiExtract
                command: ["bash", Quickshell.shellPath("scripts/lock-chibi-frames.sh"), Config.lockChibi]
                property string buf: ""
                stdout: SplitParser { onRead: function(l) { chibiExtract.buf += l + " " } }
                onExited: {
                    LockNature.count(Config.lockChibi, chibiExtract.buf)
                    var s = LockNature.sleeper
                    if (chibiStage.idx >= s.frames) chibiStage.idx = 0
                    chibiStage.frames = s.frames
                    chibiStage.delayMs = s.delay
                    chibiStage.extractedFor = Config.lockChibi
                    chibiExtract.buf = ""
                }
            }

            // soft accent glow pooled under the centrepiece (plain gradient — no blur FBO)
            Rectangle {
                visible: !content.painted && chibiStage.hasChibi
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
                opacity: farewell.ready ? 0 : content.painted ? content.duskF(0.5) : 1
                source: chibiStage.frames > 0 ? chibiStage.picture(chibiStage.idx) : ""
                fillMode: Image.PreserveAspectFit
                cache: true; smooth: true; mipmap: true
            }
            // a picture that was shown stays loaded while the lock is there, else each one is read from its file again, thirty times a second
            // (60 MB of pictures at most; with another fillMode Qt would take it for another picture)
            Repeater {
                model: chibiStage.frames * chibi.implicitWidth * chibi.implicitHeight < 15e6 ? chibiStage.frames : 0
                Image {
                    required property int index
                    readonly property bool now: index === chibiStage.idx && chibiStage.extractedFor !== ""
                    onNowChanged: if (now) source = chibiStage.picture(index)
                    visible: false; fillMode: chibi.fillMode
                }
            }
            ShaderEffect {
                visible: chibiStage.byWater && chibiStage.hasChibi
                width: chibi.paintedWidth; height: chibi.paintedHeight * 0.8; z: -1
                x: (parent.width - width) / 2; y: (parent.height + chibi.paintedHeight) / 2 - chibi.paintedHeight * chibiStage.foot
                fragmentShader: Qt.resolvedUrl("../shaders/sleeper-mirror.frag.qsb")
                property var source: chibi
                property real time: night.time
                property real strength: 0.55 * (1 - content.dawnP) * content.duskF(0.5)
                property color water: Painted.sky[1]
            }
            Timer {   // advance frames (event-loop timer → dirties Image.source → repaints on the lock)
                running: content.visible && chibiStage.frames > 1 && !(content.painted && Painted.hushed) && night.watched
                interval: chibiStage.delayMs
                repeat: true
                onTriggered: chibiStage.idx = (chibiStage.idx + 1) % chibiStage.frames
            }
            MoonWidget {   // fallback centrepiece only when no chibi is configured; the painted night has its own moon
                anchors.centerIn: parent
                visible: Config.lockChibi === "" && !content.painted
                size: Math.min(parent.width, parent.height * 0.5, 240)
            }
        }

        // ════════════════════════ CLOCK — bottom left ══════════════════════════
        Item {
            id: clockColumn
            width: (content.painted ? nightClock : plainClock).width; height: (content.painted ? nightClock : plainClock).height
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.max(24, content.width * 0.04)
            anchors.bottomMargin: Math.max(28, content.height * 0.055)
            // dusk: rises in first · dawn: lifts away gently with the centrepiece
            transform: Translate { y: -26 * content.lift + 14 * (1 - content.duskF(0)) }
            opacity: content.stay * content.duskF(0)

            NightClock { id: nightClock; visible: content.painted; wide: content.width; high: content.height; running: content.visible && content.painted; keys: true; days: !chibiStage.byWater }
            Column {
                id: plainClock
                visible: !content.painted
                spacing: Math.max(6, content.height * 0.012)
                Row {
                    readonly property int clockPx: Math.round(Math.min(content.width * 0.115, 200))
                    component Big: NightClock.Digits { calm: content.visible; color: "#ffffff"; font.family: Theme.fontMono; font.pixelSize: parent.clockPx; style: Text.Raised; styleColor: Qt.rgba(0.59, 0.67, 1.0, 0.18) }
                    Big { want: content.hh }
                    Text { text: ":"; color: "#ffffff"; opacity: 0.55; font.family: Theme.fontMono; font.pixelSize: parent.clockPx; font.weight: Font.Light }
                    Big { want: content.mm }
                }
                Text { textFormat: Text.PlainText
                    text: content.dateStr
                    color: Qt.rgba(0.667, 0.698, 0.784, 1); font.family: Theme.fontSans
                    font.pixelSize: Math.round(Math.min(content.width * 0.017, 30)); font.letterSpacing: 1
                }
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
            visible: !content.painted
            opacity: content.duskF(2) * content.stay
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

                Text { textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: content.userName
                    color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(22); font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.right: parent.right
                    width: 200; height: 34; color: "transparent"
                    Rectangle {
                        id: passLine
                        anchors.bottom: parent.bottom; width: parent.width; height: 1.5
                        color: content.failed ? Theme.rose
                             : passInput.activeFocus ? Theme.gold : Theme.tint(Theme.mist, 0.28)
                        Behavior on color { enabled: Motion.on; ColorAnimation { duration: 200 } }
                        // rose pulse riding the shake on a failed attempt
                        Connections { target: content; function onFailedChanged() { if (content.failed && Motion.on) failPulse.restart() } }
                        SequentialAnimation { id: failPulse
                            NumberAnimation { target: passLine; property: "height"; to: 3; duration: 90; easing.type: Easing.OutCubic }
                            NumberAnimation { target: passLine; property: "height"; to: 1.5; duration: 260; easing.type: Easing.OutCubic }
                        }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 2; bottom: parent.bottom; bottomMargin: 7 }
                        text: "↵"; color: passInput.activeFocus ? Theme.gold : Qt.rgba(0.5, 0.53, 0.62, 1); font.pixelSize: Theme.textMD
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 7 }
                        visible: passInput.text === ""
                        text: Config.t("lock.placeholder")
                        color: Qt.rgba(0.5, 0.53, 0.62, 1); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14)
                    }

                    // messages hang below the line and take no room: the login block must not move when one comes or
                    // goes (it jumped at "Checking…"). Inside the field, because a Column hides children without height.
                    Column {
                        anchors { right: parent.right; top: parent.bottom; topMargin: 8 }
                        spacing: 4
                        Text {
                            anchors.right: parent.right
                            visible: content.caps
                            text: Config.t("lock.caps")
                            color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                        }
                        Text { textFormat: Text.PlainText
                            anchors.right: parent.right
                            visible: content.status !== ""
                            text: content.status
                            color: content.failed ? Theme.rose : Qt.rgba(0.667, 0.698, 0.784, 1)
                            font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                        }
                    }

                    // animated password dots — each new char pops in with a gold glow + burst ring
                    Row {
                        id: dotRow
                        anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 12 }
                        spacing: 7
                        layoutDirection: Qt.LeftToRight
                        // a list, not a number: with a number every letter rebuilt all the dots, and they all blinked
                        ListModel { id: dotList }
                        Connections { target: content; function onLettersChanged() { dotRow.sync() } }
                        Component.onCompleted: sync()
                        function sync() {
                            const n = content.letters, grew = n - dotList.count
                            while (dotList.count > n) dotList.remove(dotList.count - 1)
                            while (dotList.count < n) dotList.append({})
                            if (grew !== 0 && n > 0 && Motion.on) { glide.x += grew * 17; glideBack.restart() } else glide.x = 0
                        }
                        // the row is held at its right end: the earlier dots glide aside instead of jumping
                        transform: Translate { id: glide }
                        NumberAnimation { id: glideBack; target: glide; property: "x"; to: 0; duration: 140; easing.type: Easing.OutCubic }
                        Repeater {
                            model: content.painted ? null : dotList
                            delegate: Item {
                                width: 10; height: 10
                                // soft glow halo (two faint concentric discs → smooth falloff, no FBO)
                                Rectangle {
                                    id: halo1
                                    anchors.centerIn: parent; width: 16; height: 16; radius: 8
                                    color: Theme.gold; opacity: 0
                                    Component.onCompleted: opacity = 0.16
                                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    id: halo2
                                    anchors.centerIn: parent; width: 12; height: 12; radius: 6
                                    color: Theme.gold; opacity: 0
                                    Component.onCompleted: opacity = 0.28
                                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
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
                    source: content.painted ? "" : content.faceSource
                    fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true; cache: true
                    visible: false
                }
                Rectangle { id: faceMask; anchors.fill: parent; anchors.margins: 3; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect { anchors.fill: parent; anchors.margins: 3; source: face; maskEnabled: true; maskSource: faceMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                Text { textFormat: Text.PlainText      // hangs below, takes no room
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 8 }
                    width: 100; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: content.layout.toUpperCase().replace(" ", "\n")
                    color: Qt.rgba(0.667, 0.698, 0.784, 1); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.letterSpacing: 2
                }
            }
        }

        // The one password field, the same behind every look: it listens and shows nothing. The nebula look draws
        // dots, the painted one blossoms, both only from the number of letters.
        TextInput {
            id: passInput
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: loginRow.anchors.rightMargin + 94; bottomMargin: loginRow.anchors.bottomMargin }
            width: 200; height: 34
            echoMode: TextInput.Password
            color: "transparent"; selectionColor: "transparent"; selectedTextColor: "transparent"
            cursorDelegate: Item {}      // no text cursor (cursorVisible comes back on with the focus)
            clip: true
            maximumLength: 512           // PAM takes no more
            enabled: !content.unlocking
            onTextChanged: if (content.sent > text.length) content.sent = 0      // a sent letter erased: the word is being put right, all that stands there is the new one
            Keys.onPressed: function(e) {
                capsSoon.restart()
                // sent letters marked (Ctrl+A) or the cursor among them: the next key would mix old and new ones
                if (content.sent > 0 && passInput.selectionStart < content.sent) { passInput.text = passInput.text.slice(content.sent); content.sent = 0 }
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { content.submitted(); e.accepted = true }
                else if (e.key === Qt.Key_Escape) { passInput.text = ""; e.accepted = true }
                else if (e.key === Qt.Key_U && (e.modifiers & Qt.ControlModifier)) { passInput.text = ""; e.accepted = true }
                else if (e.key === Qt.Key_Tab)     { content.userCycle(1);  e.accepted = true }
                else if (e.key === Qt.Key_Backtab) { content.userCycle(-1); e.accepted = true }
            }
        }

        // the painted login corner: it draws, the hidden field above listens
        LockLogin {
            id: loginArt
            visible: content.painted
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: loginRow.anchors.rightMargin - 14; bottomMargin: loginRow.anchors.bottomMargin - 22 - below }
            opacity: content.duskF(2) * content.stay
            transform: Translate { x: shakeT.x; y: 14 * (1 - content.duskF(2)) }
            lean: night.lean; beat: night.lean ? night.time : 0; awake: night.watched
            letters: content.letters; name: content.userName; faceSource: content.faceSource
            status: content.status; failed: content.failed; caps: content.caps; layout: content.layout
        }

        // ════════════════════════ HINT — bottom centre ═════════════════════════
        LockLogin.Words {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            full: content.duskF(2) * (1 - content.dawnP)
            anchors.bottomMargin: Math.max(12, content.height * 0.024)
            want: (content.waiting > 0 ? "✦ " + (content.waiting === 1 ? Config.t("lock.waitingOne") : Config.t("lock.waiting").replace("%1", content.waiting)) + "   ·   " : "") + content.hintText
            color: content.painted ? Qt.alpha(Painted.tones[2], 0.8) : Qt.rgba(0.5, 0.53, 0.62, 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.letterSpacing: 1
        }
    }

    // ── unlock flash — gold ring blooming outward from the centrepiece at PAM
    // success (the gates opening). Sibling of the stage so it stays bright while
    // everything else dissolves; rides dawnP (glow = sine window over the dawn).
    LockFarewell { id: farewell; anchors.fill: parent; show: content.gone }
    EclipseFlash {
        visible: !content.painted
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(48, content.height * 0.09) - 300 + Math.min(content.height * 0.6, 700) / 2
        width: 600; height: 600
        rim: 560
        glow: Math.sin(content.dawnP * Math.PI)
        discP: content.dawnP
    }
}
