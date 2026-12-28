import "."
import ".."
import "../paint-logic.js" as Paint
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Welcome — the first evening: language, screens, colours and wallpaper. Four seats on the clock, the choices of each on the plate in
// its middle; the light on the band goes once round with the steps. Opens by itself once on a fresh install; later from Settings or
// `welcome open`. Every choice applies at once.
PanelWindow {
    id: root
    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && !closeAnim.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closeAnim.running && (prog === 0 || ModalState.active !== "") ? nowhere : null      // gone for the eye, or another menu is there: the clicks are not its own any more
    Region { id: nowhere }
    WlrLayershell.namespace: "selene:welcome"
    IpcHandler { target: "welcome"; function open(): void { root.open() } function close(): void { root.close() } }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && ModalState.active !== "welcome" && root.visible) root.close() } }

    // a fresh install has chosen nothing yet; anyone who already has a wallpaper isn't greeted
    Timer { interval: 2500; running: true
            onTriggered: { if (Config.welcomed) return
                           if (Config.wallpaper || Config.activePalette || Object.keys(Config.wallpapersByScreen || {}).length) { Config.welcomed = true; Config.save() }
                           else if (!Effects.gamesActive && ModalState.active === "") root.open() } }

    property int page: 0                     // the step one is at
    property int shown: 0                    // the one on the plate: it follows when the old one has left
    readonly property var steps: [ { cp: "\ue894", key: "language" }, { cp: "\ue30b", key: "screens" }, { cp: "\ue3f4", key: "wallpaper" }, { cp: "\ue40a", key: "colours" } ]      // colours last: they can be drawn from the wallpaper
    readonly property string topic: steps[shown].key
    function seatAt(i) { return 45 + i * 90 }                                        // degrees from the top, clockwise
    function turnTo(p) { if (p === page || p < 0 || p >= steps.length) return; var d = p > page ? 1 : -1; page = p; turn.go(d, 0) }
    function go(d) { if (page + d >= steps.length) close(); else turnTo(page + d) }
    property var then: null                  // a new language comes while the old words are away
    PageTurn { id: turn; onSwap: { if (root.then) { root.then(); root.then = null } if (root.shown !== root.page) { root.still = true; root.shown = root.page; root.at = -1; Qt.callLater(root.free) } } }
    readonly property real calm: turn.side ? 1 : turn.light                          // of the words that stay when only the step changes

    property real prog: 0
    property real eclipseGlow: 0
    NumberAnimation { id: openAnim; target: root; property: "prog"; to: 1; duration: Motion.summonDur + Motion.beat * 4; easing.type: Motion.easeOpen }
    SequentialAnimation { id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "prog"; to: Motion.shutTo; duration: Motion.shutDur; easing.type: Motion.easeEclipse }
            SequentialAnimation {
                NumberAnimation { target: root; property: "eclipseGlow"; to: Motion.shutTo ? 0 : 1; duration: Math.round(Motion.shutDur * 0.45); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "eclipseGlow"; to: 0; duration: Math.round(Motion.shutDur * 0.55); easing.type: Easing.InCubic }
            }
        }
        PauseAnimation { duration: Motion.tail }
        ScriptAction { script: { root.visible = false; root.prog = 0 } } }
    function open() {
        closeAnim.stop(); eclipseGlow = 0; ptr.reset()
        if (!visible) { page = 0; shown = 0; at = -1; lit = Config.activePalette; look.running = true; mons.running = true; Motion.pickStory() }
        ModalState.requestOpen("welcome"); visible = true; openAnim.restart(); keys.forceActiveFocus()
    }
    function close() {
        if (!visible || closeAnim.running) return
        openAnim.stop(); if (!Config.welcomed) { Config.welcomed = true; Config.save() }
        ModalState.released("welcome"); closeAnim.restart()
    }
    function orbP(i) { var t = Math.max(0, Math.min(1, (prog - 0.12 - i * 0.06) / 0.45)); return 1 - Math.pow(1 - t, 3) }

    // ── what there is to choose from ──
    property var locales: []
    property var pictures: []
    property var screens: []
    readonly property var names: ({ fr: "Français", en: "English", es: "Español", de: "Deutsch", it: "Italiano", pt: "Português", nl: "Nederlands", pl: "Polski", ru: "Русский", ja: "日本語", zh: "中文", ko: "한국어" })
    readonly property string first: Quickshell.screens.length ? Quickshell.screens[0].name : ""
    readonly property string worn: WallpaperState.current(first)
    // the first nine, the one in use always among them
    function nine(list, own) { var i = list.findIndex(own); return i < 9 ? list.slice(0, 9) : list.slice(0, 8).concat([list[i]]) }
    Process {
        id: look
        command: ["sh", "-c", "ls -1 \"$HOME/.config/selene/\" 2>/dev/null | sed -n 's/^lexicon\\.\\(.*\\)\\.json$/L\\1/p'; ls -1 \"$1\" 2>/dev/null | grep -iE '\\.(png|jpe?g|webp)$' | sed 's/^/P/'", "_", WallpaperState.dir]
        stdout: StdioCollector { onStreamFinished: {
            var ls = text.split("\n")
            root.locales = ["fr"].concat(ls.filter(function(l) { return l[0] === "L" && l !== "Lfr" }).map(function(l) { return l.slice(1) }))
            root.pictures = root.nine(WallpaperState.paintedOnes.concat([Quickshell.shellPath("assets/wallpaper-deep-void.png")], ls.filter(function(l) { return l[0] === "P" }).map(function(l) { return WallpaperState.dir + l.slice(1) })),
                                      function(p) { return p === root.worn })
        } }
    }
    Process { id: mons; command: ["hyprctl", "monitors", "-j"]
              stdout: StdioCollector { onStreamFinished: { try { root.screens = JSON.parse(text).slice(0, 4) } catch (e) {} } } }
    // only sizes that divide the screen into whole pixels: Hyprland refuses the others
    function sizes(m) { return [1, 1.25, 1.5, 1.6, 2].filter(function(s) { return Number.isInteger(+(m.width / s).toFixed(3)) && Number.isInteger(+(m.height / s).toFixed(3)) && m.width / s >= 1024 }) }
    Process { id: scaler; onExited: mons.running = true }
    // colours drawn from the wallpaper in use
    Process { id: dye; stdout: StdioCollector { onStreamFinished: { try { Config.savePaletteEntry(JSON.parse(text)) } catch (e) {} } } }
    function two(p) { var t = Paint.full(p && p.tokens); return [p && p.accent || t.gold, t.crystal] }      // the dot of a palette
    function plain() { Config.lunaison = false; Config.accent = Paint.full(null).gold; Config.resetPalette() }      // else the moon takes the accent back within half an hour
    // which of the colours is lit. An animated fill stands still for as long as the colours change (SelButton), so its word would be dark on dark:
    // the one taken fills first and the colours follow; one that is new from the wallpaper fills after them
    property string lit: ""
    property var wash: null
    function wear(name, act) { dry.stop(); lit = name; wash = act; wet.restart() }
    Timer { id: wet; interval: Motion.on ? 170 : 1; onTriggered: { var act = root.wash; root.wash = null; if (act) act() } }
    Connections { target: Config; enabled: root.visible; function onActivePaletteChanged() { dry.restart() } }
    Timer { id: dry; interval: Motion.on ? 440 : 1; onTriggered: root.lit = Config.activePalette }

    // each: its words, or its picture, whether it is the one in use, and what it does
    readonly property var choices: {
        if (topic === "language") return locales.map(function(l) { return { label: names[l] || l, on: (Config.uiLocale || "en") === l,
            act: function() { root.then = function() { Config.uiLocale = l; Config.save() }; turn.go(0, 0) } } })
        if (topic === "screens") return [].concat.apply([], screens.map(function(m, i) { return sizes(m).map(function(s) { return { row: i, label: Math.round(s * 100) + " %", on: Math.abs(m.scale - s) < 0.01,
            act: function() { scaler.command = ["bash", Quickshell.shellPath("scripts/screen-scale.sh"), m.name, "" + s]; scaler.running = true } } }) }))
        if (topic === "wallpaper") return pictures.map(function(p) { return { path: p, on: worn === p, act: function() { WallpaperState.apply(p, "*") } } })
        var file = WallpaperState.painted(worn) ? WallpaperState.preview(worn).slice(7) : WallpaperState.live(worn) ? "" : worn
        return [{ label: Config.t("welcome.moonlit"), dots: two(null), on: !lit, act: function() { root.wear("", root.plain) } }]
            .concat(nine((Config.palettes || []).filter(function(p) { return p && p.name }), function(p) { return p.name === Config.activePalette }).map(function(p) {
                return { label: p.name, dots: two(p), on: lit === p.name, act: function() { root.wear(p.name, function() { Config.applyPalette(p) }) } } }),
                    file ? [{ label: Config.t("welcome.fromPicture"), on: false, busy: dye.running,
                              act: function() { if (dye.running) return; dye.command = [Quickshell.shellPath("scripts/import-palette.py"), "--wallpaper", file]; dye.running = true } }] : [])
    }

    // ── where it stands on the plate, from the clock's middle ──
    readonly property real far: 168          // the plate
    readonly property real tall: Theme.cfs(24)
    FontMetrics { id: fm; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12); font.weight: Font.Bold }      // as SelButton writes the chosen one
    function words(c) { return c.dots ? "\u2003" + fm.elidedText(c.label, Text.ElideRight, choices.length > 8 ? 84 : 112) : c.label }
    // in as few rows as it needs, each as wide as the round plate is there
    function rows(ws, h, gap, mid, side) {
        for (var n = 1, out; n < 9; n++) {
            out = []
            for (var r = 0; r < n; r++) {
                var y = mid - Math.max(0, n - 3) * 3 + (r - (n - 1) / 2) * (h + gap), d = Math.abs(y) + h / 2, most = 2 * Math.sqrt(Math.max(0, far * far - d * d)) - 2 * side, sum = -gap, i = out.length, k = i
                while (k < ws.length && sum + gap + ws[k] <= most) sum += gap + ws[k++]
                for (var x = -sum / 2; i < k; x += ws[i++] + gap) out.push({ x: x, y: y - h / 2, w: ws[i], h: h })
            }
            if (out.length === ws.length) return out
        }
        return out
    }
    readonly property real pitch: Math.min(tall + fm.height + 26, 200 / Math.max(1, screens.length))
    function screenY(i) { return -14 + (i - (screens.length - 1) / 2) * pitch + fm.height / 2 }
    readonly property var places: {
        var n = choices.length, w = n > 6 ? 74 : n > 2 ? 92 : 128
        if (topic === "wallpaper") return rows(choices.map(function() { return w }), Math.round(w * 0.5625), 10, -28, 8)
        var ws = choices.map(function(c) { return Math.ceil(fm.height && fm.advanceWidth(words(c))) + 22 })
        if (topic !== "screens") return rows(ws, tall, 12, -14, 8)
        return [].concat.apply([], screens.map(function(m, i) { return rows(ws.filter(function(w, k) { return choices[k].row === i }), tall, 8, screenY(i), 6) }))
    }
    // back and next always stand in the same place, whatever they say
    readonly property real wide: Math.ceil(Math.max(fm.height && fm.advanceWidth(Config.t("welcome.back")), fm.advanceWidth(Config.t("welcome.next")), fm.advanceWidth(Config.t("welcome.done")))) + 26
    readonly property var backAt: ({ x: -6 - wide, y: 112 - tall / 2, w: wide, h: tall })
    readonly property var nextAt: ({ x: 6, y: 112 - tall / 2, w: wide, h: tall })

    // ── the marked place ──
    property int at: -1                      // -1: the choice in use, or Next
    property bool still: false               // the ring must not glide from one step to the next
    function free() { still = false }
    readonly property var spots: places.concat(page > 0 ? [backAt] : [], [nextAt])
    readonly property int spot: { if (at >= 0) return Math.min(at, spots.length - 1); var i = choices.findIndex(function(c) { return c.on }); return i >= 0 && i < places.length ? i : spots.length - 1 }
    function walk(dx, dy) {
        if (dx) { at = Math.max(0, Math.min(spots.length - 1, spot + dx)); return }
        var a = spots[spot], best = -1, least = 0
        spots.forEach(function(b, i) {
            var y = (b.y + b.h / 2 - a.y - a.h / 2) * dy, d = y * 4 + Math.abs(b.x + b.w / 2 - a.x - a.w / 2)
            if (y > 4 && (best < 0 || d < least)) { best = i; least = d }
        })
        if (best >= 0) at = best
    }
    // Enter on the one in use goes on
    function press() {
        turn.now()
        var c = spot < places.length ? choices[spot] : null
        if (c && !c.on) { at = spot; c.act() } else go(c || spot === spots.length - 1 ? 1 : -1)
    }
    PointerSense { id: ptr }

    readonly property real parNX: parHover.hovered ? (parHover.point.position.x / width - 0.5) * 2 : 0
    readonly property real parNY: parHover.hovered ? (parHover.point.position.y / height - 0.5) * 2 : 0
    Binding { target: ModalState; property: "parX"; value: root.parNX; when: root.visible && Motion.on }
    Binding { target: ModalState; property: "parY"; value: root.parNY; when: root.visible && Motion.on }

    component Thumb: Image {
        property string path: ""
        source: WallpaperState.preview(path) || (path ? "file://" + path : "")
        sourceSize: Qt.size(208, 117); fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
    }

    FocusScope {
        id: keys
        anchors.fill: parent
        Keys.onPressed: function(e) {
            var k = e.key === Qt.Key_Tab && e.modifiers & Qt.ShiftModifier ? Qt.Key_Backtab : e.key
            if (k === Qt.Key_Escape) root.close()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.press()
            else if (k === Qt.Key_Tab || k === Qt.Key_PageDown) root.turnTo(root.page + 1)
            else if (k === Qt.Key_Backtab || k === Qt.Key_PageUp) root.turnTo(root.page - 1)
            else if (k === Qt.Key_Right) root.walk(1, 0)
            else if (k === Qt.Key_Left) root.walk(-1, 0)
            else if (k === Qt.Key_Down) root.walk(0, 1)
            else if (k === Qt.Key_Up) root.walk(0, -1)
            else return
            e.accepted = true
        }
        // who sees it for the first time does not lose it by a click beside it
        MouseArea { anchors.fill: parent; onClicked: if (Config.welcomed) root.close() }
        HoverHandler { id: parHover; enabled: root.visible && Motion.on }
        // the pictures are read before their step comes
        Repeater { model: root.visible ? root.pictures : []; Thumb { required property string modelData; visible: false; path: modelData } }

        DiscVeil {
            id: veil; menu: "welcome"; shown: root.visible; prog: root.prog; closing: closeAnim.running
            zoom: crown.lake ? Theme.discScale("power", root.height) : Theme.menuScale("power") * 1.2 * Math.min(1, root.height / 900)
            DiscCrown { id: crown; host: veil; plate: root.far; choice: root.seatAt(root.page) }
        Item {
            id: scaleWrap
            anchors.fill: parent; scale: veil.zoom
            opacity: veil.things; layer.enabled: veil.fading; layer.smooth: true
            layer.textureSize: Qt.size(Math.max(1, width * Math.max(1, scale)), Math.max(1, height * Math.max(1, scale)))

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 - 294 - height
                spacing: 2; opacity: root.prog * veil.clear(0) * turn.light
                transform: Translate { x: turn.dx }
                Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("welcome." + root.steps[root.shown].key)
                       color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textTitle; font.weight: Theme.serifTitleWeight }
                Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("welcome." + root.steps[root.shown].key + "Sub")
                       color: Theme.tint(Theme.cyan, 0.85); font.family: Theme.fontSans; font.pixelSize: Theme.textMD; SoftShade {} }
            }

            Item {
                id: disc
                DiscSurge { anchors.fill: parent; trigger: root.visible; z: 60 }
                anchors.centerIn: parent
                width: 520; height: 520
                scale: (0.94 + root.prog * 0.06) * Motion.grow(root.prog, closeAnim.running)
                opacity: root.prog
                transform: Translate { x: Dial.leanX; y: Dial.leanY }

                // ── the nebula's disc ──
                Rectangle { visible: !crown.lake; anchors.centerIn: parent; width: 516; height: 516; radius: 258; color: Theme.tint(Theme.void_, 0.55); border.color: Theme.tint(Theme.gold, 0.78); border.width: decor.frameUrl === "" ? 1 : 0 }
                DiscDecor { id: decor; visible: !crown.lake }
                Item {
                    anchors.centerIn: parent; width: 516; height: 516; visible: !crown.lake
                    RotationAnimation on rotation { running: root.visible && !crown.lake && Motion.on; loops: Animation.Infinite; from: 0; to: 360; duration: 90000 }
                    Repeater { model: 72
                        Rectangle { required property int index; width: 1; height: index % 6 === 0 ? 7 : 3; x: 257.5; color: Theme.tint(Theme.gold, index % 6 === 0 ? 0.5 : 0.25); transform: Rotation { origin.x: 0.5; origin.y: 258; angle: index * 5 } } }
                }

                // ── the four steps ──
                Repeater {
                    model: root.steps.length
                    Item {
                        id: seat
                        required property int index
                        readonly property bool here: root.page === index
                        readonly property real op: root.orbP(index)
                        readonly property real a: (root.seatAt(index) - 10 * (1 - op)) * Math.PI / 180
                        width: 84; height: 84
                        x: 260 + Math.sin(a) * 199 * (0.85 + 0.15 * op) - 42; y: 260 - Math.cos(a) * 199 * (0.85 + 0.15 * op) - 42
                        opacity: op; scale: (0.8 + 0.2 * op) * (here ? 1 : over.lift)
                        HoverHalo { hovered: over.hovered && !seat.here; tint: Theme.crystal; pad: -8; strength: 0.22 }
                        HouseMoon { visible: crown.lake; anchors.centerIn: parent; radius: 26; chosen: seat.here; outward: root.seatAt(seat.index); unit: veil.zoom; glyph: root.steps[seat.index].cp }
                        Rectangle {
                            visible: !crown.lake; anchors.centerIn: parent; width: 48; height: 48; radius: 24
                            color: seat.here ? Theme.tint(Theme.gold, 0.22) : Theme.tint(Theme.indigo, 0.9)
                            border.width: seat.here ? 2 : 1; border.color: seat.here ? Theme.gold : Theme.tint(Theme.crystal, 0.5)
                            Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: root.steps[seat.index].cp; font.family: "Material Symbols Outlined"; font.pixelSize: 22; color: seat.index <= root.page ? Theme.gold : Theme.crystal }
                        }
                        HoverLift { id: over; liftTo: 1.04; fillAlpha: 0; rimAlpha: 0 }
                        MouseArea { anchors.centerIn: parent; width: 54; height: 54; cursorShape: Qt.PointingHandCursor; onClicked: root.turnTo(seat.index) }
                    }
                }

                // ── the plate; its origin is the clock's middle ──
                Item {
                    x: 260; y: 260
                    opacity: Math.max(0, (root.prog - 0.4) / 0.6)
                    Item {
                        opacity: turn.light; transform: Translate { x: turn.dx }
                        Repeater { model: root.topic === "screens" ? root.screens.length : 0
                            Text {
                                required property int index
                                readonly property var m: root.screens[index]
                                textFormat: Text.PlainText; x: -width / 2; y: root.screenY(index) - root.tall / 2 - height - 5
                                text: (m.name.indexOf("eDP") === 0 ? Config.t("welcome.builtin") : m.name) + "  ·  " + m.width + " × " + m.height + "  ·  " + Math.round(m.refreshRate) + " Hz"
                                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                            } }
                        Repeater {
                            model: 24                    // always the same ones: with their number as the model all would be made anew when one is added
                            Item {
                                id: one
                                required property int index
                                readonly property var c: root.choices[index] || ({})
                                readonly property var p: root.places[index] || ({ x: 0, y: 0, w: 0, h: 0 })
                                readonly property bool here: p.w > 0
                                property real seen: 0
                                visible: here; opacity: seen
                                onHereChanged: { come.stop(); if (here && Motion.on && !root.still) come.start(); else seen = here ? 1 : 0 }
                                NumberAnimation { id: come; target: one; property: "seen"; to: 1; duration: Motion.pace(220) }
                                x: p.x; y: p.y; width: p.w; height: p.h
                                // one more palette: the others make room, in the time of the ring, so that it stays round its own
                                Behavior on x { enabled: Motion.on && !root.still && one.seen === 1; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Behavior on y { enabled: Motion.on && !root.still && one.seen === 1; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Behavior on width { enabled: Motion.on && !root.still && one.seen === 1; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                function take() { root.at = index; if (!c.on) c.act() }
                                HoverHandler { id: hov; onPointChanged: if (hovered && ptr.moved(one, point.position.x, point.position.y)) root.at = one.index }
                                SelButton {
                                    visible: !one.c.path; width: one.width; label: one.c.label ? root.words(one.c) : ""; on: !!one.c.on; live: !one.c.busy; onAct: one.take()
                                    Rectangle {
                                        id: dot
                                        readonly property var of: one.c.dots || ["transparent", "transparent"]
                                        visible: !!one.c.dots; x: 11; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5
                                        border.width: 1; border.color: Theme.tint(Theme.ink, 0.6)
                                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.5; color: dot.of[1] } GradientStop { position: 0.52; color: dot.of[0] } }
                                    }
                                }
                                Rectangle {
                                    visible: !!one.c.path; anchors.fill: parent; radius: Theme.radiusTab; color: Theme.tint(Theme.ink, 0.6)
                                    border.width: one.c.on ? 2 : 1; border.color: one.c.on ? Theme.gold : Theme.tint(Theme.gold, 0.4)
                                    Thumb { anchors.fill: parent; anchors.margins: 2; path: one.c.path || ""; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } } }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: one.take() }
                                }
                            }
                        }
                        Column {
                            visible: root.topic === "wallpaper" && root.places.length > 0
                            anchors.horizontalCenter: parent.horizontalCenter; y: visible ? root.places[root.places.length - 1].y + root.places[0].h + 10 : 0
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Config.t("welcome.folder"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "~/Pictures/Wallpapers/Selene"; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                        }
                        // the marked place
                        Rectangle {
                            readonly property var p: root.spots[root.spot] || root.nextAt
                            x: p.x - 4; y: p.y - 4; width: p.w + 8; height: p.h + 8; radius: Theme.radiusTab + 4
                            color: "transparent"; border.width: 1; border.color: Theme.tint(Theme.moonstone, 0.7)
                            Behavior on x { enabled: Motion.on && !root.still; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on y { enabled: Motion.on && !root.still; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on width { enabled: Motion.on && !root.still; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on height { enabled: Motion.on && !root.still; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        }
                    }
                    Item {
                        opacity: root.calm
                        Repeater { model: 2
                            SelButton {
                                id: way
                                required property int index
                                readonly property var p: index ? root.nextAt : root.backAt
                                x: p.x; y: p.y; width: p.w
                                label: Config.t(index === 0 ? "welcome.back" : root.page === root.steps.length - 1 ? "welcome.done" : "welcome.next")
                                live: index === 1 || root.page > 0; quiet: index === 0
                                onAct: root.go(index ? 1 : -1)
                                HoverHandler { enabled: way.live; onPointChanged: if (hovered && ptr.moved(way, point.position.x, point.position.y)) root.at = root.spots.length - 2 + way.index }
                            } }
                    }
                }
            }

            EclipseFlash { anchors.centerIn: parent; width: 520; height: 520; glow: root.eclipseGlow; discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog; minD: 96 }
            HintLine { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 + 320; text: Config.t("welcome.hint"); opacity: root.prog * veil.clear(180) * root.calm }
        } }
    }
}
