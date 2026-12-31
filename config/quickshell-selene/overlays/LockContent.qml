import "."
import ".."   // shell-root module — resolves the Sounds singleton from any subdir
import Quickshell
import Quickshell.Io
import QtQuick
import "../almanac-logic.js" as Almanac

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

    onVisibleChanged: if (visible) WeatherData.fetch()   // fresh whenever shown

    // ── sound visualizer feed ───────────────────────────────────────────────────
    // Run cava only while the lock is shown AND music plays (the `when:` keeps this from fighting
    // the Console's own cavaActive binding when the lock is hidden).
    Binding {
        target: LunarConsoleState; property: "cavaActive"
        value: content.visible && LunarConsoleState.mediaPlaying && Config.consoleCava
        when: content.visible
    }

    // the low notes, for the rings on the painted water
    readonly property real beat: {
        var s = LunarConsoleState.spectrum; if (!s || s.length < 8) return 0
        var sum = 0; for (var i = 0; i < 8; i++) sum += s[i]
        return sum / 8
    }
    // the moon in n days, 0 new … 0.5 full
    function dayPhase(n) { var d = new Date(); d.setDate(d.getDate() + n); d.setHours(12, 0, 0, 0); return Almanac.phaseAt(d.getTime()) }

    Component.onDestruction: LockNature.leave()
    Component.onCompleted: {
        already = Painted.same
        capsRead.running = true
        LockNature.enter()
        WeatherData.fetch()   // fetch on load (visible is already true → onVisibleChanged won't fire)
        if (!Config.animations) content.duskP = 1; else if (!Painted.closing) duskAnim.restart()
    }
    // while the night closes over the desktop, all this waits; then it comes, piece by piece
    Connections { target: Painted; function onClosingChanged() { if (!Painted.closing && content.duskP === 0) duskAnim.restart() } }

    // ── unlock dawn — on success the night brightens for a moment before it parts
    property real dawnP: 0
    // ── engage "dusk" — the mirror of dawn: clock / weather / login rise in
    // staggered when the lock surface maps (duskF curve, like the bar's wakeP)
    property real duskP: 0
    NumberAnimation { id: duskAnim; target: content; property: "duskP"; from: 0; to: 1; duration: 750; easing.type: Easing.OutCubic }
    property bool already: false      // the screensaver showed this night: its clock and slips are there
    function duskF(k) { if (already && (k === 0 || k === 1)) return 1; var t = Math.max(0, Math.min(1, (duskP - k * 0.16) / 0.55)); return 1 - Math.pow(1 - t, 3) }
    onUnlockingChanged: {
        if (unlocking) { if (Config.animations) { dawnAnim.restart(); _farewell(); Painted.part(Screen.name) } }
        else { dawnP = 0; gone = null }
    }
    // Everything in front of the lake leaves as dust. The lock lets go long before that is over, so
    // pictures of the pieces are handed on to the layer that parts above the desktop (LockFarewell).
    property var gone: null
    readonly property real stay: farewell.ready ? 0 : 1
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

        PaintedNight { id: night; anchors.fill: parent; running: content.visible; dawn: content.dawnP
                       sound: content.beat; life: life }
        LockLife { id: life; anchors.fill: parent; visible: chibiStage.byWater; running: visible && content.visible; time: night.time; k: night.fit; moon: night.moon
                   beat: night.lean ? night.heard : content.beat; music: LunarConsoleState.mediaPlaying; opacity: content.duskF(1) * (1 - content.dawnP) }
        LockSlips { id: slips; anchors.fill: parent; visible: chibiStage.byWater && there > 0; time: night.time; k: night.fit
                    property real there: WeatherData.live ? 1 : 0      // the numbers may come or grow old while one looks
                    Behavior on there { enabled: Motion.on; NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }
                    days: WeatherData.daily; phaseOf: content.dayPhase; family: nightClock.family; opacity: content.duskF(1) * content.stay * there }

        // ════════════════════════ CHIBI — centre stage ════════════════════════
        Item {
            id: chibiStage
            readonly property bool byWater: !night.own       // floats on the water, a little left of the middle
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: byWater ? -content.width * 0.03 : 0
            anchors.bottom: parent.bottom
            // where he stands is written in PaintedNight.seatY too (rings on the water)
            anchors.bottomMargin: content.height * 0.060
            width: Math.min(content.width * 0.36, 460) * 0.86
            height: Math.min(content.height * 0.6, 700) * 0.86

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

            Image {
                id: chibi
                anchors.fill: parent
                visible: chibiStage.hasChibi
                opacity: farewell.ready ? 0 : content.duskF(0.5)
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
                running: content.visible && chibiStage.frames > 1 && !Painted.hushed && night.watched
                interval: chibiStage.delayMs
                repeat: true
                onTriggered: chibiStage.idx = (chibiStage.idx + 1) % chibiStage.frames
            }
        }

        // ════════════════════════ CLOCK — bottom left ══════════════════════════
        Item {
            id: clockColumn
            width: nightClock.width; height: nightClock.height
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.max(24, content.width * 0.04)
            anchors.bottomMargin: Math.max(28, content.height * 0.055)
            // dusk: rises in first
            transform: Translate { y: 14 * (1 - content.duskF(0)) }
            opacity: content.stay * content.duskF(0)

            NightClock { id: nightClock; wide: content.width; high: content.height; running: content.visible; keys: true; days: !chibiStage.byWater }
        }

        // ════════════════════════ LOGIN — bottom right ═════════════════════════
        // The one password field: it listens and shows nothing. LockLogin draws, a blossom for every letter, only from their number.
        TextInput {
            id: passInput
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: loginArt.side + 94; bottomMargin: loginArt.up }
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

        LockLogin {
            id: loginArt
            readonly property real side: Math.max(24, content.width * 0.04)
            readonly property real up: Math.max(30, content.height * 0.058)
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: side - 14; bottomMargin: up - 22 - below }
            // dusk: rises in last
            opacity: content.duskF(2) * content.stay
            property real shake: 0
            transform: Translate { x: loginArt.shake; y: 14 * (1 - content.duskF(2)) }
            component Step: NumberAnimation { target: loginArt; property: "shake"; duration: 50 }
            SequentialAnimation { id: shakeAnim; Step { to: 7 } Step { to: -7 } Step { to: 5 } Step { to: -5 } Step { to: 0 } }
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
            color: Qt.alpha(Painted.tones[2], 0.8); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.letterSpacing: 1
        }
    }

    LockFarewell { id: farewell; anchors.fill: parent; show: content.gone }
}
