import "."
import ".."   // shell-root module: resolves the Painted singleton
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
    WlrLayershell.keyboardFocus: visible && !leaving ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:switcher"

    property var wins: []          // the windows to choose from, the last used first
    property int selected: 0
    // Every window has one card as long as the switcher is open. A list of windows as model would build all cards anew
    // when one window comes or goes; the cards have numbers instead, and a card stays until it is dust.
    property var deck: []
    property var winOf: ({})       // number → window
    property int lastCard: 0
    function deal() {
        var of = {}, keys = wins.map(function(w) {
            var k = deck.find(function(d) { return winOf[d] === w }) || ++lastCard
            of[k] = w; return k
        })
        if (visible && Motion.on && painted) deck.forEach(function(k) { if (!of[k]) { of[k] = winOf[k]; keys.push(k); sweep.restart() } })
        winOf = of; deck = keys
    }
    Timer { id: sweep; interval: Motion.pace(800); onTriggered: root.deck = root.deck.filter(function(k) { return root.wins.indexOf(root.winOf[k]) >= 0 }) }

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
        // not used since the shell started: in Hyprland's own order
        function used(w) { var h = _handle(w), o = h && h.lastIpcObject ? h.lastIpcObject.focusHistoryID : undefined; return o === undefined ? 1e6 : o }
        var rest = live.filter(function(w) { return ordered.indexOf(w) === -1 }).map(function(w) { return {w: w, n: used(w)} })
        rest.sort(function(a, b) { return a.n - b.n })
        ordered = ordered.concat(rest.map(function(r) { return r.w }))
        root.mru = ordered
        return ordered
    }

    function sigilFor(appId) {
        // FNV-1a hash → sigil-01..06
        var h = 0x811c9dc5
        for (var i = 0; i < appId.length; i++) { h ^= appId.charCodeAt(i); h = (h * 0x01000193) >>> 0 }
        return "sigil-0" + ((h % 6) + 1) + ".svg"
    }

    // all | monitor | workspace — M and W switch it, for this opening only
    property string scope: "all"
    function _handle(w) { var h = Hyprland.toplevels ? Hyprland.toplevels.values : []; for (var j = 0; j < h.length; j++) if (h[j].wayland === w) return h[j]; return null }
    function _inScope(w) {
        if (scope === "all") return true
        var h = _handle(w), m = Hyprland.focusedMonitor
        if (!h || !h.workspace || !m) return false
        return scope === "monitor" ? h.monitor === m : h.workspace === m.activeWorkspace
    }
    function setScope(s) { scope = scope === s ? "all" : s; refresh(false) }
    // Delete closes the chosen window (it may ask to save first); the cards follow when it is gone.
    // Its live picture stops before that: asking for a picture of a window that has just closed ends the connection to
    // Hyprland, and the whole shell with it (nearly every Delete did). The moment before is also for the last picture
    // of its card, that becomes dust.
    property var bye: []
    property var toClose: []
    Timer { id: closeTimer; interval: 60; onTriggered: { var there = ToplevelManager.toplevels.values
                                                         root.toClose.forEach(function(w) { if (there.indexOf(w) >= 0) w.close() }); root.toClose = [] } }
    function closeSelected() { var w = wins[selected]; if (w && bye.indexOf(w) < 0) { bye = bye.concat([w]); toClose = toClose.concat([w]); closeTimer.restart() } }
    Connections {
        target: ToplevelManager.toplevels
        enabled: root.visible && !root.closingCards && !root.confirmPending
        function onValuesChanged() { sizing.begin(); root.refresh(true); if (!root.wins.length) root.close() }
    }
    // The windows round one that came or went change their size for a second, and that ends a recording: the stream waits.
    Pause { id: sizing; interval: 1200 }
    // stay: on the chosen window, wherever it is now; else on the next one, alt-tab style
    function refresh(stay) {
        Hyprland.refreshToplevels()      // sizes: see ArcanumPreview
        var list = mruOrdered().filter(_inScope)
        if (!list.length) { scope = "all"; list = mruOrdered() }
        var at = stay ? list.indexOf(wins[selected]) : list.length > 1 && list[0] === ToplevelManager.activeToplevel ? 1 : 0
        wins = list
        selected = at >= 0 ? at : Math.max(0, Math.min(selected, list.length - 1))
        selWin = wins[selected] || null
        deal()
    }
    // shared phase clock for the card-life shader (traveling rim light + haze).
    // 0 → 200π: the head angle and the sin/cos smoke drift wrap near-seamlessly
    // at the loop point (phase advanced here, used directly in the shader).
    property real cardTime: 0
    // The painted look (Settings: Panels, bar and dock). Off = the baked panorama with the crystal row.
    readonly property bool painted: Config.switcherPainted
    readonly property var tones: Painted.tones
    readonly property var skyc: Painted.sky
    readonly property var fire: painted ? Painted.fire : [Theme.crystal, Theme.starlight]
    // places. The chosen card stands in the middle, large; the others hang round it on two depths.
    readonly property real midY: height * 0.425
    readonly property real spreadK: Math.max(0.78, Math.min(1.5, width / 1920))
    readonly property real sizeK: Math.max(0.85, Math.min(1.3, height / 1080))
    function rel(i) { var n = wins.length; if (!painted || n < 2) return i - selected
                      var r = (((i - selected) % n) + n) % n; return r > n / 2 ? r - n : r }
    readonly property var slots: [ {x: 0, y: 0, w: 196, h: 432, r: 0}, {x: 272, y: 40, w: 130, h: 312, r: 2.5}, {x: 462, y: -84, w: 104, h: 250, r: 4.5},
                                   {x: 640, y: 22, w: 114, h: 274, r: 7}, {x: 806, y: -112, w: 88, h: 211, r: 9}, {x: 930, y: -20, w: 80, h: 192, r: 10},
                                   {x: 1060, y: -90, w: 76, h: 182, r: 11} ]      // the last one: where a card waits outside, not seen
    function slot(d) { var a = slots[Math.min(6, Math.abs(d))], sg = d < 0 ? -1 : 1
                       return {x: sg * a.x * spreadK, y: (a.y + (d < 0 ? -26 : 0) * (d === -1 || d === -3 ? 1 : -0.5)) * sizeK, w: a.w * sizeK, h: a.h * sizeK, r: sg * a.r} }
    readonly property point wellAt: Qt.point(width * 0.511, height * 0.822)
    // the light of a card's rim, the life in its border, its carved frame
    component Rim: ShaderEffect {
        anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
        visible: root.painted && opacity > 0
        fragmentShader: Qt.resolvedUrl("../shaders/glow-tint.frag.qsb")
        property var source
        property real gain
        property color glow: root.fire[0]
        property color hot: root.fire[1]
    }
    // The card-life shader lights a gold highlight traveling around the rim art, pops sparkles along it, and drifts a
    // nebula haze inside the hex (glow-only textures, so the interior never washes out).
    component Life: ShaderEffect {
        anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
        // extra sky above the texture canvas so the crown plume can bloom to full height (the shader remaps sampling via topExt)
        anchors.topMargin: -Math.round(parent.width * 0.66)
        property real topExt: Math.round(parent.width * 0.40) / Math.max(1, height)
        z: 2
        fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
        blending: true
        property real time: root.cardTime
        property real seed
        property real boost
        property real smokeAmp
        property real flash
        property real surge
        property real fireAmp: 1
        property real plumeAmp: !root.painted ? 1 : 0
        property color goldC: Theme.gold
        property color starC: root.fire[1]
        property color astralC: !root.painted ? Theme.astral : root.tones[1]
        property color crystalC: root.fire[0]
        property var rimTex
        property var maskTex
    }
    component Frame: ShaderEffect {
        anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
        visible: root.painted && opacity > 0; z: 1
        fragmentShader: Qt.resolvedUrl("../shaders/frame-tint.frag.qsb")
        property var source
        property color shade: root.tones[0]
        property color mid: root.tones[1]
    }
    component Art: Image {
        visible: false; anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.26)
        sourceSize: Qt.size(237, 456); mipmap: true; asynchronous: true
    }
    // The first opening after login is a longer show; any key ends it. The mark lies in the folder of this Hyprland
    // session, so reloading the shell does not bring the show back and a new login does.
    property bool firstShow: false
    readonly property string showMark: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/selene-switcher-shown"
    Process { running: true; command: ["test", "-e", root.showMark]; onExited: function(code) { root.firstShow = code !== 0 } }
    property bool slow: false
    readonly property int stagger: !painted ? 35 : slow ? 130 : 22
    readonly property int flyMs: !painted ? 300 : slow ? 850 : 190
    readonly property int birthMs: !painted ? 0 : slow ? 1500 : 430
    signal skipShow()
    function endShow() { if (!slow) return; slow = false; skipShow() }
    property real flare: 0          // the well flares as the comets leave it
    NumberAnimation { id: flareAnim; target: root; property: "flare"; from: 1; to: 0; duration: root.slow ? 2200 : 700; easing.type: Easing.OutCubic }
    property bool hintOn: true
    Timer { id: hintTimer; interval: 4500; onTriggered: root.hintOn = false }
    readonly property int scatter: 18      // how far each card of the crystal row hangs from the line
    property real skyTime: 0
    NumberAnimation on skyTime { from: 100; to: 36100; duration: 36000000; loops: Animation.Infinite; running: root.visible && Motion.on }
    readonly property real sceneTime: Motion.sceneTime(skyTime)      // for the scene behind the cards
    NumberAnimation on cardTime {
        from: 0; to: 628.3185; duration: 700000
        loops: Animation.Infinite
        running: root.visible && Motion.on
    }
    // open/close driver (prog 0=closed → 1=open), matching the disc family
    property real prog: 0
    Binding { target: Painted; property: "overTab"; value: root.painted && root.visible && root.prog >= 1 && root.screen ? root.screen.name : "" }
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
        ScriptAction { script: root.gone() }
    }
    // Hyprland answers "ok" but ignores a focus request while a surface holds the keyboard:
    // let go of it as soon as the closing starts, and ask for the window just after
    property bool leaving: false
    property var _goto: null
    Timer { id: gotoTimer; interval: 40; onTriggered: { if (root._goto) root._goto(); root._goto = null; if (root.recall) recallTimer.start() } }
    // The window that had the keyboard may be gone when nothing is chosen. Hyprland then only looks under the mouse, and
    // beside all windows none would have it: the last used one of the same space gets it (that may be a scratch space).
    property var from: null
    function lastOn(space) { return space ? mruOrdered().find(function(w) { var h = _handle(w); return !!h && h.workspace === space }) : undefined }
    PointerSense { id: ptr }
    // called again before the choice is handed over: that first. Closed after that call: it stays closed
    property bool recall: false
    Timer { id: recallTimer; interval: 80; onTriggered: if (root.recall) { root.recall = false; root.open() } }
    // exit choreography: cards sink/fade staggered under the eclipse (set before closeAnim)
    property bool closingCards: false
    function open() {
        if (!mruOrdered().length) return
        var back = closeAnim.running          // called back while leaving: on from what is seen
        closeAnim.stop(); eclipseGlow = 0; leaving = false; ptr.reset(); scope = "all"; held = true; heldTimer.stop(); bye = []
        ModalState.requestOpen("switcher")
        var h = _handle(ToplevelManager.activeToplevel); from = h ? h.workspace : null
        refresh(false)
        closingCards = false
        if (back) { openAnim.restart(); focusItem.forceActiveFocus(); return }
        slow = firstShow && painted && Config.switcherShow && Motion.on
        if (slow) { firstShow = false; Quickshell.execDetached(["touch", showMark]) }
        hintOn = true; hintTimer.restart(); if (Motion.on) flareAnim.restart()
        visible = true
        if (Motion.on) { prog = 0; openAnim.restart() } else prog = 1
        focusItem.forceActiveFocus()
    }
    function close() {
        recall = false
        if (closeAnim.running) return
        confirmHold.stop(); confirmPending = false
        ModalState.released("switcher")
        openAnim.stop(); leaving = true
        if (!_goto && !ToplevelManager.activeToplevel) goTo(lastOn(from) || lastOn(Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace))
        if (Motion.on) { closingCards = true; closeAnim.restart() }
        else { prog = 0; gone() }
    }
    function gone() { visible = false; deck = []; wins = []; selWin = null; winOf = ({}) }
    // The shortcut is also the key that goes on: with logo still held from the opening, Tab means "next".
    // Once logo was let go, the shortcut closes, and while the switcher leaves it calls it back.
    property bool held: false
    Timer { id: heldTimer; interval: 250; onTriggered: root.held = false }      // the last Tab may come after logo is let go: it goes round by a program
    function toggle() {
        if (confirmPending || gotoTimer.running || recallTimer.running) recall = true
        else if (!visible || closeAnim.running) open()
        else if (held) { endShow(); step(1) }
        else close()
    }
    property int way: 1            // the side the choice went to: 1 right, -1 left
    readonly property bool decided: confirmPending || leaving      // from here on neither wheel nor mouse changes the choice
    function choose(i) { if (decided) return; way = rel(i) < 0 ? -1 : 1; selected = i }
    function step(d) { if (decided || wins.length < 2) return; way = d; selected = (selected + d + wins.length) % wins.length }
    property real wheel: 0
    function roll(y) { wheel += y; while (Math.abs(wheel) >= 120) { var d = wheel > 0 ? -1 : 1; wheel += d * 120; step(d) } }
    // Wayland activate() does NOT cross workspaces on Hyprland (focus_on_activate off) — dispatch a real focus on the
    // window's address so the view follows the selection; activate() is the fallback.
    function goTo(w) {
        var h = w ? _handle(w) : null, address = h && h.address ? h.address : ""
        _goto = !w ? null : address ? function() { Workspaces.goWindow(address) }
                                    : function() { w.activate() }
        gotoTimer.restart()
    }
    function handOver() {
        var w = wins[selected], again = recall
        goTo(ToplevelManager.toplevels.values.indexOf(w) < 0 ? null : w); close()      // it may have ended meanwhile: then as if nothing was chosen
        recall = again
    }
    // confirm ceremony: the chosen crystal ERUPTS (rim flare + tall plume + spark
    // shower via the shader's flash path) for a beat before the focus lands
    signal confirmErupt()
    signal fly(int key)            // the comet of this card sets out
    property bool confirmPending: false
    Timer { id: confirmHold; interval: !root.painted ? 180 : 330; onTriggered: root.handOver() }
    function confirm() {
        if (decided) return
        if (Motion.on && wins.length) { confirmPending = true; confirmErupt(); confirmHold.restart() } else handOver()
    }

    IpcHandler { target: "switcher"; function toggle(): void { root.toggle() } }

    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "switcher" && root.visible) root.close()
        }
    }

    // the chosen window, set when list and choice both have changed: in between a neighbour would light up and the title turn
    property var selWin: null
    onSelectedChanged: selWin = wins[selected] || null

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
        Keys.onReleased: function(e) { if (logo(e.key)) heldTimer.restart() }
        function digit(e) { var at = e.nativeScanCode - 9; return e.key >= Qt.Key_0 && e.key <= Qt.Key_9 ? e.key - Qt.Key_0 : at >= 1 && at <= 10 ? at % 10 : -1 }      // the number row by its place: & é " on a Belgian keyboard
        function logo(k) { return k === Qt.Key_Super_L || k === Qt.Key_Super_R || k === Qt.Key_Meta }
        Keys.onPressed: function (e) {
            if (logo(e.key)) root.held = false
            root.endShow()
            if (root.confirmPending && e.key !== Qt.Key_Escape) { e.accepted = true; return }      // it is chosen
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { root.confirm(); e.accepted = true }
            else if (e.key === Qt.Key_Delete) { if (!e.isAutoRepeat) root.closeSelected(); e.accepted = true }
            else if (e.key === Qt.Key_M) { root.setScope("monitor"); e.accepted = true }
            else if (e.key === Qt.Key_W) { root.setScope("workspace"); e.accepted = true }
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left || e.key === Qt.Key_Tab && (e.modifiers & Qt.ShiftModifier)) { root.step(-1); e.accepted = true }
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) { root.step(1); e.accepted = true }
            else if (digit(e) > 0) {
                var k = digit(e) - 1
                if (k < root.wins.length) { root.choose(k); root.confirm() }
                e.accepted = true
            }
        }

        // ── baked panorama — deep violet abyss with the milky river, star field
        // and gold anchor flares (switcher-sky.png); slight pointer parallax with
        // overscan margins so the drift never exposes an edge ──
        Item {
            anchors.fill: parent
            anchors.margins: -14
            visible: !root.painted      // the painted sky covers it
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
                anchors.fill: parent; active: !root.painted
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
                visible: !root.painted && Config.skyImage("switcher").toString().indexOf("switcher-sky.png") >= 0
                source: root.painted ? "" : Config.assetUrl("switcher/galaxy-arms.png")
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
                    loops: Animation.Infinite; running: root.visible && Motion.on && !root.painted }
            }
        }
        // user-adjustable tint over the panorama (Settings ▸ Surfaces ▸ Ciels) — uniform
        // colour, so it doesn't need the parallax transform; margins match the overscan.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -14
            color: Config.switcherSkyTint
            opacity: Config.switcherSkyTintAmount
            visible: !root.painted && opacity > 0.005
        }
        // scrim — settles the panorama + shared nebula so the cards read clean;
        // also the click-away / wheel-cycle surface
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.016, 0.02, 0.06, 0.22)
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
                onWheel: function(w) { root.roll(w.angleDelta.y) }
            }
        }

        Lighter {
            anchors.fill: parent; visible: root.painted
            // the living sky
            ShaderEffect {
                anchors.fill: parent
                visible: root.painted
                fragmentShader: Qt.resolvedUrl("../shaders/arcanum-sky.frag.qsb")
                property real time: root.sceneTime
                property size res: Qt.size(width, height)
                property point par: Qt.point(parX, parY)
                property real parX: ModalState.parX * 5
                property real parY: ModalState.parY * 4
                Behavior on parX { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                Behavior on parY { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                property color skyTop: root.skyc[0]
                property color skyLow: root.skyc[1]
                property color haze: root.skyc[2]
                property color aurA: root.skyc[3]
                property color aurB: root.skyc[4]
                property color gold: Theme.gold
                MouseArea { anchors.fill: parent; onClicked: root.close(); onWheel: function(w) { root.roll(w.angleDelta.y) } }
            }
            // the painted cloud sea, turning slowly
            Image { id: seaSrc; visible: false; source: Quickshell.shellPath("assets/painted/sea.png"); asynchronous: true }
            ShaderEffect {
                visible: root.painted
                anchors.horizontalCenter: parent.horizontalCenter
                // the middle of the swirl keeps its place on every screen shape; a wide screen sees it flatter
                y: root.height * 0.802 - height * centre.y
                width: root.width * 1.06; height: Math.min(width * 640 / 1536, root.height * 0.785)
                fragmentShader: Qt.resolvedUrl("../shaders/painted-sea.frag.qsb")
                property var source: seaSrc
                property real phase: (root.sceneTime / 26) % 1
                property real twist: 0.55
                property real squash: 0.62
                property real strength: 0.92
                property point centre: Qt.point(0.51, 0.45)
                property color shade: root.tones[0]
                property color mid: root.tones[1]
                property color light: root.tones[2]
                transform: Translate { x: -ModalState.parX * 5; Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } } }
            }
            // what lies in the heart of the clouds
            ShaderEffect {
                visible: root.painted
                width: 600 * root.sizeK; height: width / ratio
                x: root.wellAt.x - width / 2 - ModalState.parX * 5; y: root.wellAt.y - height * 0.62
                fragmentShader: Qt.resolvedUrl("../shaders/cloud-heart.frag.qsb")
                property real time: root.sceneTime
                property real flare: root.flare
                property real ratio: 1.5
                property color deep: root.skyc[0]
                property color mid: root.tones[1]
                property color light: root.tones[2]
                property color glow: root.fire[0]
                property color hot: root.fire[1]
            }
            Repeater {      // solid planets, each turning; the far ones sink into the sky
                // d = globe size, t = turn time (s), far = 0..1
                model: [ {x: 0.205, y: 0.93, d: 250, v: 1.0, far: 0.0, t: 260, tilt: 0.35},
                         {x: 0.845, y: 0.77, d: 124, v: 0.6, far: 0.1, t: 200, tilt: -0.42},
                         {x: 0.735, y: 0.875, d: 40, v: 0.4, far: 0.0, t: 190, tilt: 0.2},
                         {x: 0.115, y: 0.32, d: 46, v: 0.3, far: 0.45, t: 220, tilt: 0.1} ]
                ShaderEffect {
                    required property var modelData
                    required property int index
                    visible: root.painted
                    width: modelData.d * ext; height: width
                    x: root.width * modelData.x - width / 2 - ModalState.parX * 16 * modelData.v + Math.sin(root.sceneTime * 0.045 + index * 1.7) * 60 * modelData.v
                    y: root.height * modelData.y - width / 2 - ModalState.parY * 10 * modelData.v + Math.cos(root.sceneTime * 0.06 + index * 2.3) * 14 * modelData.v
                    fragmentShader: Qt.resolvedUrl("../shaders/dark-world.frag.qsb")
                    property real sz: width
                    property real ext: 1.3
                    property real turn: root.sceneTime * 6.2831853 / modelData.t
                    property real seed: 3.7 + index * 5.3
                    property real tilt: modelData.tilt
                    property real dist: modelData.far
                    property color deep: root.skyc[0]
                    property color body: Qt.darker(root.tones[1], 1.25)
                    property color lit: root.tones[2]
                    property color glow: root.skyc[2]
                }
            }
            ShaderEffect {      // mist in front of the planets
                visible: root.painted
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.24
                fragmentShader: Qt.resolvedUrl("../shaders/mist.frag.qsb")
                property real time: root.sceneTime
                property real ratio: width / height
                property color mid: root.tones[1]
                property color light: root.tones[2]
            }
        }
        Image { id: waterSrc; visible: false; source: Quickshell.shellPath("assets/painted/water.png"); asynchronous: true }

        // ── scene decor (the sky of the card collection): violet nebula bowl
        // along the bottom, dusk-lit worlds hugging the edges behind the cards ──
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: root.width * 1.1; height: width * 0.3
            visible: !root.painted
            source: root.painted ? "" : Config.assetUrl("switcher/horizon.png")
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
                visible: !root.painted
                width: modelData.w; height: width * 0.615
                x: root.width * modelData.fx - width / 2
                y: root.height * modelData.fy - height / 2
                source: root.painted ? "" : Config.assetUrl("switcher/" + modelData.src)
                opacity: modelData.o
                smooth: true; asynchronous: true
                transform: Translate {
                    property real p: 0
                    x: -ModalState.parX * 8
                    y: Math.sin(p + index * 2.6) * 6 - ModalState.parY * 5
                    Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                    NumberAnimation on p { from: 0; to: 6.2831853; duration: 18000 + index * 5000
                        loops: Animation.Infinite; running: root.visible && Config.animations && !root.painted }
                }
            }
        }
        Repeater {
            // small distant worlds, low on the right (the big spheres are now clouds)
            model: [ {fx: 0.62, fy: 0.92, r: 110, o: 0.90}, {fx: 0.71, fy: 0.86, r: 60, o: 0.85} ]
            Image {
                required property var modelData
                required property int index
                visible: !root.painted
                width: modelData.r; height: width
                x: root.width * modelData.fx - width / 2
                y: root.height * modelData.fy - width / 2
                source: root.painted ? "" : Config.assetUrl("switcher/world.png")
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
                        loops: Animation.Infinite; running: root.visible && Config.animations && !root.painted }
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
                visible: !root.painted
                sourceSize: Qt.size(16, 16)
                width: 5 + (index % 3) * 2; height: width
                property real ph: 0
                x: root.width  * ((index * 0.618034) % 1) + Math.sin(ph + index * 2.4) * 22
                y: root.height * ((index * 0.381966 + 0.07) % 0.85) + Math.cos(ph + index) * 16
                opacity: 0.25 + 0.5 * Math.abs(Math.sin(ph + index * 1.3))
                NumberAnimation on ph { from: 0; to: 6.2831853; duration: 12000 + (index % 5) * 2600
                    loops: Animation.Infinite; running: root.visible && Motion.on && !root.painted }
            }
        }

        // ── golden orbit arcs — thin elliptical sweeps bowing behind the card row
        // (the collection scene's orbit lines). Static geometry rendered once into
        // a cached layer; the parallax only moves the picture. ──
        Item {
            id: orbitArcs
            visible: !root.painted
            anchors.fill: parent
            layer.enabled: true
            transform: Translate {
                // mid-depth plane: between the sky (×4/3) and the horizon (×5)
                x: -ModalState.parX * 6
                y: -ModalState.parY * 3.5
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 140 } }
                Behavior on y { enabled: Motion.on; NumberAnimation { duration: 140 } }
            }
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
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
                    visible: !root.painted && p > 0.01 && p < 0.99
                    opacity: Math.sin(Math.PI * Math.max(0, Math.min(1, p))) * 0.9
                    Image {
                        anchors.fill: parent
                        source: Config.assetUrl("switcher/mote.png")
                        sourceSize: Qt.size(16, 16)
                        smooth: true
                    }
                    NumberAnimation { id: arcFlight; target: arcPulse; property: "p"; from: 0; to: 1; duration: 2600 }
                    Timer {
                        running: root.visible && Motion.on && !root.painted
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
            id: titleCol
            anchors.horizontalCenter: parent.horizontalCenter
            y: !root.painted ? parent.height / 2 - 296 : root.midY + 216 * root.sizeK + 14
            spacing: 4
            // the title comes with its card, not before it
            property real showP: 1
            opacity: !root.painted ? 1 : showP
            SequentialAnimation { id: titleIn
                PauseAnimation { duration: root.flyMs + root.birthMs * 0.45 }
                NumberAnimation { target: titleIn.parentCol; property: "showP"; to: 1; duration: root.birthMs * 0.4 }
                property var parentCol: titleCol }
            Connections { target: root
                function onVisibleChanged() { titleIn.stop(); titleEnd.stop(); titleCol.showP = root.visible && Motion.on ? 0 : 1; if (root.visible && Motion.on) titleIn.restart() }
                function onSkipShow() { titleIn.stop(); titleEnd.restart() } }
            NumberAnimation { id: titleEnd; target: titleCol; property: "showP"; to: 1; duration: 180 }
            // another card in the middle: the old words leave, the new ones come from the side one went to
            readonly property string nowTitle: root.selWin ? (root.selWin.title || root.selWin.appId || Config.t("switcher.windowTitleFallback")) : ""
            readonly property string nowApp: root.selWin ? (root.selWin.appId || "—").toUpperCase() : ""
            property var of: null
            property string title: ""
            property string app: ""
            property real turnP: 1
            property real aside: 0
            onNowTitleChanged: words()
            onNowAppChanged: words()
            function words() {
                if (!root.selWin) return                                                 // leaving: they stay
                if (root.selWin !== of && root.visible && Motion.on && title !== "") turn.restart(); else if (!turn.running) take()
            }
            function take() { of = root.selWin; title = nowTitle; app = nowApp }
            SequentialAnimation { id: turn
                NumberAnimation { target: titleCol; property: "turnP"; to: 0; duration: 80; easing.type: Easing.InCubic }
                ScriptAction { script: { titleCol.take(); titleCol.aside = 14 * root.way } }
                ParallelAnimation {
                    NumberAnimation { target: titleCol; property: "turnP"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { target: titleCol; property: "aside"; to: 0; duration: 180; easing.type: Easing.OutCubic } } }
            transform: Translate { x: titleCol.aside }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter; opacity: titleCol.turnP
                width: root.width * (!root.painted ? 0.7 : 0.36); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: titleCol.title
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(!root.painted ? 36 : 30); font.weight: Theme.serifTitleWeight
            }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter; opacity: titleCol.turnP
                text: titleCol.app
                color: !root.painted ? Theme.tint(Theme.cyan, 0.7) : root.tones[2]; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 2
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
                visible: !root.painted      // still the source of the card tips' geometry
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
                function tipY(i) { return 130 + 24 + Math.sin(i * 2.3) * root.scatter + arcYFor(i) + (i === root.selected ? -12 : 0) - 2 }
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
                    NumberAnimation { target: filaments; property: "opacity"; to: 1; duration: Motion.pace(260); easing.type: Easing.OutCubic }
                }
                Component.onCompleted: requestPaint()
            }
            Item {
                id: cardRow
                height: parent.height
                // offset so the SELECTED card centre sits at screen centre
                x: root.painted ? rowWrap.width / 2 : rowWrap.width / 2 - (root.selected * rowWrap.spacing) - 75
                Behavior on x { enabled: Motion.on; SpringAnimation { spring: 3.0; damping: 0.3; epsilon: 0.3 } }

                Repeater {
                    model: ScriptModel { values: root.deck }
                    delegate: Item {
                        id: card
                        readonly property int key: modelData
                        readonly property int seed: key % 24
                        readonly property var win: root.winOf[key]
                        readonly property int here: root.wins.indexOf(win)
                        readonly property bool gone: here < 0         // its window has closed: it turns to dust where it hangs
                        property int at: 0                            // its last place in the list
                        property string title: ""                     // its last words
                        property string app: ""
                        function look() { if (gone) return; at = here; if (win) { title = win.title || ""; app = win.appId || "" } }
                        onHereChanged: look()
                        Connections { target: card.gone ? null : card.win; function onTitleChanged() { card.look() } function onAppIdChanged() { card.look() } }
                        onGoneChanged: if (gone) { keep(); appear.stop(); burstAnim.restart() } else { burstAnim.stop(); mend.restart() }
                        NumberAnimation { id: mend; target: card; property: "burstP"; to: 0; duration: 200; easing.type: Easing.OutCubic }
                        readonly property bool sel: !gone && win === root.selWin
                        readonly property bool bye: root.bye.indexOf(win) >= 0      // asked to close
                        onByeChanged: if (bye) cardShot.scheduleUpdate()
                        property bool still: false                                  // the last picture stays, and becomes dust with the card
                        function keep() { if (bye && cardShot.taken) still = true }
                        readonly property var hypr: gone ? null : root._handle(win)
                        property bool urgent: hypr !== null && hypr.urgent === true
                        // overflow handling: only the neighbourhood of the selection is
                        // rendered/animated; the rest waits off-stage (cheap with many windows)
                        // `rel` = where it hangs, `goal` = where it should. List and choice change one after the other: follow when both have.
                        property int rel: 0
                        readonly property int goal: root.rel(at)
                        onGoalChanged: Qt.callLater(follow)
                        property int side: 1
                        property bool leap: false
                        function put(r) { leap = true; rel = r; leap = false }
                        function follow() {
                            if (!root || gone) return                // called later: the card may be no more
                            var n = root.wins.length, d = goal - rel
                            if (outwards.running) { if (goal * rel >= 0) { outwards.stop(); rel = goal; inwards.restart() } return }      // back again before it was out
                            if (!d) return
                            if (Math.abs(d) * 2 > n) d -= Math.sign(d) * n
                            // from one end to the other: out at this end, in at the other, never across the screen
                            if (settled && Math.abs(goal - rel) > 1 && goal * rel < 0) { side = Math.sign(d); rel += side; outwards.restart() }
                            else rel = goal
                        }
                        property real roundP: 1
                        SequentialAnimation { id: outwards
                            NumberAnimation { target: card; property: "roundP"; to: 0; duration: 120; easing.type: Easing.InCubic }
                            ScriptAction { script: { card.put(card.goal - card.side); card.rel = card.goal; inwards.restart() } } }
                        NumberAnimation { id: inwards; target: card; property: "roundP"; to: 1; duration: Motion.pace(260); easing.type: Easing.OutCubic }
                        // the small name leaves at once and comes when its card has arrived; the chosen one has the large title
                        readonly property bool named: !sel && dist <= 4
                        property real nameP: 1
                        onRelChanged: if (settled) nameAnim.restart()
                        onNamedChanged: if (settled) nameAnim.restart(); else nameP = named ? 1 : 0
                        SequentialAnimation { id: nameAnim
                            NumberAnimation { target: card; property: "nameP"; to: 0; duration: 90 }
                            PauseAnimation { duration: Motion.pace(170) }
                            NumberAnimation { target: card; property: "nameP"; to: card.named ? 1 : 0; duration: 200 } }
                        // 0 → 1: from a card in the row to the chosen one, for everything that shines
                        property real selP: sel ? 1 : 0
                        Behavior on selP { enabled: card.settled; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                        readonly property var place: root.slot(rel)
                        readonly property int dist: Math.abs(rel)
                        z: !root.painted ? 0 : gone ? 11 : 10 - dist
                        // the middle of the card moves, its corner is only worked out from it (animating the corner
                        // while the size also changes starts the movement again at every frame)
                        property real cx: place.x
                        property real cy: place.y
                        readonly property bool settled: Motion.on && root.visible && root.painted && launchP >= 1 && !leap      // it can be seen: from here on it glides
                        Behavior on cx { enabled: card.settled; NumberAnimation { duration: Motion.pace(340); easing.type: Easing.OutCubic } }
                        Behavior on cy { enabled: card.settled; NumberAnimation { duration: Motion.pace(340); easing.type: Easing.OutCubic } }
                        x: !root.painted ? at * 140 + (at > root.selected ? 46 : 0) : cx - width / 2
                        y: !root.painted ? 0 : root.midY - rowWrap.y + cy - height / 2
                        Behavior on x { enabled: Motion.on && root.visible && !root.painted; NumberAnimation { duration: Motion.pace(360); easing.type: Easing.OutCubic } }
                        property real nearP: dist <= 4 ? 1 : 0          // the outermost has no fire and no picture
                        Behavior on nearP { enabled: card.settled; NumberAnimation { duration: Motion.pace(220) } }
                        readonly property bool near: nearP > 0
                        visible: dist <= (root.painted ? 6 : 5)
                        // sweeping collection arc — neighbours rise and tilt away from the
                        // focused card (ease-out sine, saturating at ±4 so far cards level off).
                        // Mirrored EXACTLY by filaments.arcYFor() — keep the two in sync.
                        readonly property real arcT: Math.max(-4, Math.min(4, at - root.selected)) / 4
                        readonly property real arcY: -74 * Math.sin(Math.abs(arcT) * Math.PI / 2)
                        readonly property real arcRot: arcT * 5.5
                        width: root.painted ? place.w : sel ? 150 : 104
                        height: root.painted ? frameArea.height : 400
                        Behavior on width { enabled: !root.painted ? Motion.on : card.settled; NumberAnimation { duration: Motion.pace(340); easing.type: Easing.OutCubic } }

                        // staggered rise-in on open: each crystal floats up from the deep,
                        // settling with a slight overshoot (35 ms per step from the focused card)
                        property real riseP: 1
                        property real entry: 0
                        property real launchP: 1    // 0→1 launch-streak flight (card hidden until it lands)
                        property real flashP: 0     // 1→0 landing rim flare (card-life shader)
                        property real surgeP: 1     // 0→1 one-shot selection wave lapping the rim
                        property real eruptP: 0     // confirm ceremony — the chosen crystal erupts
                        NumberAnimation { id: surgeAnim; target: card; property: "surgeP"; from: 0; to: 1
                                          duration: Motion.pace(600); easing.type: Easing.OutQuad }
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
                            function onConfirmErupt() { if (card.sel) eruptAnim.restart(); else if (root.painted && card.dist <= 5) burstAnim.restart() }
                        }
                        property real birthP: 1     // 0→1 star, white light, uncovering
                        property real burstP: 0     // 0→1 blown into dust when another card is chosen
                        SequentialAnimation { id: burstAnim
                            PauseAnimation { duration: Math.max(0, card.dist - 1) * 45 }
                            NumberAnimation { target: card; property: "burstP"; from: 0; to: 1; duration: Motion.pace(560) } }
                        Connections {
                            target: root
                            function onSkipShow() { appear.stop(); card.launchP = 1; card.revealed = true; rise.restart() }      // on from what is seen, only quickly
                        }
                        property bool revealed: false        // gates the art-window reveal
                        property real depth: sel ? 1.0 : 0.96   // focused card steps forward
                        Behavior on depth { enabled: Motion.on; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        scale: (0.92 + 0.08 * entry) * depth * (1 + 0.06 * eruptP)
                        property real shade: root.painted && dist > 5 ? 0 : sel ? 1 : Math.max(0.15, 1 - (!root.painted ? 0.18 : 0.05) * Math.max(0, dist - 1))
                        Behavior on shade { enabled: card.settled; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                        opacity: roundP * entry * shade
                        transform: Translate { y: card.riseP * 46 }
                        Component.onCompleted: { look(); rel = goal; appear.start() }
                        Connections {
                            target: root
                            function onVisibleChanged() { if (root.visible) appear.restart() }
                            // reverse choreography: sink back into the deep, near cards first
                            function onClosingCardsChanged() {
                                if (root.closingCards) { appear.stop(); depart.restart(); return }
                                depart.stop()                                                    // called back: on from what is seen, only dust and what was not there yet comes anew
                                if (card.launchP < 1 || card.burstP > 0) appear.restart(); else rise.restart()
                            }
                        }
                        ParallelAnimation { id: rise
                            NumberAnimation { target: card; property: "birthP"; to: 1; duration: root.birthMs * (1 - card.birthP) }
                            NumberAnimation { target: card; property: "entry"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                            NumberAnimation { target: card; properties: "riseP,flashP,eruptP"; to: 0; duration: 200; easing.type: Easing.OutCubic }
                        }
                        SequentialAnimation {
                            id: appear
                            // launch ceremony: the streak (drawn by launchStreaks in rowWrap,
                            // reading this card's launchP) flies for 300ms, THEN the crystal
                            // condenses where it landed, flaring the rim (flashP → shader)
                            ScriptAction { script: { card.riseP = 1; card.entry = 0; card.revealed = false
                                                     card.launchP = Motion.on ? 0 : 1; card.flashP = 0; card.eruptP = 0; card.nameP = card.named ? 1 : 0
                                                     root.fly(card.key)
                                                     burstAnim.stop(); card.burstP = 0; card.birthP = root.painted && Motion.on ? 0 : 1 } }
                            PauseAnimation { duration: card.dist * root.stagger }
                            NumberAnimation { target: card; property: "launchP"; to: 1
                                              duration: Motion.on ? root.flyMs : 0; easing.type: Easing.InQuad }
                            ScriptAction { script: if (root.painted) { card.riseP = 0; card.entry = 1; card.revealed = true } }
                            ParallelAnimation {
                                NumberAnimation { target: card; property: "birthP"; to: 1; duration: root.birthMs }
                                NumberAnimation { target: card; property: "riseP"; to: 0; duration: Motion.pace(420); easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                                NumberAnimation { target: card; property: "entry"; to: 1.0; duration: Motion.pace(320); easing.type: Easing.OutCubic }
                                SequentialAnimation {
                                    ScriptAction { script: card.flashP = Motion.on ? 1 : 0 }
                                    NumberAnimation { target: card; property: "flashP"; to: 0; duration: Motion.pace(400); easing.type: Easing.OutCubic }
                                }
                            }
                            ScriptAction { script: card.revealed = true }
                        }
                        SequentialAnimation {
                            id: depart
                            PauseAnimation { duration: Math.min(card.dist, 4) * 18 }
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
                            y: root.painted ? 0 : 24 + Math.sin(card.at * 2.3) * root.scatter + card.arcY + (card.sel ? -12 : 0)
                            Behavior on y { enabled: Motion.on; NumberAnimation { duration: !root.painted ? 280 : 340; easing.type: Easing.OutCubic } }
                            // outward tilt along the arc (the collection wall's fanned cards)
                            rotation: root.painted ? card.place.r : card.arcRot
                            Behavior on rotation { enabled: !root.painted ? Motion.on : card.settled; NumberAnimation { duration: !root.painted ? 280 : 340; easing.type: Easing.OutCubic } }
                            width: parent.width
                            height: root.painted ? card.place.h : card.sel ? 330 : 250
                            Behavior on height { enabled: !root.painted ? Motion.on : card.settled; NumberAnimation { duration: !root.painted ? 280 : 340; easing.type: Easing.OutCubic } }
                            // slow individual bob + a whisper of rotational sway — the cards
                            // breathe and drift as a loose constellation (one shared phase)
                            transform: [
                                Translate {
                                    id: cardBob
                                    property real p: 0
                                    y: Math.sin(p + card.seed * 1.7) * 5
                                    NumberAnimation on p { from: 0; to: 6.2831853; duration: 5200 + (card.seed % 4) * 900
                                        loops: Animation.Infinite; running: root.visible && card.near && Motion.on }
                                },
                                Rotation {
                                    id: cardSway
                                    origin.x: frameArea.width / 2; origin.y: frameArea.height / 2
                                    angle: Math.sin(cardBob.p + card.seed * 2.6 + 1) * 0.8      // whole turns of p only, or the card snaps when p starts again
                                }
                            ]

                            // fire round the whole card
                            ShaderEffect {
                                visible: root.painted && card.near && root.visible; opacity: card.nearP
                                x: -0.5 * parent.width; y: -1.2 * parent.width
                                width: 2 * parent.width; height: parent.height + 1.55 * parent.width
                                fragmentShader: Qt.resolvedUrl("../shaders/card-fire.frag.qsb")
                                property real time: root.cardTime
                                property real seed: 1 + card.seed
                                property real hh: parent.height / Math.max(1, parent.width) / 2
                                property real tall: (0.62 + 0.33 * card.selP) * (1 + 0.45 * card.eruptP)
                                property real power: (0.72 + 0.28 * card.selP) * (1 + 0.35 * card.eruptP)
                                property point org: Qt.point(1.0, 1.2 + hh)
                                property point span: Qt.point(2.0, 2 * hh + 1.55)
                                property color deep: root.tones[1]
                                property color glow: root.fire[0]
                                property color hot: root.fire[1]
                            }
                            // radiant backglow behind the chosen crystal — rides the card-life
                            // clock; gated through card.depth (animated 0.96→1 on selection) so
                            // it fades in with the card's step forward instead of popping
                            Image {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.45)
                                id: haloImg; visible: !root.painted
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
                                source: root.painted ? "" : Config.assetUrl("switcher/crystal-card.png")
                                fillMode: Image.Stretch
                                sourceSize: Qt.size(237, 456)
                                smooth: true; mipmap: true; asynchronous: true
                                opacity: root.painted ? 0 : card.sel ? 0 : 1
                                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220) } }
                            }
                            Image {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)
                                source: root.painted ? "" : Config.assetUrl("switcher/crystal-card-focused.png")
                                fillMode: Image.Stretch
                                sourceSize: Qt.size(237, 456)
                                smooth: true; mipmap: true; asynchronous: true
                                opacity: root.painted ? 0 : card.sel ? 1 : 0
                                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220) } }
                            }
                            // the glow round the card in the preset's fire colour
                            ShaderEffect {
                                anchors.fill: parent; anchors.margins: -Math.round(parent.width * 0.45)
                                visible: root.painted; opacity: haloImg.opacity * 0.8
                                fragmentShader: Qt.resolvedUrl("../shaders/glow-tint.frag.qsb")
                                property var source: haloImg
                                property real gain: 1.0
                                property color glow: root.fire[0]
                                property color hot: root.fire[1]
                            }
                            // what shines on a card is there twice, for a card in the row and for the chosen one: one goes over into the other
                            Rim { source: rimSrc; gain: 0.9; opacity: 1 - card.selP }
                            Rim { source: rimSel; gain: 1.25; opacity: card.selP }
                            // painted water behind the glass
                            ShaderEffect {
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)
                                visible: root.painted && card.near && root.visible; opacity: card.nearP
                                fragmentShader: Qt.resolvedUrl("../shaders/painted-water.frag.qsb")
                                property var source: waterSrc
                                property var maskTex: card.selP > 0.5 ? maskSel : maskSrc
                                property real time: root.cardTime
                                property real seed: card.seed
                                property real strength: 0.88 + 0.07 * card.selP
                                property color shade: root.tones[0]
                                property color mid: root.tones[1]
                                property color light: root.tones[2]
                            }
                            // living border + inner haze. Every near card is alive; the chosen one is loudest.
                            Art { id: rimSrc; source: Config.assetUrl("switcher/crystal-rim.png") }
                            Art { id: rimSel; source: Config.assetUrl("switcher/crystal-rim-focused.png") }
                            Art { id: maskSrc; source: Config.assetUrl("switcher/crystal-mask.png") }
                            Art { id: maskSel; source: Config.assetUrl("switcher/crystal-mask-focused.png") }
                            Life {
                                visible: card.near && root.visible && opacity > 0; opacity: card.nearP * (1 - card.selP)
                                rimTex: rimSrc; maskTex: maskSrc; seed: card.seed; surge: card.surgeP; boost: 0.4; smokeAmp: 1.0
                                flash: Math.max(card.flashP, card.eruptP * 1.6)
                            }
                            Life {
                                visible: root.visible && opacity > 0; opacity: card.nearP * card.selP
                                rimTex: rimSel; maskTex: maskSel; seed: card.seed; surge: card.surgeP; boost: 1.0; smokeAmp: 0.8
                                flash: Math.max(card.flashP, card.eruptP * 1.6)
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
                            Binding { target: prevLoader.item; property: "win"; value: card.win; when: prevLoader.status === Loader.Ready }
                            Binding { target: prevLoader.item; property: "sel"; value: card.sel && !card.bye && !sizing.on; when: prevLoader.status === Loader.Ready }
                            Binding { target: prevLoader.item; property: "revealed"; value: card.revealed; when: prevLoader.status === Loader.Ready }
                            Binding { target: prevLoader.item; property: "dim"; value: card.sel ? 1.0 : 0.78; when: prevLoader.status === Loader.Ready }
                            Binding {
                                target: prevLoader.item; property: "maskUrl"
                                value: Config.assetUrl(card.sel ? "switcher/crystal-mask-focused.png" : "switcher/crystal-mask.png")
                                when: prevLoader.status === Loader.Ready
                            }
                            // the carved frame round the glass, over the preview and under the fire
                            Frame { source: frameImg; opacity: Math.min(1, 2 - 2 * card.selP) }      // one of them always covers
                            Frame { source: frameSel; opacity: Math.min(1, 2 * card.selP) }
                            Image {
                                id: frameImg
                                anchors.fill: parent
                                anchors.margins: -Math.round(parent.width * 0.26)
                                visible: false
                                source: root.painted ? Quickshell.shellPath("assets/painted/frame.png") : ""
                                fillMode: Image.Stretch; smooth: true; mipmap: true; asynchronous: true
                                z: 1
                            }
                            Image {
                                id: frameSel
                                anchors.fill: frameImg
                                visible: false
                                source: root.painted ? Quickshell.shellPath("assets/painted/frame-focused.png") : ""
                                fillMode: Image.Stretch; smooth: true; mipmap: true; asynchronous: true
                            }
                            property bool artShown: prevLoader.item ? prevLoader.item.showing : false
                            onArtShownChanged: if (!artShown) card.keep()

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
                                color: Theme.panelFill
                                border.color: card.urgent ? Theme.rose : Theme.tint(Theme.gold, 0.6); border.width: 1
                                z: 3
                                Text { textFormat: Text.PlainText
                                    id: wsTxt
                                    anchors.centerIn: parent
                                    readonly property var ws: card.hypr ? card.hypr.workspace : null
                                    text: !ws ? "" : ws.id > 0 ? ws.id : /^special/.test(ws.name) ? "✦" : ws.name.substring(0, 6)      // the star of put away windows, as in the launcher
                                    color: card.urgent ? Theme.rose : Theme.gold
                                    font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10); font.weight: Font.Bold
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
                                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutBack } }
                                x: parent.width - width + 12
                                y: parent.height * 0.26
                                width: badgeTxt.implicitWidth + 14; height: 17; radius: 2
                                rotation: -12
                                color: Theme.gold
                                border.color: Theme.tint(Theme.moonstone, 0.9); border.width: 1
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
                                    property real px: 0.18 + ((card.seed * 53 + index * 97) % 64) / 100
                                    property real py: 0.20 + ((card.seed * 31 + index * 71) % 58) / 100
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
                                color: card.sel ? "#ffffff" : Theme.tint(Theme.starlight, 0.9)
                                font.pixelSize: card.sel ? 14 : 10
                                Connections { target: card; function onSelChanged() { if (card.sel && Motion.on) glintPop.restart() } }
                                SequentialAnimation {
                                    id: glintPop
                                    NumberAnimation { target: tipGlint; property: "scale"; to: 2.1; duration: 110; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: tipGlint; property: "scale"; to: 1.0; duration: Motion.pace(260); easing.type: Easing.OutBack }
                                }
                                SequentialAnimation on opacity {
                                    running: root.visible && Motion.on; loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 1100 + (card.seed % 3) * 500; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0;  duration: 1100 + (card.seed % 3) * 500; easing.type: Easing.InOutSine }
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
                                    y: frameArea.height * (0.10 + index * 0.26) + Math.cos(ph + index) * 10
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
                                visible: !root.painted
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height * 0.10
                                width: card.sel ? 22 : 16; height: width
                                source: Qt.resolvedUrl("../assets/" + root.sigilFor(card.app || "unknown"))
                                opacity: card.sel ? 0.95 : 0.7; smooth: true
                            }

                            // app icon — crystal heart normally; shrinks to a badge on the
                            // bottom scrim once the window capture shows through
                            Image {
                                id: heartIcon
                                z: 3
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (frameArea.artShown ? parent.height * (root.painted ? 0.852 : 0.86) : parent.height * 0.5) - height / 2
                                width: frameArea.artShown ? 26 : (card.sel ? 64 : 40); height: width
                                Behavior on y { enabled: Motion.on && !root.painted; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                                source: {
                                    var e = DesktopEntries.heuristicLookup(card.app)
                                    return (e && e.icon) ? Config.iconUrl(e.icon) : ""
                                }
                                fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
                                visible: status === Image.Ready
                                Behavior on width { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                            }
                            Text { textFormat: Text.PlainText
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height * 0.5 - height / 2
                                visible: heartIcon.status !== Image.Ready && !frameArea.artShown
                                text: (card.app.split(".").pop() || "?").substring(0, 1).toUpperCase()
                                color: Theme.crystalEdge
                                font.pixelSize: card.sel ? 48 : 26; font.family: Theme.fontSerif
                            }
                        }

                        // arrival and dust, drawn from the finished card (room for fire: sides, top, bottom)
                        ShaderEffectSource {
                            id: cardShot
                            readonly property real u: frameArea.width
                            readonly property bool busy: root.painted && (card.birthP < 1 || card.burstP > 0 || card.bye || card.still)      // still: its window is no more, bye does not find it
                            sourceItem: busy ? frameArea : null; hideSource: busy; visible: false
                            live: !card.still
                            property bool taken: false
                            onScheduledUpdateCompleted: taken = true
                            sourceRect: Qt.rect(-0.5 * u, -1.2 * u, 2 * u, frameArea.height + 1.55 * u)
                            width: 2 * u; height: frameArea.height + 1.55 * u
                        }
                        ShaderEffect {
                            visible: cardShot.busy
                            width: cardShot.width; height: cardShot.height
                            x: frameArea.x - 0.5 * cardShot.u; y: frameArea.y - 1.2 * cardShot.u + cardBob.y
                            transform: Rotation { origin.x: cardShot.u; origin.y: 1.2 * cardShot.u + frameArea.height / 2; angle: frameArea.rotation + cardSway.angle }
                            fragmentShader: Qt.resolvedUrl("../shaders/card-birth.frag.qsb")
                            property var source: cardShot
                            property real birth: card.birthP
                            property real burst: card.burstP
                            property real seed: 3.1 + card.seed * 2.7
                            property real hh: frameArea.height / Math.max(1, frameArea.width) / 2
                            property point org: Qt.point(1.0, 1.2 + hh)
                            property point span: Qt.point(2.0, 2 * hh + 1.55)
                            readonly property real len: Math.max(1, Math.hypot(card.place.x, card.place.y))
                            property point dir: Qt.point(card.place.x / len, card.place.y / len)
                            property color deep: root.tones[1]
                            property color glow: root.fire[0]
                            property color hot: root.fire[1]
                        }
                        // name beneath the crystal — white, soft-shadowed (collection style)
                        Text { textFormat: Text.PlainText
                            anchors.top: frameArea.bottom; anchors.topMargin: 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 130; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: (root.painted ? card.title || card.app : card.app || card.title) || Config.t("switcher.shardLabelFallback")
                            wrapMode: !root.painted ? Text.NoWrap : Text.Wrap; maximumLineCount: !root.painted ? 1 : 2
                            opacity: (card.sel ? 1 : Math.max(!root.painted ? 0.35 : 0.7, 1 - 0.12 * card.dist)) * Math.max(0, card.birthP * 4 - 3) * (1 - card.burstP) * (root.painted ? card.nameP : 1)
                            color: card.urgent ? Theme.rose
                                 : card.sel ? Qt.rgba(0.97, 0.98, 1.0, 1.0) : root.painted ? Qt.lighter(root.tones[2], 1.05) : Theme.textSecondary
                            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0.05, 0.8)
                            font.family: Theme.fontSerif; font.pixelSize: !root.painted ? (card.sel ? 14 : 11) : 13
                            font.weight: card.sel ? Font.Bold : Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !card.gone
                            function hover(x, y) { if (!root.painted && !root.decided && ptr.moved(this, x, y)) root.selected = card.at }      // painted cards move to the middle: hovering must not turn them
                            onEntered: hover(mouseX, mouseY)
                            onPositionChanged: function(e) { hover(e.x, e.y) }
                            onClicked: { root.choose(card.at); root.confirm() }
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
                visible: !root.painted && filFlight.running
                x: cardRow.x + filaments.tipX(seg) * (1 - f) + filaments.tipX(Math.min(seg + 1, hi)) * f - width / 2
                y: (filaments.tipY(seg) - 130) * (1 - f) + (filaments.tipY(Math.min(seg + 1, hi)) - 130) * f - height / 2
                width: 18; height: 18
                opacity: 0.95
                Image { anchors.fill: parent; source: Config.assetUrl("switcher/sparkle.png"); sourceSize: Qt.size(22, 22); smooth: true }
                NumberAnimation { id: filFlight; target: filamentPulse; property: "p" }
                Timer {
                    running: root.visible && Motion.on && !root.painted && root.wins.length > 1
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

            // comets that bring the cards
            Repeater {
                model: ScriptModel { values: root.deck }
                ShaderEffect {
                    id: comet
                    required property int modelData
                    readonly property int rel: root.rel(root.wins.indexOf(root.winOf[modelData]))
                    readonly property var to: root.slot(rel)
                    readonly property bool flies: p > 0 && p < 1.55
                    // they burst out of the well together and open like a fountain
                    readonly property real ax: root.wellAt.x
                    readonly property real ay: root.wellAt.y - rowWrap.y - 4
                    property real bx: rowWrap.width / 2 + to.x
                    property real by: root.midY - rowWrap.y + to.y
                    Behavior on bx { enabled: comet.flies; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }      // another card is chosen while they fly
                    Behavior on by { enabled: comet.flies; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                    readonly property real cx: ax + (bx - ax) * 0.06
                    readonly property real cy: by - 90 * root.sizeK
                    x: Math.min(ax, bx, cx) - 90; y: Math.min(ay, by, cy) - 90
                    width: Math.max(ax, bx, cx) + 90 - x; height: Math.max(ay, by, cy) + 90 - y
                    visible: root.painted && flies && Math.abs(rel) <= 4
                    fragmentShader: Qt.resolvedUrl("../shaders/comet.frag.qsb")
                    property real p: 2
                    property real seed: 2 + modelData % 24 * 3.3
                    property real time: root.skyTime
                    property size res: Qt.size(width, height)
                    property point a: Qt.point(ax - x, ay - y)
                    property point b: Qt.point(bx - x, by - y)
                    property point c: Qt.point(cx - x, cy - y)
                    property color glow: root.fire[0]
                    property color hot: root.fire[1]
                    property color far: root.skyc[4]
                    SequentialAnimation {
                        id: cometFly
                        PauseAnimation { duration: Math.abs(comet.rel) * root.stagger }
                        NumberAnimation { target: comet; property: "p"; from: 0; to: 1.6; duration: root.flyMs * 1.6 }
                    }
                    NumberAnimation { id: cometEnd; target: comet; property: "p"; to: 1.6; duration: 160 }
                    function launch() { cometFly.stop(); cometEnd.stop(); p = 2; if (Motion.on && root.painted) cometFly.restart() }
                    Component.onCompleted: launch()
                    Connections {
                        target: root
                        function onFly(key) { if (key === comet.modelData) comet.launch() }
                        function onSkipShow() { cometFly.stop(); if (comet.flies) cometEnd.restart(); else comet.p = 2 }
                    }
                }
            }

            // ── launch streaks — the armillary ceremony: each crystal arrives as a
            // comet streak fired from below, landing exactly on its tip (target from
            // filaments.tipX/tipY, the single source of card-tip geometry). Timing
            // mirrors the cards' appear stagger + 300ms flight, so the crystal
            // condenses (entry + flashP) right where the streak dies. ──
            Repeater {
                model: root.painted ? 0 : root.wins.length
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
                        PauseAnimation { duration: Math.abs(streak.index - root.selected) * root.stagger }
                        NumberAnimation { target: streak; property: "p"; from: 0; to: 1
                                          duration: root.flyMs; easing.type: Easing.InQuad }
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

        ShaderEffect {      // rings of light from the chosen card
            id: rings
            property real p: 1
            visible: p < 1
            width: 1900 * root.sizeK; height: width; x: root.width / 2 - width / 2; y: root.midY - height / 2
            fragmentShader: Qt.resolvedUrl("../shaders/light-rings.frag.qsb")
            property color deep: root.tones[1]
            property color glow: root.fire[0]
            property color hot: root.fire[1]
            NumberAnimation { id: ringAnim; target: rings; property: "p"; from: 0; to: 1; duration: Motion.pace(820) }
            Connections { target: root; function onConfirmErupt() { if (root.painted) ringAnim.restart() } }
        }

        // ── hidden-count chips when the row overflows the neighbourhood ──
        Repeater {
            model: [-1, 1]
            Rectangle {
                required property var modelData
                property int hidden: modelData < 0 ? Math.max(0, root.selected - 5)
                                                   : Math.max(0, root.wins.length - 1 - root.selected - 5)
                visible: !root.painted && hidden > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: modelData * (5 * 140 / 2 + 420)
                y: parent.height / 2 - 16
                width: chipTxt.implicitWidth + 18; height: 32; radius: 16
                color: Theme.tint(Theme.midnight, 0.85)
                border.color: Theme.tint(Theme.crystal, chipH.hovered ? 0.9 : 0.45); border.width: 1
                Text { textFormat: Text.PlainText
                    id: chipTxt
                    anchors.centerIn: parent
                    text: (modelData < 0 ? "‹ +" : "+") + parent.hidden + (modelData > 0 ? " ›" : "")
                    color: Theme.tint(Theme.mist, 0.85); font.family: Theme.fontMono; font.pixelSize: Theme.textSM
                }
                HoverHandler { id: chipH }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: if (!root.decided) root.selected = Math.max(0, Math.min(root.wins.length - 1, root.selected + modelData * 5))
                }
            }
        }

        // ── cycle dots ──
        Text { textFormat: Text.PlainText
            visible: root.scope !== "all" && root.wins.length <= 12
            anchors { left: dots.right; leftMargin: 18; verticalCenter: dots.verticalCenter }
            text: root.scope === "all" ? "" : Config.t("switcher.scope-" + root.scope)
            color: Theme.tint(Theme.mist, 0.85); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
        }
        Row {
            id: dots
            visible: root.wins.length > 1 && root.wins.length <= 12
            anchors.horizontalCenter: parent.horizontalCenter
            y: !root.painted ? parent.height / 2 + 248 : parent.height - 76
            spacing: 14
            Repeater {
                model: root.wins.length
                Rectangle {
                    property bool on: index === root.selected
                    width: on ? 8 : 4; height: width; radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: on ? Theme.gold : Theme.tint(Theme.cyan, 0.63)
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    Behavior on width { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
                }
            }
        }

        // condensed position bar (many windows)
        Item {
            visible: root.wins.length > 12
            anchors.horizontalCenter: parent.horizontalCenter
            y: !root.painted ? parent.height / 2 + 246 : parent.height - 76
            width: 220; height: 16
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 3; radius: 1.5
                color: Theme.tint(Theme.crystal, 0.3) }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: root.wins.length > 1 ? (parent.width - 26) * root.selected / (root.wins.length - 1) : 0
                width: 26; height: 5; radius: 2.5; color: Theme.gold
                Behavior on x { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            Text { textFormat: Text.PlainText
                anchors { left: parent.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: (root.selected + 1) + " / " + root.wins.length + (root.scope === "all" ? "" : "  ·  " + Config.t("switcher.scope-" + root.scope))
                color: Theme.tint(Theme.mist, 0.7); font.family: Theme.fontMono; font.pixelSize: Theme.textXS
            }
        }

        // ── footer ──
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: !root.painted ? parent.height / 2 + 280 : parent.height - 46
            opacity: !root.painted || root.hintOn || hintH.hovered ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(600) } }
            HoverHandler { id: hintH; margin: 30 }
            text: Config.t("switcher.footerHint")
            color: Theme.tint(Theme.mist, !root.painted ? 0.5 : 0.9); font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.letterSpacing: 0.5
            style: !root.painted ? Text.Normal : Text.Outline; styleColor: Qt.alpha(root.skyc[0], 0.75)
        }
        }  // scaleWrap

        // eclipse flash — gold ring riding the collapsing scene as the switcher closes
        EclipseFlash {
            anchors.centerIn: parent
            width: 620; height: 620
            z: 80
            glow: !root.painted ? root.eclipseGlow : 0
            discP: root.prog
        }
    }
}
