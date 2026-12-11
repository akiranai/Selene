import QtQuick
import QtQuick.Effects
import "."

// MediaComet — bar-form MPRIS indicator, seated in a gold-trimmed capsule like
// the bar's other chips. A mini rotating album-art vinyl, title — artist on one
// line, and the comet progress track underneath. Hovering reveals ‹ ▶ › inline
// transport; clicking elsewhere opens the Lunar Console (full visualizer).
// Collapses to zero width when no media is active.
Item {
    id: root

    // ─── public properties ──────────────────────────────────────────
    property string title: ""
    property string artist: ""
    property real progress: 0.0       // 0.0 - 1.0
    property bool playing: false
    property bool active: false       // false → collapse to 0 width
    property color albumColor: Theme.starlight   // sampled from album art (palette fallback)

    signal cometClicked()

    // album art + transport via the shared media state (bar-local component)
    readonly property var _p: LunarConsoleState.player
    readonly property string artUrl: _p ? (_p.trackArtUrl || "") : ""

    height: 26
    width: active ? capsule.width : 0
    visible: width > 0
    clip: true
    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    // frameless — content floats on the frosted strip; a whisper of backing only
    // fades in on hover so the transport glyphs stay readable
    Rectangle {
        id: capsule
        height: 26; radius: 13
        anchors.verticalCenter: parent.verticalCenter
        width: 10 + 18 + 8 + textCol.width + (hov.hovered ? ctr.width + 10 : 0) + 12
        color: Theme.tint(Theme.midnight, hov.hovered ? 0.5 : 0)
        border.color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, hov.hovered ? 0.35 : 0)
        border.width: 1
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        HoverHandler { id: hov }
        // base click — opens the Console; the transport glyphs sit on top
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cometClicked() }

        Row {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            // ── mini vinyl — album art in a spinning disc, album-tinted rim ──
            Item {
                width: 18; height: 18
                anchors.verticalCenter: parent.verticalCenter
                // album-tinted glow breathing behind the vinyl while playing
                Rectangle {
                    anchors.centerIn: parent
                    width: 34; height: 34; radius: 17
                    color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.16)
                    visible: root.playing
                    z: -1
                    // same gate as the vinyl spin below, and snap back to rest when it
                    // stops — otherwise the glow freezes mid-breath and pops on resume
                    onVisibleChanged: if (!visible) scale = 1.0
                    SequentialAnimation on scale {
                        running: root.playing && root.active && Motion.on; loops: Animation.Infinite
                        NumberAnimation { to: 1.18; duration: 1600; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.92; duration: 1600; easing.type: Easing.InOutSine }
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 24; height: 24; radius: 12
                    color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.20)
                    visible: root.playing
                    z: -1
                }
                RotationAnimator on rotation {
                    from: 0; to: 360; duration: 9000
                    loops: Animation.Infinite
                    running: root.playing && root.active && Motion.on
                }
                Rectangle {
                    anchors.fill: parent; radius: 9
                    color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.22)
                    border.color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.75)
                    border.width: 1
                }
                Image {
                    id: art
                    anchors.fill: parent; anchors.margins: 1.5
                    source: root.artUrl
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(36, 36)
                    asynchronous: true; smooth: true
                    visible: false
                }
                Rectangle { id: artMask; anchors.fill: art; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: art; source: art
                    maskEnabled: true; maskSource: artMask
                    visible: root.artUrl !== "" && art.status === Image.Ready
                }
                Rectangle { width: 3.5; height: 3.5; radius: 1.75; color: Theme.void_; anchors.centerIn: parent }   // spindle
            }

            // ── title — artist + comet progress track ──
            Column {
                id: textCol
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                width: Math.max(110, Math.min(180, titleText.implicitWidth))

                Text {
                    id: titleText
                    width: parent.width
                    text: [root.title || (root.active ? Config.t("bar.mediaUntitled") : ""), root.artist].filter(Boolean).join("  —  ")
                    color: Theme.moonstone
                    font { family: Theme.fontSans; pixelSize: Theme.textXS; weight: Font.Medium }
                    elide: Text.ElideRight
                }
                Item {
                    id: track
                    width: parent.width; height: 3
                    // seek/scrub — the comet head follows the pointer while held;
                    // the actual MPRIS seek fires once on release (no seek spam)
                    readonly property bool seekable: !!root._p && root._p.canSeek && root._p.length > 0
                    readonly property real shownProg: seekMa.scrub ? seekMa.frac : root.progress
                    readonly property real lineH: seekMa.containsMouse || seekMa.scrub ? 3 : 1.5
                    Rectangle {   // track
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: track.lineH
                        Behavior on height { enabled: Motion.on; NumberAnimation { duration: 120 } }
                        color: Qt.rgba(0.36, 0.55, 0.90, 0.30)
                    }
                    Rectangle {   // traveled — comet tail brightening toward the head
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width * track.shownProg; height: track.lineH
                        Behavior on height { enabled: Motion.on; NumberAnimation { duration: 120 } }
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0;  color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.10) }
                            GradientStop { position: 0.55; color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.45) }
                            GradientStop { position: 1.0;  color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.95) }
                        }
                    }
                    Rectangle {   // head glow
                        width: 9; height: 9; radius: 4.5
                        color: Qt.rgba(root.albumColor.r, root.albumColor.g, root.albumColor.b, 0.35)
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.width * track.shownProg - width / 2
                        Behavior on x { enabled: !seekMa.scrub; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    }
                    Rectangle {   // comet head
                        id: cometHead
                        width: 5; height: 5; radius: 2.5
                        color: Theme.moonstone
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.width * track.shownProg - width / 2
                        Behavior on x { enabled: !seekMa.scrub; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        SequentialAnimation { id: seekGlint
                            NumberAnimation { target: cometHead; property: "scale"; to: 2.0; duration: 90; easing.type: Easing.OutCubic }
                            NumberAnimation { target: cometHead; property: "scale"; to: 1.0; duration: 220; easing.type: Easing.OutBack }
                        }
                    }
                    MouseArea {
                        id: seekMa
                        anchors.fill: parent; anchors.topMargin: -5; anchors.bottomMargin: -5
                        visible: track.seekable
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        property bool scrub: false
                        property real frac: 0
                        function fracAt(mx) { return Math.max(0, Math.min(1, mx / track.width)) }
                        onPressed: function(e){ frac = fracAt(e.x); scrub = true }
                        onPositionChanged: function(e){ if (scrub) frac = fracAt(e.x) }
                        onReleased: {
                            scrub = false
                            if (track.seekable) { root._p.position = seekMa.frac * root._p.length; if (Motion.on) seekGlint.restart() }
                        }
                        onCanceled: scrub = false
                    }
                }
            }

            // ── hover transport — ‹ ▶ › ──
            Row {
                id: ctr
                visible: opacity > 0.01
                opacity: hov.hovered ? 1 : 0
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } }
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                component TGlyph: Text {
                    id: tg
                    property int cp: 0
                    property bool en: true
                    signal hit()
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(cp)
                    font.family: "Material Symbols Outlined"; font.pixelSize: 14
                    font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 20 })
                    color: !en ? Qt.rgba(0.75, 0.82, 1, 0.3) : (gh.hovered ? Theme.moonstone : root.albumColor)
                    HoverHandler { id: gh; enabled: parent.en }
                    MouseArea { anchors.fill: parent; anchors.margins: -3; enabled: parent.en
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { if (Motion.on) tgPulse.restart(); parent.hit() } }
                    SequentialAnimation { id: tgPulse
                        NumberAnimation { target: tg; property: "scale"; to: 1.35; duration: 70; easing.type: Easing.OutCubic }
                        NumberAnimation { target: tg; property: "scale"; to: 1.0; duration: 160; easing.type: Easing.OutBack }
                    }
                }
                TGlyph { cp: 0xe045; en: !!root._p && root._p.canGoPrevious; onHit: if (root._p) root._p.previous() }
                TGlyph { cp: root.playing ? 0xe034 : 0xe037; en: !!root._p; onHit: if (root._p) { root.playing ? root._p.pause() : root._p.play() } }
                TGlyph { cp: 0xe044; en: !!root._p && root._p.canGoNext; onHit: if (root._p) root._p.next() }
            }
        }
    }
}
