import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "."
import ".."   // shell-root module: SlowPhase

// MediaComet — what plays, in the bar: a small record with the cover, a thin ring round it that fills as the song goes on, title and
// artist beside it. Pointing at it brings ‹ ▶ › and the line to seek on; a click elsewhere opens the Console.
// Collapses to zero width when there is nothing, or no room for it.
Item {
    id: root

    // ─── public properties ──────────────────────────────────────────
    property string title: ""
    property string artist: ""
    property real progress: 0.0       // 0.0 - 1.0
    property bool playing: false
    property bool active: false       // false → collapse to 0 width
    property color ink: Theme.moonstone
    property real room: 9999          // what is free up to the next group

    signal cometClicked()

    // album art + transport via the shared media state (bar-local component)
    readonly property var _p: LunarConsoleState.player
    readonly property string artUrl: _p ? (_p.trackArtUrl || "") : ""

    height: 30
    width: active && room > 90 ? capsule.width : 0
    visible: width > 0
    clip: true
    Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }

    Item {
        id: capsule
        height: 30
        anchors.verticalCenter: parent.verticalCenter
        width: 26 + 9 + textCol.width + (hov.hovered ? ctr.width + 12 : 0) + 4
        Behavior on width { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        HoverHandler { id: hov }
        // base click — opens the Console; the transport glyphs sit on top
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cometClicked() }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9

            // ── the record, turning while it plays, and round it how far the song is ──
            Item {
                width: 26; height: 26
                anchors.verticalCenter: parent.verticalCenter
                Item {
                    anchors.centerIn: parent; width: 20; height: 20
                    SlowPhase { id: vinylSpin; calm: true; period: 9000; running: root.playing && root.active && !Motion.covered }
                    rotation: 360 * vinylSpin.p; opacity: root.playing ? 1 : 0.6
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(300) } }
                    Rectangle { anchors.fill: parent; radius: 10; color: Painted.sky[0]; antialiasing: true }
                    Repeater { model: root.artUrl === "" || art.status === Image.Error ? 3 : 0
                        Rectangle { required property int index; anchors.centerIn: parent; width: 19 - index * 4.5; height: width; radius: width / 2; color: "transparent"; border.color: Qt.alpha(root.ink, 0.30 - index * 0.06); border.width: 1; antialiasing: true } }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.artUrl
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(80, 80)
                        asynchronous: true; smooth: true; mipmap: true
                        visible: false
                    }
                    Rectangle { id: artMask; anchors.fill: art; radius: width / 2; visible: false; layer.enabled: true }
                    MultiEffect {
                        anchors.fill: art; source: art
                        maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1       // without these two the round edge is cut hard
                        visible: root.artUrl !== "" && art.status === Image.Ready
                    }
                    Rectangle { width: 4; height: 4; radius: 2; color: Painted.sky[0]; border.color: Qt.alpha(root.ink, 0.5); border.width: 0.6; anchors.centerIn: parent; antialiasing: true }   // spindle
                }
                Shape {
                    anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: Qt.alpha(root.ink, 0.22); strokeWidth: 1.2; fillColor: "transparent"
                        PathAngleArc { centerX: 13; centerY: 13; radiusX: 12; radiusY: 12; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: root.ink; strokeWidth: 1.7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 13; centerY: 13; radiusX: 12; radiusY: 12; startAngle: -90; sweepAngle: Math.max(0.5, 360 * track.shownProg) } }
                }
            }

            // ── title — artist + comet progress track ──
            Item {
                id: textCol
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                readonly property int most: Math.max(40, Math.min(Theme.cfs(290), root.room - 40 - (hov.hovered ? ctr.width + 12 : 0)))
                width: Math.min(most, Math.ceil(titleText.implicitWidth))
                TextMetrics { id: both; font: titleText.font; text: root.artist === "" ? "" : (root.title || Config.t("bar.mediaUntitled")) + "  —  " + root.artist }

                Text { textFormat: Text.PlainText
                    id: titleText
                    width: parent.width; anchors.verticalCenter: parent.verticalCenter
                    // the artist too when he fits: three letters of him say nothing
                    text: both.text !== "" && both.advanceWidth <= textCol.most - 2 ? both.text : root.title || (root.active ? Config.t("bar.mediaUntitled") : "")
                    color: root.ink; opacity: root.playing ? 1 : 0.7
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(300) } }
                    font { family: Theme.fontSans; pixelSize: Theme.textSM; weight: Font.Medium }
                    elide: Text.ElideRight
                }
                Item {
                    id: track
                    width: parent.width; height: 3; y: 25
                    opacity: seekable && (hov.hovered || seekMa.scrub) ? 1 : 0; visible: opacity > 0.01
                    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } }
                    // seek/scrub — the comet head follows the pointer while held;
                    // the actual MPRIS seek fires once on release (no seek spam)
                    readonly property bool seekable: !!root._p && root._p.canSeek && root._p.lengthSupported && root._p.length > 0      // a live stream has no end to seek towards
                    readonly property real shownProg: seekMa.scrub ? seekMa.frac : root.progress
                    readonly property real lineH: seekMa.containsMouse || seekMa.scrub ? 3 : 1.5
                    Rectangle {   // track
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: track.lineH
                        Behavior on height { enabled: Motion.on; NumberAnimation { duration: 120 } }
                        color: Qt.alpha(root.ink, 0.22)
                    }
                    Rectangle {   // traveled — comet tail brightening toward the head
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width * track.shownProg; height: track.lineH
                        Behavior on height { enabled: Motion.on; NumberAnimation { duration: 120 } }
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0;  color: Qt.alpha(root.ink, 0.10) }
                            GradientStop { position: 0.55; color: Qt.alpha(root.ink, 0.45) }
                            GradientStop { position: 1.0;  color: Qt.alpha(root.ink, 0.95) }
                        }
                    }
                    Rectangle {   // head glow
                        width: 9; height: 9; radius: 4.5
                        color: Qt.alpha(root.ink, 0.35)
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.width * track.shownProg - width / 2
                        Behavior on x { enabled: Motion.on && !seekMa.scrub; NumberAnimation { duration: Motion.pace(250); easing.type: Easing.OutCubic } }
                    }
                    Rectangle {   // comet head
                        id: cometHead
                        width: 5; height: 5; radius: 2.5
                        color: root.ink
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.width * track.shownProg - width / 2
                        Behavior on x { enabled: Motion.on && !seekMa.scrub; NumberAnimation { duration: Motion.pace(250); easing.type: Easing.OutCubic } }
                        SequentialAnimation { id: seekGlint
                            NumberAnimation { target: cometHead; property: "scale"; to: 2.0; duration: 90; easing.type: Easing.OutCubic }
                            NumberAnimation { target: cometHead; property: "scale"; to: 1.0; duration: Motion.pace(220); easing.type: Easing.OutCubic }
                        }
                    }
                    MouseArea {
                        id: seekMa
                        anchors.fill: parent; anchors.topMargin: -5; anchors.bottomMargin: -5
                        visible: track.seekable
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        property bool scrub: false      // held, and after that until the player is there too: else the light went back for a moment
                        property real frac: 0
                        readonly property real told: root.progress
                        function there() { if (scrub && !pressed && Math.abs(told - frac) < 0.02) { settle.stop(); scrub = false } }
                        onToldChanged: there()
                        Timer { id: settle; interval: 1500; onTriggered: seekMa.scrub = false }
                        function fracAt(mx) { return Math.max(0, Math.min(1, mx / track.width)) }
                        onPressed: function(e){ settle.stop(); frac = fracAt(e.x); scrub = true }
                        onPositionChanged: function(e){ if (pressed) frac = fracAt(e.x) }
                        onReleased: {
                            if (!track.seekable) { scrub = false; return }
                            root._p.position = frac * root._p.length; if (Motion.on) seekGlint.restart()
                            settle.restart(); there()
                        }
                        onCanceled: { settle.stop(); scrub = false }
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
                component TGlyph: Text { textFormat: Text.PlainText
                    id: tg
                    property int cp: 0
                    property bool en: true
                    signal hit()
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCharCode(cp)
                    font.family: "Material Symbols Outlined"; font.pixelSize: 14
                    font.variableAxes: ({ "FILL": 1, "wght": 500, "GRAD": 0, "opsz": 20 }); renderType: Text.CurveRendering
                    color: !en ? Theme.tint(Theme.mist, 0.3) : (gh.hovered ? Theme.moonstone : root.ink)
                    HoverHandler { id: gh; enabled: parent.en }
                    MouseArea { anchors.fill: parent; anchors.margins: -3; enabled: parent.en
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { if (Motion.on) tgPulse.restart(); parent.hit() } }
                    SequentialAnimation { id: tgPulse
                        NumberAnimation { target: tg; property: "scale"; to: 1.35; duration: 70; easing.type: Easing.OutCubic }
                        NumberAnimation { target: tg; property: "scale"; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                    }
                }
                TGlyph { cp: 0xe045; en: !!root._p && root._p.canGoPrevious; onHit: if (root._p) root._p.previous() }
                TGlyph { cp: root.playing ? 0xe034 : 0xe037; en: !!root._p; onHit: if (root._p) { root.playing ? root._p.pause() : root._p.play() } }
                TGlyph { cp: 0xe044; en: !!root._p && root._p.canGoNext; onHit: if (root._p) root._p.next() }
            }
        }
    }
}
