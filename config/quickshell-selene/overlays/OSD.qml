import "."
import ".."   // shell-root module — resolves PanelDecor / Motion from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Shapes

// OSD (§4.10) — bottom-centre on-screen display. Variants: volume, brightness, mute,
// mic-mute, media (track / play-state change). Label + sub-line + 10-notch phase bar.
// Suppressed while a modal is open (incl. the Console) or a window is fullscreen.
PanelWindow {
    id: root
    color: "transparent"
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 120
    exclusiveZone: 0
    mask: Region {}                 // click-through — the OSD is informational, never blocks input
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "selene:osd"

    IpcHandler { target: "osd"; function showBrightness(pct: int): void { root.showBrightness(pct) } }

    // variant: 0 none · 1 volume · 2 brightness · 3 mute · 4 mic-mute · 5 media
    property int  osdType: 0
    property real displayPct: 0
    readonly property bool muted:    (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio)     ? Pipewire.defaultAudioSink.audio.muted   : false
    readonly property bool micMuted: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) ? Pipewire.defaultAudioSource.audio.muted : false

    PwObjectTracker {
        objects: {
            var o = []
            if (Pipewire.defaultAudioSink) o.push(Pipewire.defaultAudioSink)
            if (Pipewire.defaultAudioSource) o.push(Pipewire.defaultAudioSource)
            return o
        }
    }

    function suppressed() {
        if (ModalState.active !== "") return true
        var a = ToplevelManager.activeToplevel
        return a !== null && a.fullscreen === true
    }

    Connections {
        target: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio ? Pipewire.defaultAudioSink.audio : null
        // tick BEFORE showVolume — the OSD is suppressed while a modal is open, but the
        // blip should still play when adjusting from the console arcs / bar flyout
        function onVolumeChanged() { Sounds.tick(); root.showVolume(Math.round(Pipewire.defaultAudioSink.audio.volume * 100)) }
        function onMutedChanged()  { root.show(3) }
    }
    Connections {
        target: Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio ? Pipewire.defaultAudioSource.audio : null
        function onMutedChanged() { root.show(4) }
    }
    // media-change OSD — track switch or play/pause toggle. suppressed() already gates this when a
    // modal is open (incl. the Console itself, ModalState.active === "console"), so no double-OSD.
    Connections {
        target: LunarConsoleState
        function onMediaTitleChanged()   { if (LunarConsoleState.mediaTitle !== "") root.show(5) }
        function onMediaPlayingChanged() { if (LunarConsoleState.mediaTitle !== "") root.show(5) }
    }

    function showVolume(pct)     { displayPct = Math.max(0, Math.min(100, pct)); show(1) }
    function showBrightness(pct) { displayPct = Math.max(0, Math.min(100, pct)); show(2) }
    function show(t) {
        if (suppressed()) return
        osdType = t
        hideAnim.stop()
        if (reveal < 1) {
            revealIn.restart()
            if (Motion.on) { sweepIn = 0; sweepInAnim.restart() } else sweepIn = 1
        }
        dismissTimer.restart()
    }
    property real sweepIn: 1
    NumberAnimation { id: sweepInAnim; target: root; property: "sweepIn"; to: 1; duration: 340; easing.type: Easing.OutCubic }
    // enter: rise from the bottom with a soft overshoot · exit: sink and fade
    // (previously `visible` flipped before the opacity Behavior could play —
    // the popup just vanished)
    property real reveal: 0
    NumberAnimation { id: revealIn; target: root; property: "reveal"; to: 1; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
    SequentialAnimation {
        id: hideAnim
        NumberAnimation { target: root; property: "reveal"; to: 0; duration: 280; easing.type: Easing.InCubic }
        ScriptAction { script: root.osdType = 0 }
    }
    Timer { id: dismissTimer; interval: 1400; onTriggered: hideAnim.restart() }
    // a modal opening must kill BOTH animations — a mid-flight revealIn would
    // otherwise keep rising and put the OSD on top of the fresh modal
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "") { revealIn.stop(); hideAnim.stop(); dismissTimer.stop(); root.reveal = 0; root.osdType = 0 } } }

    // per-variant accent / glyph / has-bar
    readonly property color accent: osdType === 2 ? Theme.gold
        : osdType === 3 ? Theme.rose
        : osdType === 4 ? Theme.magenta
        : osdType === 5 ? Theme.crystal
        : Theme.cyan
    readonly property bool hasBar: osdType === 1 || osdType === 2
    function glyphChar() {
        var cp = osdType === 2 ? 0xe1ac : osdType === 3 ? 0xe04f : osdType === 4 ? 0xe02b   // e04f = volume_off (crossed)
            : osdType === 5 ? (LunarConsoleState.mediaPlaying ? 0xe037 : 0xe034)   // play_arrow / pause
            : 0xe050
        return String.fromCharCode(cp)
    }
    function titleText() {
        if (osdType === 1) return Config.t("osd.titleVolume")
        if (osdType === 2) return Config.t("osd.titleBrightness")
        if (osdType === 3) return muted ? Config.t("osd.titleMuted") : Config.t("osd.titleUnmuted")
        if (osdType === 4) return micMuted ? Config.t("osd.titleMicMuted") : Config.t("osd.titleMicUnmuted")
        if (osdType === 5) return LunarConsoleState.mediaTitle || Config.t("osd.titleMedia")
        return ""
    }
    function subText() {
        var sink = Pipewire.defaultAudioSink
        if (osdType === 1) return sink ? (Config.t("osd.subOutput") + (sink.description || sink.nickname || sink.name || "")) : ""
        if (osdType === 2) return Config.t("osd.subBrightness")
        if (osdType === 3) return muted ? Config.t("osd.subAllMuted") : Config.t("osd.subOutputRestored")
        if (osdType === 4) return micMuted ? Config.t("osd.subInputDisabled") : Config.t("osd.subInputActive")
        if (osdType === 5) return LunarConsoleState.mediaArtist || (LunarConsoleState.mediaPlaying ? Config.t("osd.subPlaying") : Config.t("osd.subPaused"))
        return ""
    }

    // ── pill — gold-cornered capsule; the medallion IS the gauge (a ring fills
    // around it, same arc language as the slider flyouts) ───────────────────
    Item {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        width: 340
        height: 68
        visible: root.osdType !== 0
        opacity: root.reveal
        scale: 0.92 + 0.08 * root.reveal
        transform: Translate { y: (1 - root.reveal) * 22 }

        Rectangle {
            anchors.fill: parent; radius: 16
            color: Theme.tint(Theme.midnight, 0.92)
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.55); border.width: 1
        }
        PanelDecor { anchors.fill: parent; cornerSize: 18; inset: 2; z: 4 }   // decor pack accents

        // medallion ø44 with a progress ring riding its rim
        Item {
            id: med
            x: 14; anchors.verticalCenter: parent.verticalCenter
            width: 52; height: 52
            // breathing bloom behind the medallion — stronger when something is muted
            GlowBloom {
                active: root.osdType !== 0
                tint: root.accent
                pad: 8
                boost: (root.osdType === 3 && root.muted) || (root.osdType === 4 && root.micMuted) ? 1.0 : 0.55
            }
            Rectangle {
                anchors.centerIn: parent
                width: 42; height: 42; radius: 21
                color: Theme.indigo
                border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45); border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: root.glyphChar()
                    font.family: "Material Symbols Outlined"; font.pixelSize: 21
                    font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
                    color: root.accent
                }
            }
            // base gauge ring baked with a soft inner bloom (build-ui-assets.py)
            Image {
                anchors.fill: parent
                visible: root.hasBar
                source: Config.assetUrl("ui/osd-ring.png")
                sourceSize: Qt.size(104, 104)
                smooth: true; asynchronous: true
            }
            Shape {
                anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
                visible: root.hasBar
                ShapePath {
                    strokeColor: root.accent; strokeWidth: 3
                    fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 26; centerY: 26; radiusX: 24; radiusY: 24; startAngle: -90
                        // sweepIn makes the ring DRAW to its value on a fresh reveal
                        // (it used to appear pre-filled); taps while visible just spring
                        sweepAngle: 360 * root.displayPct / 100 * root.sweepIn
                        Behavior on sweepAngle { SpringAnimation { spring: 3.5; damping: 0.3; epsilon: 0.4 } }
                    }
                }
            }
        }

        Item {
            anchors { left: med.right; leftMargin: 12; right: parent.right; rightMargin: 18; top: parent.top; bottom: parent.bottom }

            Text {
                id: lbl
                anchors.left: parent.left
                anchors.bottom: parent.verticalCenter; anchors.bottomMargin: 0
                text: root.titleText()
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Bold
                width: parent.width - (root.hasBar ? 64 : 8); elide: Text.ElideRight
            }
            Text {
                anchors.left: parent.left; anchors.top: parent.verticalCenter; anchors.topMargin: 2
                text: root.subText()
                color: Theme.tint(Theme.cyan, 0.78); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                width: parent.width - (root.hasBar ? 64 : 8); elide: Text.ElideRight
            }
            Text {
                id: pctLabel
                visible: root.hasBar
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.displayPct) + "%"
                color: root.accent; font.family: Theme.fontMono; font.pixelSize: 19; font.weight: Font.Bold
                // micro-pulse so repeated key presses feel tactile
                onTextChanged: if (Motion.on && root.reveal > 0.5) pctPulse.restart()
                SequentialAnimation { id: pctPulse
                    NumberAnimation { target: pctLabel; property: "scale"; to: 1.12; duration: 60; easing.type: Easing.OutCubic }
                    NumberAnimation { target: pctLabel; property: "scale"; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
