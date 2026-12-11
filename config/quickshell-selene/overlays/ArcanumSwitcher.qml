import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Arcanum switcher (§4.5) — Alt/Super+Tab card cycle. Focused window = large gold-framed
// arcanum card; neighbours = crystal shards. MRU-ordered, cycle dots + title + footer.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1   // cover the bar strip too — the scrim must reach the top edge

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:switcher"

    property var wins: []
    property int selected: 0

    // ── MRU tracking ──────────────────────────────────────────────────────
    // The Wayland Toplevel API has no lastFocused, so we maintain our own most-
    // recently-used order: the active toplevel is moved to the front on focus.
    property var mru: []
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            var a = ToplevelManager.activeToplevel
            if (!a) return
            var m = root.mru.filter(function(w){ return w !== a })
            m.unshift(a)
            root.mru = m
        }
    }
    function mruOrdered() {
        var live = ToplevelManager.toplevels.values
        var ordered = root.mru.filter(function(w){ return live.indexOf(w) !== -1 })   // drop closed
        for (var i = 0; i < live.length; i++) if (ordered.indexOf(live[i]) === -1) ordered.push(live[i])
        root.mru = ordered
        return ordered
    }

    function sigilFor(appId) {
        // FNV-1a hash → sigil-01..06
        var h = 0x811c9dc5
        for (var i = 0; i < appId.length; i++) { h ^= appId.charCodeAt(i); h = (h * 0x01000193) >>> 0 }
        return "sigil-0" + ((h % 6) + 1) + ".svg"
    }

    property var hyprMap: ({})
    function refresh() {
        wins = mruOrdered().slice()
        // bridge each Wayland toplevel to its Hyprland handle once per open
        // (workspace badge + urgent tint); identity match via .wayland
        var map = {}
        var hts = Hyprland.toplevels ? Hyprland.toplevels.values : []
        for (var i = 0; i < wins.length; i++)
            for (var j = 0; j < hts.length; j++)
                if (hts[j].wayland === wins[i]) { map[i] = hts[j]; break }
        hyprMap = map
    }
    // shared phase clock for the card-life shader (traveling rim light + haze).
    // 0 → 200π: the head angle and the sin/cos smoke drift wrap near-seamlessly
    // at the loop point (phase advanced here, used directly in the shader).
    property real cardTime: 0
    NumberAnimation on cardTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: root.visible && Motion.on
    }
    // open/close driver (prog 0=closed → 1=open), matching the disc family
    property real prog: 0
    property real eclipseGlow: 0   // gold rim flash while the scene collapses
    NumberAnimation { id: openAnim; target: root; property: "prog"; to: 1; duration: Motion.summonDur; easing.type: Easing.OutCubic }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: 0; duration: Motion.eclipseDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: 1; duration: Math.round(Motion.eclipseDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.eclipseDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        // release the cards once hidden — keeping `wins` alive retained every
        // card's frozen ScreencopyView capture while the switcher was closed
        ScriptAction { script: { root.visible = false; root.wins = []; root.hyprMap = ({}) } }
    }
    // exit choreography: cards sink/fade staggered under the eclipse (set before closeAnim)
    property bool closingCards: false
    function open() {
        closeAnim.stop(); eclipseGlow = 0; closingCards = false
        refresh()
        if (wins.length === 0) return
        ModalState.requestOpen("switcher")
        selected = wins.length > 1 ? 1 : 0   // start on the "next" window, alt-tab style
        visible = true
        if (Motion.on) { prog = 0; openAnim.restart() } else prog = 1
        focusItem.forceActiveFocus()
    }
    function close() {
        if (closeAnim.running) return
        ModalState.released("switcher")
        openAnim.stop()
        if (Motion.on) { closingCards = true; closeAnim.restart() }
        else { prog = 0; visible = false; wins = []; hyprMap = ({}) }
    }
    // mid-eclipse the window is still visible — treat that as "closed" so a quick
    // re-summon reopens instead of re-running the close
    function toggle() { (visible && !closeAnim.running) ? close() : open() }
    function step(d) { if (wins.length) selected = (selected + d + wins.length) % wins.length }
    function _dispatchFocus() {
        if (wins.length && wins[selected]) {
            // Wayland activate() does NOT cross workspaces on Hyprland
            // (focus_on_activate off) — dispatch a real focus on the window's
            // address so the view follows the selection; activate() is the fallback.
            var ht = hyprMap[selected]
            if (ht && ht.address)
                Quickshell.execDetached(["hyprctl", "dispatch",
                    "hl.dsp.focus({window=\"address:0x" + ht.address.replace(/^0x/, "") + "\"})"])
            else wins[selected].activate()
        }
        close()
    }
    // confirm ceremony: the chosen crystal ERUPTS (rim flare + tall plume + spark
    // shower via the shader's flash path) for a beat before the focus lands
    signal confirmErupt(int idx)
    property bool confirmPending: false
    Timer { id: confirmHold; interval: 180; onTriggered: { root.confirmPending = false; root._dispatchFocus() } }
    function confirm() {
        if (confirmPending) return
        if (Motion.on && wins.length) {
            confirmPending = true
            confirmErupt(selected)
            confirmHold.restart()
        } else _dispatchFocus()
    }

    GlobalShortcut { name: "switcherToggle"; onPressed: root.toggle() }
    IpcHandler { target: "switcher"; function toggle(): void { root.toggle() } }

    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "switcher" && root.visible) root.close()
        }
    }

    readonly property var selWin: wins.length && wins[selected] ? wins[selected] : null

    // shared ambience: pointer parallax (read by CosmicBackdropWindow for the deep-sky drift)
    readonly property real parNX: parHover.hovered ? (parHover.point.position.x / width - 0.5) * 2 : 0
    readonly property real parNY: parHover.hovered ? (parHover.point.position.y / height - 0.5) * 2 : 0
    Binding { target: ModalState; property: "parX"; value: root.parNX; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: root.parNY; when: root.visible && Motion.on }

    FocusScope {
        id: focusItem
        anchors.fill: parent
        opacity: root.prog
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }
        Keys.onPressed: function (e) {
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { root.confirm(); e.accepted = true }
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) { root.step(1); e.accepted = true }
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left) { root.step(-1); e.accepted = true }
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
                var k = e.key - Qt.Key_1
                if (k < root.wins.length) { root.selected = k; root.confirm() }
                e.accepted = true
            }
        }

        // ── baked panorama — deep violet abyss with the milky river, star field
        // and gold anchor flares (switcher-sky.png); slight pointer parallax with
        // overscan margins so the drift never exposes an edge ──
        Item {
            anchors.fill: parent
            anchors.margins: -14
            readonly property string skyUrl: Config.skyImage("switcher")
            transform: Translate {
                x: -ModalState.parX * 4
                y: -ModalState.parY * 3
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                Behavior on y { enabled: Motion.on; NumberAnimation { duration: 140 } }
            }
            // blur (Settings ▸ Ciels) — softens a busy custom panorama
            layer.enabled: Config.skyBlur("switcher") > 0.005
            layer.effect: MultiEffect { blurEnabled: true; blur: Config.skyBlur("switcher"); blurMax: 48 }
            Loader {
                anchors.fill: parent
                sourceComponent: /\.gif(\?|$)/i.test(parent.skyUrl) ? swSkyGif : swSkyStill
            }
            Component {
                id: swSkyStill
                Image { source: Config.skyImage("switcher"); fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true }
            }
            Component {
                id: swSkyGif
                AnimatedImage { source: Config.skyImage("switcher"); fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true
                                playing: root.visible && Motion.on && !Effects.gamesActive }
            }
            // the galaxy vortex TURNS: round spiral arms squashed onto the disc plane
            // and spun slowly over the baked haze (static texture, matrix-only cost).
            // Only over the default panorama — a custom sky has no vortex to align to.
            Image {
                id: galaxyArms
                visible: Config.skyImage("switcher").toString().indexOf("switcher-sky.png") >= 0
                source: Config.assetUrl("switcher/galaxy-arms.png")
                width: parent.width * 0.34; height: width
                sourceSize: Qt.size(550, 550)
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.96 - height / 2
                smooth: true; asynchronous: true
                opacity: 0.8
                property real spin: 0
                transform: [
                    Rotation { origin.x: galaxyArms.width / 2; origin.y: galaxyArms.height / 2; angle: galaxyArms.spin },
                    Scale    { origin.x: galaxyArms.width / 2; origin.y: galaxyArms.height / 2; yScale: 0.34 }
                ]
                NumberAnimation on spin { from: 0; to: 360; duration: 120000
                    loops: Animation.Infinite; running: root.visible && Motion.on }
            }
        }
        // user-adjustable tint over the panorama (Settings ▸ Surfaces ▸ Ciels) — uniform
        // colour, so it doesn't need the parallax transform; margins match the overscan.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -14
            color: Config.switcherSkyTint
            opacity: Config.switcherSkyTintAmount
            visible: opacity > 0.005
        }
        // scrim — settles the panorama + shared nebula so the cards read clean;
        // also the click-away / wheel-cycle surface
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.016, 0.02, 0.06, 0.22)
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
                onWheel: function(w) { root.step(w.angleDelta.y < 0 ? 1 : -1) }
            }
        }

        // ── scene decor (the Genshin arcanum-collection sky): violet nebula bowl
        // along the bottom, dusk-lit worlds hugging the edges behind the cards ──
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: root.width * 1.1; height: width * 0.3
            source: Config.assetUrl("switcher/horizon.png")
            fillMode: Image.Stretch
            smooth: true; asynchronous: true
            opacity: 0.7
            transform: Translate {
                x: -ModalState.parX * 5
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
            }
        }
        // nebula cloud wisps where the big spheres used to be (they read as black
        // holes over the sky) — bottom-left and right edge, with their own parallax
        Repeater {
            model: [ {fx: 0.20, fy: 0.94, w: 560, src: "cloud-1.png", o: 0.85},
                     {fx: 1.00, fy: 0.42, w: 520, src: "cloud-2.png", o: 0.80} ]
            Image {
                required property var modelData
                required property int index
                width: modelData.w; height: width * 0.615
                x: root.width * modelData.fx - width / 2
                y: root.height * modelData.fy - height / 2
                source: Config.assetUrl("switcher/" + modelData.src)
                opacity: modelData.o
                smooth: true; asynchronous: true
                transform: Translate {
                    property real p: 0
                    x: -ModalState.parX * 8
                    y: Math.sin(p + index * 2.6) * 6 - ModalState.parY * 5
                    Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                    NumberAnimation on p { from: 0; to: 6.2831853; duration: 18000 + index * 5000
                        loops: Animation.Infinite; running: root.visible && Config.animations }
                }
            }
        }
        Repeater {
            // small distant worlds, low on the right (the big spheres are now clouds)
            model: [ {fx: 0.62, fy: 0.92, r: 110, o: 0.90}, {fx: 0.71, fy: 0.86, r: 60, o: 0.85} ]
            Image {
                required property var modelData
                required property int index
                width: modelData.r; height: width
                x: root.width * modelData.fx - width / 2
                y: root.height * modelData.fy - width / 2
                source: Config.assetUrl("switcher/world.png")
                rotation: index * 20 - 30   // vary the lit limb a little, but keep it skyward
                opacity: modelData.o
                smooth: true; mipmap: true
                transform: Translate {
                    id: worldBob
                    property real p: 0
                    // pointer-depth parallax: bigger worlds sit nearer → drift more
                    readonly property real pf: modelData.r / 300 * 14
                    x: -ModalState.parX * pf
                    y: Math.sin(p + index * 2.1) * 7 - ModalState.parY * pf * 0.6
                    Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                    NumberAnimation on p { from: 0; to: 6.2831853; duration: 14000 + index * 4000
                        loops: Animation.Infinite; running: root.visible && Config.animations }
                }
            }
        }

        // ── ambient meteors — fine streaks arcing across the collection sky
        // (bigComet idiom, launch-sized; rare enough to stay a "did you see that?") ──
        Item {
            id: meteor
            property real p: 1.0
            property real fromX: 0; property real fromY: 0
            property real toX: 1;   property real toY: 1
            visible: opacity > 0.01
            x: fromX + (toX - fromX) * p
            y: fromY + (toY - fromY) * p
            rotation: Math.atan2(toY - fromY, toX - fromX) * 180 / Math.PI
            opacity: p < 0.1 ? p / 0.1 : p > 0.85 ? Math.max(0, (1 - p) / 0.15) : 1
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                width: 140; height: 1.8; radius: 0.9
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.7; color: Theme.tint(Theme.starlight, 0.3) }
                    GradientStop { position: 1.0; color: Theme.tint(Theme.moonstone, 0.85) }
                }
            }
            Rectangle {
                width: 3.5; height: 3.5; radius: 1.75; color: Theme.moonstone
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right; anchors.rightMargin: -1
            }
        }
        Timer {
            running: root.visible && Motion.on
            repeat: true
            interval: 8000 + Math.random() * 12000
            onTriggered: {
                interval = 8000 + Math.random() * 12000
                var ltr = Math.random() < 0.5
                meteor.fromX = ltr ? -160 : root.width + 160
                meteor.toX   = ltr ? root.width + 160 : -160
                meteor.fromY = root.height * (0.04 + Math.random() * 0.2)
                meteor.toY   = meteor.fromY + root.height * (0.12 + Math.random() * 0.25)
                meteorFlight.duration = 2500 + Math.random() * 1500
                meteorFlight.restart()
            }
        }
        NumberAnimation { id: meteorFlight; target: meteor; property: "p"; from: 0; to: 1 }

        // ── gold dust motes adrift through the scene (hashed rest positions,
        // gentle sway + twinkle — the collection sky's floating gold dust) ──
        Repeater {
            model: 12
            Image {
                required property int index
                source: Config.assetUrl("switcher/mote.png")
                sourceSize: Qt.size(16, 16)
                width: 5 + (index % 3) * 2; height: width
                property real ph: 0
                x: root.width  * ((index * 0.618034) % 1) + Math.sin(ph + index * 2.4) * 22
                y: root.height * ((index * 0.381966 + 0.07) % 0.85) + Math.cos(ph * 0.7 + index) * 16
                opacity: 0.25 + 0.5 * Math.abs(Math.sin(ph * 0.9 + index * 1.3))
                NumberAnimation on ph { from: 0; to: 6.2831853; duration: 12000 + (index % 5) * 2600
                    loops: Animation.Infinite; running: root.visible && Motion.on }
            }
        }

        // ── golden orbit arcs — thin elliptical sweeps bowing behind the card row
        // (the collection scene's orbit lines). Static geometry rendered once into
        // a cached MSAA layer; the parallax only moves the texture. ──
        Item {
            id: orbitArcs
            anchors.fill: parent
            layer.enabled: true
            layer.samples: 4
            transform: Translate {
                // mid-depth plane: between the sky (×4/3) and the horizon (×5)
                x: -ModalState.parX * 6
                y: -ModalState.parY * 3.5
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                Behavior on y { enabled: Motion.on; NumberAnimation { duration: 140 } }
            }
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeColor: Theme.tint(Theme.gold, 0.16); strokeWidth: 1.3
                    fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: orbitArcs.width / 2; centerY: orbitArcs.height / 2 + 640
                                   radiusX: orbitArcs.width * 0.58; radiusY: 700
                                   startAngle: 236; sweepAngle: 68 }
                }
                ShapePath {
                    strokeColor: Theme.tint(Theme.gold, 0.11); strokeWidth: 1.1
                    fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: orbitArcs.width / 2; centerY: orbitArcs.height / 2 + 780
                                   radiusX: orbitArcs.width * 0.70; radiusY: 820
                                   startAngle: 240; sweepAngle: 60 }
                }
                ShapePath {
                    strokeColor: Theme.tint(Theme.gold, 0.09); strokeWidth: 1.0
                    fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: orbitArcs.width / 2; centerY: orbitArcs.height / 2 + 560
                                   radiusX: orbitArcs.width * 0.46; radiusY: 560
                                   startAngle: 232; sweepAngle: 76 }
                }
            }
        }

        // ── energy pulses riding the orbit arcs — a glow bead occasionally travels
        // each arc's exact PathAngleArc parametrization. Sibling of orbitArcs (its
        // layer stays cached) with the same parallax transform. ──
        Item {
            anchors.fill: parent
            transform: Translate {
                x: -ModalState.parX * 6
                y: -ModalState.parY * 3.5
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                Behavior on y { enabled: Motion.on; NumberAnimation { duration: 140 } }
            }
            Repeater {
                model: [ {cy: 640, rx: 0.58, ry: 700, a0: 236, sw: 68},
                         {cy: 780, rx: 0.70, ry: 820, a0: 240, sw: 60},
                         {cy: 560, rx: 0.46, ry: 560, a0: 232, sw: 76} ]
                Item {
                    id: arcPulse
                    required property var modelData
                    required property int index
                    property real p: 1
                    readonly property real th: (modelData.a0 + modelData.sw * p) * Math.PI / 180
                    x: parent.width / 2 + parent.width * modelData.rx * Math.cos(th) - width / 2
                    y: parent.height / 2 + modelData.cy + modelData.ry * Math.sin(th) - height / 2
                    width: 26; height: 26
                    visible: p > 0.01 && p < 0.99
                    opacity: Math.sin(Math.PI * Math.max(0, Math.min(1, p))) * 0.9
                    Image {
                        anchors.fill: parent
                        source: Config.assetUrl("switcher/mote.png")
                        sourceSize: Qt.size(16, 16)
                        smooth: true
                    }
                    NumberAnimation { id: arcFlight; target: arcPulse; property: "p"; from: 0; to: 1; duration: 2600 }
                    Timer {
                        running: root.visible && Motion.on
                        repeat: true
                        interval: 6000 + Math.random() * 8000
                        onTriggered: { interval = 6000 + Math.random() * 8000; arcFlight.restart() }
                    }
                }
            }
        }

        // everything below scales together as one unit (per-menu scale);
        // the summon bloom rides prog (0.96 → 1) like the disc surfaces
        Item {
        id: scaleWrap
        anchors.fill: parent
        transformOrigin: Item.Center
        scale: Theme.menuScale("switcher") * (0.96 + 0.04 * root.prog)
        transform: Translate {
            x: -ModalState.parX * 2
            Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
        }

        // ── title row (above the cards — clears the scatter + arc rise) ──
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 - 296
            spacing: 4
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.width * 0.7; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: root.selWin ? (root.selWin.title || root.selWin.appId || Config.t("switcher.windowTitleFallback")) : ""
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 36; font.weight: Theme.serifTitleWeight
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.selWin ? (root.selWin.appId || "—").toUpperCase() : ""
                color: Theme.tint(Theme.cyan, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 2
            }
        }

        // ── card row (focused card centred; row offsets by selection) ──
        Item {
            id: rowWrap
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 - 170
            width: parent.width; height: 400

            readonly property int spacing: 140

            // constellation filaments — faint gold threads linking the crystal tips
            // (sky-chart style). Drawn in row space and translated with the spring via
            // x binding, so only selection changes need a repaint. Endpoints use the
            // cards' settled geometry (see card centre piecewise + frameArea.y formula).
            Canvas {
                id: filaments
                // 130px headroom above the row — Canvas drawing clips to its own bounds,
                // and the highest crystal tips (scatter + arc rise) sit ~100px above rowWrap's top
                x: cardRow.x; y: -130
                width: Math.max(1, root.wins.length * rowWrap.spacing + 120); height: rowWrap.height + 130
                opacity: 0.8
                function tipX(i) { return i * 140 + (i < root.selected ? 52 : i === root.selected ? 75 : 98) }
                // arcYFor/tipY mirror the card delegate's arcY + frameArea.y — keep in sync
                function arcYFor(i) {
                    var t = Math.max(-4, Math.min(4, i - root.selected)) / 4
                    return -74 * Math.sin(Math.abs(t) * Math.PI / 2)
                }
                function tipY(i) { return 130 + 24 + Math.sin(i * 2.3) * 18 + arcYFor(i) + (i === root.selected ? -12 : 0) - 2 }
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var lo = Math.max(0, root.selected - 5), hi = Math.min(root.wins.length - 1, root.selected + 5)
                    ctx.strokeStyle = Theme.tint(Theme.gold, 0.16); ctx.lineWidth = 1
                    ctx.beginPath()
                    for (var i = lo; i <= hi; i++) (i === lo) ? ctx.moveTo(tipX(i), tipY(i)) : ctx.lineTo(tipX(i), tipY(i))
                    ctx.stroke()
                    ctx.fillStyle = "rgba(244,250,255,0.45)"
                    for (var j = lo; j <= hi; j++) { ctx.beginPath(); ctx.arc(tipX(j), tipY(j), 1.4, 0, 6.2832); ctx.fill() }
                }
                Connections {
                    target: root
                    // the threads re-anchor on a new selection — breathe once so the
                    // repaint reads as movement, not a flicker
                    function onSelectedChanged() { filaments.requestPaint(); if (Motion.on) filPulse.restart() }
                    function onWinsChanged() { filaments.requestPaint() }
                }
                SequentialAnimation { id: filPulse
                    NumberAnimation { target: filaments; property: "opacity"; to: 0.45; duration: 70 }
                    NumberAnimation { target: filaments; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                }
                Component.onCompleted: requestPaint()
            }
            Row {
                id: cardRow
                spacing: rowWrap.spacing - 104   // gap between card edges (centres 140 apart)
                height: parent.height
                // offset so the SELECTED card centre sits at screen centre
                x: rowWrap.width / 2 - (root.selected * rowWrap.spacing) - 75
                Behavior on x { SpringAnimation { spring: 3.0; damping: 0.3; epsilon: 0.3 } }

                Repeater {
                    model: root.wins
                    delegate: Item {
                        id: card
                        property int wIdx: index
                        property bool sel: index === root.selected
                        property var hypr: root.hyprMap[index] || null
                        property bool urgent: hypr !== null && hypr.urgent === true
                        // overflow handling: only the neighbourhood of the selection is
                        // rendered/animated; the rest waits off-stage (cheap with many windows)
                        property int dist: Math.abs(index - root.selected)
                        property bool near: dist <= 4
                        visible: dist <= 5
                        // sweeping collection arc — neighbours rise and tilt away from the
                        // focused card (ease-out sine, saturating at ±4 so far cards level off).
                        // Mirrored EXACTLY by filaments.arcYFor() — keep the two in sync.
                        readonly property real arcT: Math.max(-4, Math.min(4, index - root.selected)) / 4
                        readonly property real arcY: -74 * Math.sin(Math.abs(arcT) * Math.PI / 2)
                        readonly property real arcRot: arcT * 5.5
                        width: sel ? 150 : 104
                        height: 400
                        Behavior on width { SpringAnimation { spring: 3.0; damping: 0.3; epsilon: 0.3 } }

                        // staggered rise-in on open: each crystal floats up from the deep,
                        // settling with a slight overshoot (35 ms per step from the focused card)
                        property real riseP: 1
                        property real entry: 0
                        property real launchP: 1    // 0→1 launch-streak flight (card hidden until it lands)
                        property real flashP: 0     // 1→0 landing rim flare (card-life shader)
                        property real surgeP: 1     // 0→1 one-shot selection wave lapping the rim
                        property real eruptP: 0     // confirm ceremony — the chosen crystal erupts
                        NumberAnimation { id: surgeAnim; target: card; property: "surgeP"; from: 0; to: 1
                                          duration: 600; easing.type: Easing.OutQuad }
                        Connections {
                            target: card
                            function onSelChanged() { if (card.sel && root.visible && Motion.on) surgeAnim.restart() }
                        }
                        SequentialAnimation {
                            id: eruptAnim
                            NumberAnimation { target: card; property: "eruptP"; to: 1; duration: 60; easing.type: Easing.OutQuad }
                            NumberAnimation { target: card; property: "eruptP"; to: 0.7; duration: 140 }
                        }
                        Connections {
                            target: root
                            function onConfirmErupt(idx) { if (idx === index) eruptAnim.restart() }
                        }
                        property bool revealed: false        // gates the art-window reveal
                        property real depth: sel ? 1.0 : 0.96   // focused card steps forward
                        Behavior on depth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        scale: (0.92 + 0.08 * entry) * depth * (1 + 0.06 * eruptP)
                        opacity: entry * (sel ? 1 : Math.max(0.15, 1 - 0.18 * Math.max(0, dist - 1)))
                        transform: Translate { y: card.riseP * 46 }
                        Component.onCompleted: appear.start()
                        Connections {
                            target: root
                            function onVisibleChanged() { if (root.visible) appear.restart() }
                            // reverse choreography: sink back into the deep, near cards first
                            function onClosingCardsChanged() { if (root.closingCards) { appear.stop(); depart.restart() } }
                        }
                        SequentialAnimation {
                            id: appear
                            // launch ceremony: the streak (drawn by launchStreaks in rowWrap,
                            // reading this card's launchP) flies for 300ms, THEN the crystal
                            // condenses where it landed, flaring the rim (flashP → shader)
                            ScriptAction { script: { card.riseP = 1; card.entry = 0; card.revealed = false
                                                     card.launchP = Motion.on ? 0 : 1; card.flashP = 0 } }
                            PauseAnimation { duration: Math.abs(index - root.selected) * 35 }
                            NumberAnimation { target: card; property: "launchP"; to: 1
                                              duration: Motion.on ? 300 : 0; easing.type: Easing.InQuad }
                            ParallelAnimation {
                                NumberAnimation { target: card; property: "riseP"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                                NumberAnimation { target: card; property: "entry"; to: 1.0; duration: 320; easing.type: Easing.OutCubic }
                                SequentialAnimation {
                                    ScriptAction { script: card.flashP = Motion.on ? 1 : 0 }
                                    NumberAnimation { target: card; property: "flashP"; to: 0; duration: 400; easing.type: Easing.OutCubic }
                                }
                            }
                            ScriptAction { script: card.revealed = true }
                        }
                        SequentialAnimation {
                            id: depart
                            PauseAnimation { duration: Math.min(Math.abs(index - root.selected), 4) * 18 }
                            ParallelAnimation {
                                NumberAnimation { target: card; property: "riseP"; to: 0.7; duration: 160; easing.type: Easing.InCubic }
                                NumberAnimation { target: card; property: "entry"; to: 0; duration: 150; easing.type: Easing.InCubic }
                            }
                        }

                        // ── crystal arcanum — elongated hexagon, electric rim, floating ──
                        Item {
                            id: frameArea
                            anchors.horizontalCenter: parent.horizontalCenter
                            // each crystal hangs at its own height: per-card scatter + the
                            // sweeping arc rise; the focused one lifts slightly above its
                            // resting line. Mirrored EXACTLY by filaments.tipY() — keep in sync.
                            y: 24 + Math.sin(index * 2.3) * 18 + card.arcY + (card.sel ? -12 : 0)
                            Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            // outward tilt along the arc (the collection wall's fanned cards)
                            rotation: card.arcRot
                            Behavior on rotation { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            width: parent.width
                            height: card.sel ? 330 : 250
                            Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            // slow individual bob + a whisper of rotational sway — the cards
                            // breathe and drift as a loose constellation (one shared phase)
                            transform: [
                                Translate {
                                    id: cardBob
                                    property real p: 0
                                    y: Math.sin(p + index * 1.7) * 5
                                    NumberAnimation on p { from: 0; to: 6.2831853; duration: 5200 + (index % 4) * 900
                                        loops: Animation.Infinite; running: root.visible && card.near && Motion.on }
                                },
                                Rotation {
                                    origin.x: frameArea.width / 2; origin.y: frameArea.height / 2
                                    angle: Math.sin(cardBob.p * 0.7 + index) * 0.8
                                }
                            ]

                            // radiant backglow behind the chosen crystal — rides the card-life
                            // clock; gated through card.depth (animated 0.96→1 on selection) so
                            // it fades in with the card's step forward instead of popping
                            Image {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.45)
                                source: Config.assetUrl("switcher/card-halo.png")
                                fillMode: Image.Stretch
                                sourceSize: Qt.size(240, 410)
                                smooth: true; asynchronous: true
                                opacity: Math.max(0, (card.depth - 0.96) / 0.04)
                                         * (0.5 + 0.2 * Math.sin(root.cardTime * 1.2))
                            }

                            // pre-rendered crystal art (scripts/build-switcher-assets.py) —
                            // glow margin is baked in at 26% of the hex width on every side
                            // half-res decode: cards render ≤ ~230px wide, the PNGs are 474×912 —
                            // one shared cache entry per variant instead of full-size decodes
                            Image {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)
                                source: Config.assetUrl("switcher/crystal-card.png")
                                fillMode: Image.Stretch
                                sourceSize: Qt.size(237, 456)
                                smooth: true; mipmap: true; asynchronous: true
                                opacity: card.sel ? 0 : 1
                                Behavior on opacity { NumberAnimation { duration: 220 } }
                            }
                            Image {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)
                                source: Config.assetUrl("switcher/crystal-card-focused.png")
                                fillMode: Image.Stretch
                                sourceSize: Qt.size(237, 456)
                                smooth: true; mipmap: true; asynchronous: true
                                opacity: card.sel ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 220 } }
                            }
                            // living border + inner haze — the card-life shader lights a gold
                            // highlight traveling around the rim art, pops sparkles along it,
                            // and drifts a nebula haze inside the hex (glow-only textures, so
                            // the interior never washes out). Every near card is alive; the
                            // chosen one is loudest.
                            Image { id: rimSrc;   visible: false; anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
                                    source: Config.assetUrl(card.sel ? "switcher/crystal-rim-focused.png" : "switcher/crystal-rim.png")
                                    sourceSize: Qt.size(237, 456); mipmap: true; asynchronous: true }
                            Image { id: maskSrc;  visible: false; anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
                                    source: Config.assetUrl(card.sel ? "switcher/crystal-mask-focused.png" : "switcher/crystal-mask.png")
                                    sourceSize: Qt.size(237, 456); mipmap: true; asynchronous: true }
                            ShaderEffect {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)
                                // extra sky above the texture canvas so the crown plume can
                                // bloom to full height (the shader remaps sampling via topExt)
                                anchors.topMargin: -Math.round(parent.width * 0.66)
                                property real topExt: Math.round(parent.width * 0.40) / Math.max(1, height)
                                visible: card.near && root.visible
                                z: 2
                                fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
                                blending: true
                                property real time: root.cardTime
                                property real seed: card.wIdx
                                property real boost: card.sel ? 1.0 : 0.4
                                property real smokeAmp: card.sel ? 0.8 : 1.0
                                property real flash: Math.max(card.flashP, card.eruptP * 1.6)
                                property real surge: card.surgeP
                                property real fireAmp: 1
                                property real plumeAmp: 1
                                property color goldC: Theme.gold
                                property color starC: Theme.starlight
                                property color astralC: Theme.astral
                                property color crystalC: Theme.crystal
                                property var rimTex: rimSrc
                                property var maskTex: maskSrc
                            }

                            // art window — live/frozen window capture inside the crystal
                            // (Loader-isolated: see ArcanumPreview.qml header)
                            Loader {
                                id: prevLoader
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)   // same canvas as the card art → mask aligns
                                active: card.near && root.visible
                                source: Qt.resolvedUrl("ArcanumPreview.qml")
                            }
                            Binding { target: prevLoader.item; property: "win"; value: modelData; when: prevLoader.status === Loader.Ready }
                            Binding { target: prevLoader.item; property: "sel"; value: card.sel; when: prevLoader.status === Loader.Ready }
                            Binding { target: prevLoader.item; property: "revealed"; value: card.revealed; when: prevLoader.status === Loader.Ready }
                            Binding { target: prevLoader.item; property: "dim"; value: card.sel ? 1.0 : 0.78; when: prevLoader.status === Loader.Ready }
                            Binding {
                                target: prevLoader.item; property: "maskUrl"
                                value: Config.assetUrl(card.sel ? "switcher/crystal-mask-focused.png" : "switcher/crystal-mask.png")
                                when: prevLoader.status === Loader.Ready
                            }
                            property bool artShown: prevLoader.item ? prevLoader.item.showing : false

                            // occasional glint sweep across the chosen card's face
                            CardGlint {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)   // same canvas as the mask
                                maskUrl: Config.assetUrl(card.sel ? "switcher/crystal-mask-focused.png" : "switcher/crystal-mask.png")
                                armed: card.sel && root.visible && Motion.on && !Effects.gamesActive
                                z: 2
                            }

                            // workspace badge (Hyprland bridge) — rose-rimmed when urgent
                            Rectangle {
                                visible: card.hypr !== null && card.hypr.workspace !== null
                                x: parent.width - width - 2
                                y: parent.height * 0.13
                                width: wsTxt.implicitWidth + 10; height: 15; radius: 7.5
                                color: Theme.tint(Theme.midnight, 0.92)
                                border.color: card.urgent ? Theme.rose : Theme.tint(Theme.gold, 0.6); border.width: 1
                                z: 3
                                Text {
                                    id: wsTxt
                                    anchors.centerIn: parent
                                    text: card.hypr && card.hypr.workspace ? card.hypr.workspace.id : ""
                                    color: card.urgent ? Theme.rose : Theme.gold
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold
                                }
                            }

                            // urgent ribbon — gold "Nouv." tag hanging off the right edge
                            // (the collection screen's new-card badge)
                            Rectangle {
                                // swing in/out when urgency changes mid-session
                                visible: opacity > 0.01
                                opacity: card.urgent ? 1 : 0
                                scale: card.urgent ? 1 : 0.6
                                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 200 } }
                                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                                x: parent.width - width + 12
                                y: parent.height * 0.26
                                width: badgeTxt.implicitWidth + 14; height: 17; radius: 2
                                rotation: -12
                                color: Theme.gold
                                border.color: Qt.rgba(1, 0.96, 0.85, 0.9); border.width: 1
                                z: 4
                                Text {
                                    id: badgeTxt
                                    anchors.centerIn: parent
                                    text: Config.t("switcher.urgentBadge")
                                    color: Theme.void_
                                    font.family: Theme.fontSerif; font.pixelSize: Theme.textXS; font.weight: Theme.serifTitleWeight
                                }
                            }

                            // star-dust caught inside the crystal — baked sparkle sprites
                            Repeater {
                                model: 7
                                Image {
                                    required property int index
                                    property real px: 0.18 + ((card.wIdx * 53 + index * 97) % 64) / 100
                                    property real py: 0.20 + ((card.wIdx * 31 + index * 71) % 58) / 100
                                    x: frameArea.width * px - width / 2; y: frameArea.height * py - width / 2
                                    width: index % 3 === 0 ? 11 : 7; height: width
                                    source: Config.assetUrl("switcher/sparkle.png")
                                    sourceSize: Qt.size(22, 22)
                                    smooth: true
                                    opacity: index % 4 === 0 ? 0.95 : 0.7
                                    SequentialAnimation on opacity {
                                        running: root.visible && card.near && Motion.on && index % 3 === 0; loops: Animation.Infinite
                                        NumberAnimation { to: 0.25; duration: 1300 + index * 320; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 0.95; duration: 1300 + index * 320; easing.type: Easing.InOutSine }
                                    }
                                }
                            }

                            // glint star riding the top point — pops when the crystal is chosen
                            Text {
                                id: tipGlint
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: -7
                                text: "✦"
                                color: card.sel ? "#ffffff" : Qt.rgba(0.75, 0.90, 1.0, 0.9)
                                font.pixelSize: card.sel ? 14 : 10
                                Connections { target: card; function onSelChanged() { if (card.sel && Motion.on) glintPop.restart() } }
                                SequentialAnimation {
                                    id: glintPop
                                    NumberAnimation { target: tipGlint; property: "scale"; to: 2.1; duration: 110; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: tipGlint; property: "scale"; to: 1.0; duration: 260; easing.type: Easing.OutBack }
                                }
                                SequentialAnimation on opacity {
                                    running: root.visible && Motion.on; loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 1100 + (index % 3) * 500; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0;  duration: 1100 + (index % 3) * 500; easing.type: Easing.InOutSine }
                                }
                            }

                            // loose sparkles drifting around the chosen crystal (outside the hex)
                            Repeater {
                                model: 4
                                Image {
                                    required property int index
                                    visible: card.sel
                                    source: Config.assetUrl("switcher/sparkle.png")
                                    sourceSize: Qt.size(22, 22)
                                    width: index % 2 ? 8 : 12; height: width
                                    property real ph: 0
                                    x: frameArea.width * (0.05 + index * 0.30) - 22 + Math.sin(ph + index * 1.9) * 14
                                    y: frameArea.height * (0.10 + index * 0.26) + Math.cos(ph * 0.8 + index) * 10
                                    opacity: card.sel ? 0.30 + 0.45 * Math.abs(Math.sin(ph + index)) : 0
                                    NumberAnimation on ph {
                                        from: 0; to: 6.2831853; duration: 7000 + index * 1700
                                        loops: Animation.Infinite
                                        running: card.sel && root.visible && Motion.on
                                    }
                                }
                            }

                            // sigil crowning the crystal (the arcanum's mark)
                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height * 0.10
                                width: card.sel ? 22 : 16; height: width
                                source: Qt.resolvedUrl("../assets/" + root.sigilFor(modelData.appId || "unknown"))
                                opacity: card.sel ? 0.95 : 0.7; smooth: true
                            }

                            // app icon — crystal heart normally; shrinks to a badge on the
                            // bottom scrim once the window capture shows through
                            Image {
                                id: heartIcon
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (frameArea.artShown ? parent.height * 0.86 : parent.height * 0.5) - height / 2
                                width: frameArea.artShown ? 26 : (card.sel ? 64 : 40); height: width
                                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                source: {
                                    var e = DesktopEntries.heuristicLookup(modelData.appId || "")
                                    return (e && e.icon) ? Config.iconUrl(e.icon) : ""
                                }
                                fillMode: Image.PreserveAspectFit; smooth: true
                                visible: status === Image.Ready
                                Behavior on width { NumberAnimation { duration: Theme.durFast } }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height * 0.5 - height / 2
                                visible: heartIcon.status !== Image.Ready && !frameArea.artShown
                                text: (modelData.appId || "?").substring(0, 1).toUpperCase()
                                color: Theme.crystalEdge
                                font.pixelSize: card.sel ? 48 : 26; font.family: Theme.fontSerif
                            }
                        }

                        // name beneath the crystal — white, soft-shadowed (collection style)
                        Text {
                            anchors.top: frameArea.bottom; anchors.topMargin: 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 130; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: modelData.appId || modelData.title || Config.t("switcher.shardLabelFallback")
                            opacity: card.sel ? 1 : Math.max(0.35, 1 - 0.12 * card.dist)
                            color: card.urgent ? Theme.rose
                                 : card.sel ? Qt.rgba(0.97, 0.98, 1.0, 1.0) : Qt.rgba(0.82, 0.88, 1.0, 0.78)
                            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0.05, 0.8)
                            font.family: Theme.fontSerif; font.pixelSize: card.sel ? 14 : 11
                            font.weight: card.sel ? Font.Bold : Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selected = index
                            onClicked: root.confirm()
                        }
                    }
                }
            }

            // ── filament pulse — a spark occasionally runs the gold thread linking
            // the crystal tips, hopping card to card across the visible neighbourhood ──
            Item {
                id: filamentPulse
                property real p: 0                    // continuous position in card-index units
                property int  lo: 0
                property int  hi: 0
                readonly property int  seg: Math.floor(p)
                readonly property real f: p - seg
                visible: filFlight.running
                x: cardRow.x + filaments.tipX(seg) * (1 - f) + filaments.tipX(Math.min(seg + 1, hi)) * f - width / 2
                y: (filaments.tipY(seg) - 130) * (1 - f) + (filaments.tipY(Math.min(seg + 1, hi)) - 130) * f - height / 2
                width: 18; height: 18
                opacity: 0.95
                Image { anchors.fill: parent; source: Config.assetUrl("switcher/sparkle.png"); sourceSize: Qt.size(22, 22); smooth: true }
                NumberAnimation { id: filFlight; target: filamentPulse; property: "p" }
                Timer {
                    running: root.visible && Motion.on && root.wins.length > 1
                    repeat: true
                    interval: 8000 + Math.random() * 8000
                    onTriggered: {
                        interval = 8000 + Math.random() * 8000
                        filamentPulse.lo = Math.max(0, root.selected - 5)
                        filamentPulse.hi = Math.min(root.wins.length - 1, root.selected + 5)
                        if (filamentPulse.hi <= filamentPulse.lo) return
                        filFlight.from = filamentPulse.lo
                        filFlight.to = filamentPulse.hi
                        filFlight.duration = (filamentPulse.hi - filamentPulse.lo) * 400
                        filFlight.restart()
                    }
                }
            }

            // ── launch streaks — the armillary ceremony: each crystal arrives as a
            // comet streak fired from below, landing exactly on its tip (target from
            // filaments.tipX/tipY, the single source of card-tip geometry). Timing
            // mirrors the cards' appear stagger + 300ms flight, so the crystal
            // condenses (entry + flashP) right where the streak dies. ──
            Repeater {
                model: root.wins
                Item {
                    id: streak
                    required property int index
                    property real p: 1
                    readonly property real toX: cardRow.x + filaments.tipX(index)
                    readonly property real toY: filaments.tipY(index) - 130
                    readonly property real fromX: toX + (root.selected - index) * 36
                    readonly property real fromY: 1100
                    visible: p > 0.02 && p < 0.98 && Math.abs(index - root.selected) <= 5
                    x: fromX + (toX - fromX) * p + Math.sin(p * Math.PI) * 26 * (index % 2 ? 1 : -1)
                    y: fromY + (toY - fromY) * p
                    rotation: Math.atan2(toY - fromY, toX - fromX) * 180 / Math.PI
                    Rectangle {   // tapering cyan-white tail (bigComet idiom, launch-sized)
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        width: 130; height: 2.2; radius: 1.1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.65; color: Theme.tint(Theme.cyan, 0.5) }
                            GradientStop { position: 1.0; color: Theme.tint(Theme.moonstone, 0.95) }
                        }
                    }
                    Rectangle {   // head
                        width: 5; height: 5; radius: 2.5; color: Theme.moonstone
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right; anchors.rightMargin: -2
                    }
                    SequentialAnimation {
                        id: streakFly
                        PauseAnimation { duration: Math.abs(streak.index - root.selected) * 35 }
                        NumberAnimation { target: streak; property: "p"; from: 0; to: 1
                                          duration: 300; easing.type: Easing.InQuad }
                    }
                    function launch() { streakFly.stop(); if (Motion.on) { p = 0; streakFly.restart() } else p = 1 }
                    Component.onCompleted: launch()
                    Connections {
                        target: root
                        function onVisibleChanged() { if (root.visible) streak.launch() }
                        function onClosingCardsChanged() { if (root.closingCards) { streakFly.stop(); streak.p = 1 } }
                    }
                }
            }
        }

        // ── hidden-count chips when the row overflows the neighbourhood ──
        Repeater {
            model: [-1, 1]
            Rectangle {
                required property var modelData
                property int hidden: modelData < 0 ? Math.max(0, root.selected - 5)
                                                   : Math.max(0, root.wins.length - 1 - root.selected - 5)
                visible: hidden > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: modelData * (5 * 140 / 2 + 420)
                y: parent.height / 2 - 16
                width: chipTxt.implicitWidth + 18; height: 32; radius: 16
                color: Theme.tint(Theme.midnight, 0.85)
                border.color: Theme.tint(Theme.crystal, chipH.hovered ? 0.9 : 0.45); border.width: 1
                Text {
                    id: chipTxt
                    anchors.centerIn: parent
                    text: (modelData < 0 ? "‹ +" : "+") + parent.hidden + (modelData > 0 ? " ›" : "")
                    color: Qt.rgba(0.75, 0.85, 1, 0.85); font.family: Theme.fontMono; font.pixelSize: Theme.textSM
                }
                HoverHandler { id: chipH }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected = Math.max(0, Math.min(root.wins.length - 1, root.selected + parent.parent.modelData * 5))
                }
            }
        }

        // ── cycle dots ──
        Row {
            visible: root.wins.length > 1 && root.wins.length <= 12
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 + 248
            spacing: 14
            Repeater {
                model: root.wins.length
                Rectangle {
                    property bool on: index === root.selected
                    width: on ? 8 : 4; height: width; radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: on ? Theme.gold : Theme.tint(Theme.cyan, 0.63)
                    Behavior on width { NumberAnimation { duration: Theme.durFast } }
                }
            }
        }

        // condensed position bar (many windows)
        Item {
            visible: root.wins.length > 12
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 + 246
            width: 220; height: 16
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 3; radius: 1.5
                color: Theme.tint(Theme.crystal, 0.3) }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: root.wins.length > 1 ? (parent.width - 26) * root.selected / (root.wins.length - 1) : 0
                width: 26; height: 5; radius: 2.5; color: Theme.gold
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            Text {
                anchors { left: parent.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: (root.selected + 1) + " / " + root.wins.length
                color: Qt.rgba(0.75, 0.85, 1, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS
            }
        }

        // ── footer ──
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 + 280
            text: Config.t("switcher.footerHint")
            color: Qt.rgba(0.75, 0.82, 1, 0.5); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 0.5
        }
        }  // scaleWrap

        // eclipse flash — gold ring riding the collapsing scene as the switcher closes
        EclipseFlash {
            anchors.centerIn: parent
            width: 620; height: 620
            z: 80
            glow: root.eclipseGlow
            discP: root.prog
        }
    }
}
