import "."
import ".."
import Quickshell
import Quickshell.Hyprland
import QtQuick

// The screensaver "Orbit": every open window leaves its place on the desktop, turns into a card of Super+Tab on its way and circles round the
// moon, on two rings. On waking they all fly home and are windows again. Places and sizes in heights of the screen.
Item {
    id: root
    property bool on: true
    property bool running: true
    property real late: 0             // the clock comes when everything has its place
    property var screen: null

    readonly property real high: Math.max(1, height)
    readonly property real asp: width / high
    readonly property real roomy: Math.min(1, (asp - 0.12) / 1.62)      // a narrow screen: everything moves together
    property real time: Painted.lakeTime()
    readonly property real run: time - begun                              // seconds since they set out
    Connections { target: Motion; enabled: root.running; function onAmbientTick(dt) { root.time += dt } }
    // every card has come to rest on its ring: from here on only the steps move anything
    readonly property bool settled: { if (!on || cover < 1 || late < 1) return false; for (var i = 0; i < tileList.count; i++) { var t = tileList.itemAt(i); if (!t || t.landed < 9) return false } return true }
    function ease(a, b, x) { x = Math.max(0, Math.min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x) }

    // ── which windows ──────────────────────────────────────────────────────
    // those on this screen first, with the place they leave; then the others, up to eight. Read once: nothing changes its place meanwhile
    property var tiles: []
    property real begun: 0
    property real first: 0            // how far the circle is turned at the start
    property bool gathered: false
    property bool ready: false        // the pictures of the windows on this screen are there (or late)
    function gather() {
        var mon = Hyprland.monitorFor(screen), all = Hyprland.toplevels ? Hyprland.toplevels.values : [], mine = [], rest = []
        for (var i = 0; i < all.length; i++) {
            var h = all[i], o = h.lastIpcObject || {}, s = o.size || [0, 0]
            if (!h.wayland || s[0] < 16 || s[1] < 16) continue
            var here = !!mon && !!mon.activeWorkspace && !!h.workspace && h.workspace.id === mon.activeWorkspace.id && !o.hidden && !!o.at
            var e = { win: h.wayland, app: h.wayland.appId || "", w: s[0], h: s[1], from: here ? [o.at[0] - mon.x, o.at[1] - mon.y] : null, place: 0 }
            if (here) mine.push(e); else rest.push(e)
        }
        var list = mine.concat(rest).slice(0, 8); tiles = []; begun = time; settle(list); tiles = list; gathered = true; Qt.callLater(look_)
    }
    // Who goes where: the circle starts so that nobody hides behind another, and the ways are as short as possible: they hardly cross.
    function settle(list) {
        var n = list.length, best = 1e9; if (!n) return
        var seats = function(t) { var s = []; for (var i = 0; i < n; i++) s.push(seat(i, n, t)); return s }
        for (var c = 0; c < 30; c++) {
            first = c / 30; var bad = 0
            for (var m = 0; m < 6; m++) {        // not only at the start: also during the first minute
                var s = seats(3 + m * 7)
                for (var i = 0; i < n; i++) for (var j = i + 1; j < n; j++) {
                    var dx = Math.abs(s[i][0] - s[j][0]) - 0.62 * (s[i][2] + s[j][2]), dy = Math.abs(s[i][1] - s[j][1]) - 1.5 * (s[i][2] + s[j][2])
                    if (dx < 0 && dy < 0) bad += Math.min(-dx, -dy) * [6, 5, 3, 1, 0.5, 0.2][m]
                }
            }
            if (bad < best - 1e-6) { best = bad; var keep = first }
        }
        first = keep; s = seats(3)
        var way = function(e, k) { return e.from ? Math.hypot((e.from[0] + e.w / 2) / high - s[k][0], (e.from[1] + e.h / 2) / high - s[k][1]) : s[k][5] < 0.5 ? 0.3 : 0 }
        for (i = 0; i < n; i++) list[i].place = i
        for (var again = true, turns = 0; again && turns < 40; turns++) { again = false
            for (i = 0; i < n; i++) for (j = i + 1; j < n; j++) { var a = list[i], b = list[j]
                if (way(a, b.place) + way(b, a.place) < way(a, a.place) + way(b, b.place) - 1e-4) { var p = a.place; a.place = b.place; b.place = p; again = true } } }
    }
    function look_() { if (ready || !gathered) return; for (var i = 0; i < tileList.count; i++) { var t = tileList.itemAt(i); if (!t || t.it.from && !t.shows) return } ready = true }
    Component.onCompleted: { LockNature.enter(); WeatherData.fetch(); Hyprland.refreshToplevels(); begin.start() }
    Component.onDestruction: LockNature.leave()
    Timer { id: begin; interval: 150; onTriggered: root.gather() }      // the places are asked for, and have come by then
    Timer { interval: 900; running: true; onTriggered: { root.gathered = true; root.ready = true } }

    // First the scene comes behind the windows, which stay where they are; then they leave. Waking: they go home, then the scene goes.
    property real cover: 0
    onReadyChanged: if (on) covers.start()
    onOnChanged: if (on) { uncovers.stop(); if (ready) covers.start() } else { covers.stop(); uncovers.start() }
    NumberAnimation { id: covers; target: root; property: "cover"; to: 1; duration: Motion.on ? 950 : 0; easing.type: Easing.InOutSine }
    SequentialAnimation { id: uncovers
        PauseAnimation { duration: Motion.on ? 870 + 45 * Math.max(0, root.tiles.length - 1) : 0 }
        NumberAnimation { target: root; property: "cover"; to: 0; duration: Motion.on ? 440 : 0; easing.type: Easing.InOutSine }
    }

    // ── the seats: [x, y, width, turned, leaning sideways, how far 0..1, what lies over what] ─────────────────────────────────────────
    readonly property point hub: Qt.point(asp / 2, 0.350)
    function inside(n) { return n > 4 ? Math.floor(n * 0.4 + 0.01) : 0 }      // so many on the inner ring, which goes a little faster
    function seat(k, n, t) {
        var ins = inside(n), near = k < ins, i = near ? k : k - ins
        var a = 2 * Math.PI * (i / (near ? ins : n - ins) + first * (near ? 1.7 : 1)) + t * (near ? 0.058 : 0.038), c = Math.cos(a), s = Math.sin(a)
        var R = (near ? 0.40 : 0.71) * roomy, l = near ? 0.16 : -0.13, w = (near ? 0.088 : 0.104) * Math.sqrt(6 / Math.max(6, n)) * (1 + (near ? 0.24 : 0.36) * s)
        return [hub.x + R * (c * Math.cos(l) - 0.30 * s * Math.sin(l)), hub.y + 0.02 + R * (c * Math.sin(l) + 0.30 * s * Math.cos(l)), w, 0.52 * c, 0.03 * c + 0.012 * Math.sin(t * 0.7 + k), 0.5 - 0.5 * s, 10 * s]
    }
    function nameOf(app) { var e = DesktopEntries.heuristicLookup(app), s = e && e.name ? e.name : (app.split(".").filter(function(w) { return !/^(client|desktop|app|main)$/i.test(w) }).pop() || app); return s.charAt(0).toUpperCase() + s.slice(1) }

    // ── the sky ────────────────────────────────────────────────────────────
    // In a picture of its own (layer): the living pictures of the cards make Qt draw the whole window twice at every step, and so the second
    // time only copies it.
    IdleSky { anchors.fill: parent; opacity: root.cover; layer.enabled: true; layer.smooth: true; layer.textureSize: Motion.fine(width, height, Screen.devicePixelRatio); time: 100 + root.run }
    component Words: Text { textFormat: Text.PlainText; color: Painted.tones[2]; font.family: clock.family; font.letterSpacing: 0.5; horizontalAlignment: Text.AlignHCenter }

    component Orbits: ShaderEffect {
        property real side: 0
        readonly property real reach: 0.80 * root.roomy
        property vector4d rect: Qt.vector4d(root.hub.x - reach, root.hub.y - 0.34, 2 * reach, 0.72)
        x: rect.x * root.high; y: rect.y * root.high; width: rect.z * root.high; height: rect.w * root.high
        fragmentShader: Quickshell.shellPath("shaders/idle-orbits.frag.qsb")
        readonly property int n: root.tiles.length
        readonly property int ins: root.inside(n)
        property real high: root.high
        property real time: root.run
        property real grow: root.gathered ? root.ease(1.0, 5.2, root.run) * (root.on ? 1 : root.cover) : 0      // not before the windows are known: `run` counts from there
        property real squash: 0.30
        property vector4d a: Qt.vector4d(root.hub.x, root.hub.y + 0.02, ins ? 0.40 * root.roomy : 0, 0.16)
        property vector4d b: Qt.vector4d(root.hub.x, root.hub.y + 0.02, 0.71 * root.roomy, -0.13)
        property vector4d gone: Qt.vector4d(2 * Math.PI * root.first * 1.7 + root.run * 0.058, ins, 2 * Math.PI * root.first + root.run * 0.038, n - ins)
        property real wake: root.ease(2.9, 4.4, root.run)      // the dust lights up behind the cards while they arrive
        property color gold: Theme.gold
        property color light: Painted.ink
    }

    // ── what stands in it ──────────────────────────────────────────────────
    Item {
        id: scene
        anchors.fill: parent
        Orbits { side: 0; z: -10.4 }
        Orbits { side: 1; z: 0.1 }
        Item { opacity: root.cover
            x: root.hub.x * root.high - width / 2; y: root.hub.y * root.high - height / 2; width: 0.236 * root.high; height: width
            Image { id: lunaSrc; visible: false; mipmap: true; source: Quickshell.shellPath("assets/painted/lake-moon.png") }
            ShaderEffect {
                property real side: 3.4
                anchors.centerIn: parent; width: parent.width * side; height: width
                fragmentShader: Quickshell.shellPath("shaders/idle-luna.frag.qsb")
                property var moonTex: lunaSrc
                property real phase: Painted.moon
                property real time: root.run
                property color mid: Painted.tones[1]
                property color light: Painted.tones[2]
                property color haze: Painted.sky[2]
            }
        }

        Repeater {
            id: tileList
            model: root.tiles.length
            Item {
                id: tile
                required property int index
                readonly property var it: root.tiles[index] || ({ win: null, app: "", w: 1600, h: 900, from: null, place: 0 })
                readonly property int many: root.tiles.length
                property real go: 0            // the way, evenly
                property real landed: 0        // seconds since it arrived
                readonly property real way: go < 0.5 ? 4 * go * go * go : 1 - Math.pow(2 - 2 * go, 3) / 2
                function leave() { if (!root.on) return; if (Motion.on) come.start(); else { go = 1; landed = 9 } }
                Component.onCompleted: if (root.ready) leave()
                Connections { target: root; function onReadyChanged() { tile.leave() } }
                SequentialAnimation { id: come
                    PauseAnimation { duration: 560 + tile.index * 170 }
                    NumberAnimation { target: tile; property: "go"; to: 1; duration: 2600 }
                    NumberAnimation { target: tile; property: "landed"; from: 0; to: 9; duration: 9000 }
                }
                Connections { target: root; function onOnChanged() { if (root.on) { back.stop(); if (root.ready) tile.leave() } else { come.stop(); back.start() } } }
                SequentialAnimation { id: back      // home one after the other, without haste: the mouse belongs to the desktop already
                    PauseAnimation { duration: Motion.on ? tile.index * 45 : 0 }
                    NumberAnimation { target: tile; property: "go"; to: 0; duration: Motion.on ? 1060 : 1 }
                }

                readonly property var s: root.seat(it.place, many, root.run)
                readonly property real hh: 1.2                    // the card is 2.4 times as high as wide
                // the window in card widths: as wide as the art (1.52), its middle at 44 % of the art's height
                readonly property real a: it.w / it.h
                readonly property real middle: 0.44 * (2 * hh + 0.52) - 0.26 - hh
                readonly property vector4d box: Qt.vector4d(0.76, Math.min(1.40, 0.76 / a), middle, 10 / (it.w / 1.52))
                // where it leaves: the window exactly where it is
                readonly property var from: pic.item && !pic.item.win ? null : it.from      // its window has ended: it goes where it hangs, like those of other spaces
                readonly property real w0: from ? it.w / 1.52 / root.high : s[2] * 0.8
                readonly property real x0: from ? (from[0] + it.w / 2) / root.high : s[0]
                readonly property real y0: from ? (from[1] + it.h / 2) / root.high - middle * w0 : s[1] + 0.05
                readonly property real wide: w0 * Math.pow(s[2] / w0, way)
                readonly property real u: Math.abs(s[2] - w0) < 1e-4 ? way : (wide - w0) / (s[2] - w0) * 0.5 + way * 0.5
                readonly property real bow: (from ? 0.055 : 0) * Math.sin(Math.PI * way)
                readonly property real cx: x0 + (s[0] - x0) * u
                readonly property real cy: y0 + (s[1] - y0) * u - bow
                readonly property real lean: root.ease(0.25, 1, way)
                readonly property real flash: landed > 0 ? 1.2 * (1 - Math.exp(-28 * landed)) * Math.exp(-1.5 * landed) * go : 0      // the light swells within a tenth of a second and dies away; * go: called home right after it came, it goes out on the way
                z: go < 1 ? 20 - index * 0.1 : s[6]
                opacity: (from ? 1 : root.ease(0.45, 0.95, go)) * (root.on || from ? 1 : Math.min(1, root.cover))

                Loader { id: pic; visible: false; width: tile.it.w * (tile.it.from ? 1 : 0.5); height: tile.it.h * (tile.it.from ? 1 : 0.5); layer.enabled: true; layer.smooth: true; layer.mipmap: true
                    Component.onCompleted: setSource(Qt.resolvedUrl("ArcanumPreview.qml"), { plain: true })      // from its first moment: told later, the picture fades in from nothing, and every window blinks
                    onLoaded: { item.win = Qt.binding(function() { return tile.it.win }); item.revealed = true } }
                readonly property bool shows: !!pic.item && pic.item.showing || blank
                property bool blank: false        // no picture to be had: the sign of its program alone
                Timer { interval: 800; running: !tile.shows; onTriggered: tile.blank = true }
                onShowsChanged: if (shows) { blank = true; comesOver.start(); root.look_() }      // from here on the card stays, also when its window ends
                // It comes softly over its window, which lies right below and shows the same: the glass of a see-through window is darker here
                property real seen: 0
                NumberAnimation { id: comesOver; target: tile; property: "seen"; to: 1; duration: Motion.on ? 360 : 0; easing.type: Easing.InOutSine }

                // the card itself, made of the parts of Super+Tab
                Item {
                    id: art
                    readonly property real unit: Math.round(0.142 * root.high)
                    width: 2 * unit; height: Math.round((2 * tile.hh + 1.55) * unit)
                    readonly property real run: root.run + tile.index * 3.1
                    readonly property real fire: 0.86
                    component Canvas: ShaderEffect { x: 0.24 * art.unit; y: 0.94 * art.unit; width: 1.52 * art.unit; height: (2 * tile.hh + 0.52) * art.unit }
                    component Art: Image { visible: false; sourceSize: Qt.size(237, 456); mipmap: true; width: 1.52 * art.unit; height: (2 * tile.hh + 0.52) * art.unit }
                    Art { id: rimSrc; source: Config.assetUrl("switcher/crystal-rim.png") }
                    Art { id: maskSrc; source: Config.assetUrl("switcher/crystal-mask.png") }
                    Art { id: frameSrc; sourceSize: undefined; source: Quickshell.shellPath("assets/painted/frame.png") }
                    ShaderEffect {
                        anchors.fill: parent
                        fragmentShader: Quickshell.shellPath("shaders/card-fire.frag.qsb")
                        property real time: art.run
                        property real seed: 1 + tile.index
                        property real hh: tile.hh
                        property real tall: (0.52 + 0.43 * art.fire) * (1 + 0.30 * tile.flash)
                        property real power: art.fire * (0.35 + 0.65 * root.ease(0, 1.6, tile.landed)) * (1 + 0.35 * tile.flash)
                        property point org: Qt.point(1.0, 1.2 + hh)
                        property point span: Qt.point(2.0, 2 * hh + 1.55)
                        property color deep: Painted.tones[1]
                        property color glow: Painted.fire[0]
                        property color hot: Painted.fire[1]
                    }
                    Canvas {
                        fragmentShader: Quickshell.shellPath("shaders/glow-tint.frag.qsb")
                        property var source: rimSrc
                        property real gain: 0.9 + 0.5 * tile.flash
                        property color glow: Painted.fire[0]
                        property color hot: Painted.fire[1]
                    }
                    Canvas {
                        fragmentShader: Quickshell.shellPath("shaders/painted-water.frag.qsb")
                        property var source: waterSrc
                        property var maskTex: maskSrc
                        property real time: art.run
                        property real seed: tile.index
                        property real strength: 0.92
                        property color shade: Painted.tones[0]
                        property color mid: Painted.tones[1]
                        property color light: Painted.tones[2]
                    }
                    Canvas {
                        visible: !tile.blank || tile.shows && !!pic.item && pic.item.showing
                        fragmentShader: Quickshell.shellPath("shaders/idle-pane.frag.qsb")
                        property var win: pic
                        property var maskTex: maskSrc
                        property real half_: tile.box.y / (2 * tile.hh + 0.52)
                        property color glass: Painted.sky[0]
                        property color foot: Theme.void_
                    }
                    Canvas {
                        fragmentShader: Quickshell.shellPath("shaders/frame-tint.frag.qsb")
                        property var source: frameSrc
                        property color shade: Painted.tones[0]
                        property color mid: Painted.tones[1]
                    }
                    ShaderEffect {
                        x: 0.24 * art.unit; width: 1.52 * art.unit; y: 0.54 * art.unit; height: (2 * tile.hh + 0.92) * art.unit
                        fragmentShader: Quickshell.shellPath("shaders/card-life.frag.qsb")
                        property real topExt: 0.40 / (2 * tile.hh + 0.92)
                        property real time: art.run
                        property real seed: tile.index
                        property real boost: 0.55
                        property real smokeAmp: 1
                        property real flash: tile.flash
                        property real surge: tile.landed > 0 ? Math.min(1, tile.landed / 1.4) : 1
                        property real fireAmp: 1
                        property real plumeAmp: 0
                        property color goldC: Theme.gold
                        property color starC: Painted.fire[1]
                        property color astralC: Painted.tones[1]
                        property color crystalC: Painted.fire[0]
                        property var rimTex: rimSrc
                        property var maskTex: maskSrc
                    }
                    Repeater { model: 6
                        Image { required property int index; width: (index % 3 === 0 ? 0.075 : 0.05) * art.unit; height: width; source: Config.assetUrl("switcher/sparkle.png"); sourceSize: Qt.size(22, 22); smooth: true
                            x: art.unit * (0.5 + 0.18 + ((tile.index * 53 + index * 97) % 64) / 100) - width / 2; y: art.unit * (1.2 + 2 * tile.hh * (0.20 + ((tile.index * 31 + index * 71) % 58) / 100)) - width / 2
                            opacity: 0.55 + 0.35 * Math.sin(art.run * (0.9 + 0.3 * index) + index * 2) } }
                    Image { width: Math.round(0.17 * art.unit); height: width; x: art.unit - width / 2; y: (1.2 + 2 * tile.hh * 0.852) * art.unit - width / 2; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true
                        source: { var e = DesktopEntries.heuristicLookup(tile.it.app); return e && e.icon ? Config.iconUrl(e.icon) : "" } }
                }
                ShaderEffectSource { id: shot; sourceItem: art; hideSource: true; visible: false; live: true; smooth: true; mipmap: true; width: art.width; height: art.height }
                ShaderEffect {      // the card as it hangs in space, or still the window
                    visible: tile.shows; width: 8; height: 8
                    opacity: tile.from ? tile.seen : 1
                    property var card: shot
                    property var win: pic
                    property real high: root.high
                    property vector4d spot: Qt.vector4d(tile.cx, tile.cy, tile.wide, 5.5)
                    property vector4d turn: Qt.vector4d(tile.s[3] * tile.lean, 0, tile.s[4] * tile.lean, tile.s[5] * root.ease(0.6, 1, tile.go))
                    property point org: Qt.point(1.0, 1.2 + tile.hh)
                    property point span: Qt.point(2.0, 2 * tile.hh + 1.55)
                    property real hh: tile.hh
                    property real go: tile.go
                    property real seed: tile.index * 1.37 + 0.4
                    property real time: root.run
                    property real px: 1 / Math.max(1, tile.wide * root.high)
                    property real power: tile.flash * 0.9
                    property vector4d box: tile.box
                    property color glow: Painted.fire[0]
                    property color hot: Painted.fire[1]
                    property color glass: Painted.sky[0]
                    property color haze: Painted.sky[2]
                    blending: true
                    vertexShader: Quickshell.shellPath("shaders/idle-card.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/idle-card.frag.qsb")
                }
                Text { textFormat: Text.PlainText      // its name, while it is near
                    text: root.nameOf(tile.it.app); color: Painted.ink; font.family: Theme.fontSerif; font.pixelSize: Math.round(0.0145 * root.high)
                    x: tile.cx * root.high - width / 2 - Math.sin(tile.s[4]) * 1.32 * tile.wide * root.high; y: (tile.cy + 1.34 * tile.wide) * root.high
                    opacity: root.ease(0.62, 0.30, tile.s[5]) * root.ease(0.3, 1.5, tile.landed) * (root.on ? 1 : root.cover)
                }
            }
        }
    }
    Image { id: waterSrc; visible: false; source: Quickshell.shellPath("assets/painted/water.png") }

    // ── the time ───────────────────────────────────────────────────────────
    Column {
        opacity: root.late * root.cover; spacing: 0
        x: root.hub.x * root.high - width / 2; y: 0.790 * root.high + 14 * (1 - root.late)
        Words { anchors.horizontalCenter: parent.horizontalCenter; text: clock.hh + ":" + clock.mm; font.pixelSize: Math.round(0.108 * root.high) }
        Words { anchors.horizontalCenter: parent.horizontalCenter; text: clock.day + "  ·  " + clock.sky; font.pixelSize: Math.round(0.021 * root.high) }
    }
    NightClock { id: clock; visible: false
        readonly property string sky: (WeatherData.live ? Math.round(WeatherData.temp) + "°  ·  " : "") + moon
        wide: root.width * 0.82; high: root.high; running: root.running
    }
}
