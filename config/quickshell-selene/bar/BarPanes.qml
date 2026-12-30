import "."
import ".."   // shell-root module: Painted, SkyHours, SlowPhase
import QtQuick
import Quickshell

// The bar on three panes of glass (Settings: barShape), the wallpaper free between them. A pane is a flat drop of dark water with a fine rim of light
// (shaders/bar-pane.frag). They end where the windows end, are as long as what stands on them, and glide when that changes; the one in the middle flows
// round the moon. Out of the rim of each grows a twig. Bar.qml loads all this only while the panes are chosen, and tells it where its signs are.
Item {
    id: panes
    required property var bar
    required property var tide                 // the bar's clock
    required property var breeze               // and the petal's
    required property Item over                // where the bar's signs are: the blossoms before the moon belong there
    required property Item leftSigns
    required property Item timers
    required property Item clock
    required property Item moon
    required property Item weather
    required property Item media
    required property Item rightSigns

    readonly property int upper: bar.paneTop
    readonly property int lower: bar.paneLow
    readonly property real mid: bar.halfOf(bar.width)
    readonly property int brink: bar.width < 1500 ? 10 : 20      // from the edge of the screen to a pane
    readonly property int apart: 24                              // the least that stays free between two panes
    readonly property real far: bar.width * 0.60                 // so far the light of news goes to both sides
    // for the signs: from where on timers have room, how far a title may go, how long the ones on the right may be
    readonly property real timersFrom: leftPane.x + leftPane.long_ + apart + 20
    readonly property real mediaTo: bar.width - brink - rightPane.long_ - apart + 6
    readonly property real most: bar.width - mid - midPane.half - apart - 18 - 22 - brink
    property alias leftPane: leftPane
    property alias midPane: midPane
    property alias rightPane: rightPane

    component Pane: Item {
        id: pane
        property int turn: 0                                     // when it comes while the bar awakens
        property real long_: 0                                   // as long as it wants to be
        property real now: long_
        Behavior on now { enabled: Motion.on && panes.bar.wake >= 1; SmoothedAnimation { velocity: -1; duration: Motion.pace(420) } }
        readonly property real drop: panes.lower - panes.upper
        readonly property real open: panes.bar.wakeP(turn)       // first a drop, then it spreads
        property point moon: Qt.point(0, 0)
        property real moonSize: 0                                // 0: no moon in it
        readonly property int room: 28                           // beside the glass, for its shadow to run out
        z: -6; width: drop + (now - drop) * open; height: panes.lower; opacity: Math.min(1, open * 2.5)
        ShaderEffect {
            x: -pane.room; width: pane.width + 2 * pane.room; height: panes.lower + 36      // below the moon the glass hangs lower; the bar's window ends 1 px under this
            property size res: Qt.size(width, height)
            property vector4d box: Qt.vector4d(pane.room, panes.upper, pane.room + pane.width, panes.lower)
            property vector4d moon: Qt.vector4d(pane.room + pane.moon.x - pane.x, pane.moon.y, pane.moonSize > 0 ? pane.moonSize / 2 - 1 : 0, 15)
            property real from: pane.x - pane.room - panes.mid
            property real solid: Theme.barFrost.a
            property real aurora: Config.barSheen
            property real time: 200 + drift.p
            property real flash: panes.bar.gleam
            property real far: panes.far
            property color glass: Painted.sky[0]
            property color low: Painted.sky[1]
            property color haze: Painted.sky[2]
            property color light: Painted.tones[2]
            property color hem: SkyHours.clock.hem
            property color tip: SkyHours.clock.tip
            property color news: panes.bar.news
            fragmentShader: Quickshell.shellPath("shaders/bar-pane.frag.qsb")
        }
    }
    SlowPhase { id: drift; calm: true; wrap: false; rate: Math.max(0.25, Config.animSpeed) * Config.barSheenSpeed; running: panes.tide.running }
    Timer { interval: 5000; running: Motion.covered && drift.p > 100000; onTriggered: drift.p %= 36000 }      // for the 32 bits of the shader, as the twig (Bar.qml)
    Pane { id: leftPane; turn: 0; x: panes.brink; long_: 22 + panes.leftSigns.width + 18 }
    Pane { id: rightPane; turn: 2; x: panes.bar.width - panes.brink - width; long_: 18 + panes.rightSigns.width + 22 }
    Pane {
        id: midPane
        turn: 1; readonly property real half: 22 + 18 + Math.ceil(Math.max(figures.room, panes.weather.visible ? Math.ceil(panes.weather.width / 8) * 8 : 0)) + 16
        property real before: panes.timers.width > 1 ? Math.ceil(panes.timers.width) + 26 : 0      // timers left of the clock
        Behavior on before { enabled: Motion.on && panes.bar.wake >= 1; SmoothedAnimation { velocity: -1; duration: Motion.pace(420) } }
        readonly property real after: panes.media.width + 26 * Math.min(1, panes.media.width / 60)      // what plays right of the weather: grows by itself
        readonly property real arm: (drop + (now - drop) * open) / 2      // so far it goes from the moon, without timers and music
        long_: 2 * half; width: drop + (now - drop + before + after) * open; x: panes.mid - drop / 2 - ((now - drop) / 2 + before) * open
        moon: Qt.point(panes.mid, panes.moon.y + panes.moon.parent.y + moonSize / 2); moonSize: panes.moon.size
    }
    // the clock has the room of the widest figures, so that its pane does not change with every minute
    FontMetrics {
        id: figures
        font: panes.clock.font
        readonly property real digit: Math.ceil(Math.max.apply(null, "0123456789".split("").map(function(d) { return figures.advanceWidth(d) })))
        readonly property real room: panes.bar.clock.split("").reduce(function(w, c) { return w + (c >= "0" && c <= "9" ? figures.digit : figures.advanceWidth(c)) }, 0)
    }

    // the panes and the moon take the pointer, the panes up to the edge of the screen; what lies between them belongs to the windows
    component Hold: Item { property Item pane; x: pane.x; width: pane.width; height: panes.lower }
    Hold { id: leftHold; pane: leftPane }
    Hold { id: midHold; pane: midPane }
    Hold { id: rightHold; pane: rightPane }
    readonly property Region holds: Region { Region { item: leftHold } Region { item: midHold } Region { item: rightHold } Region { item: panes.moon } }
    readonly property Region blur: Region {
        component Blur: Region {      // round at both ends, and a little smaller than the pane: its steps lie under the rim
            id: blur
            property Item pane
            readonly property bool on: blur.pane.open > 0.01
            readonly property int d: panes.lower - panes.upper - 2
            Region { x: Math.round(blur.pane.x) + 1 + blur.d / 2; y: panes.upper + 1; width: blur.on ? Math.round(blur.pane.width) - 2 - blur.d : 0; height: blur.on ? blur.d : 0 }
            Region { shape: RegionShape.Ellipse; x: Math.round(blur.pane.x) + 1; y: panes.upper + 1; width: blur.on ? blur.d : 0; height: width }
            Region { shape: RegionShape.Ellipse; x: Math.round(blur.pane.x + blur.pane.width) - 1 - blur.d; y: panes.upper + 1; width: blur.on ? blur.d : 0; height: width }
        }
        Blur { pane: leftPane }
        Blur { pane: midPane }
        Blur { pane: rightPane }
    }

    // the twigs: each grows out of the rim of its pane, round the outer end and on under the signs, or round the moon. Blossoms hang before the moon
    // too. News runs along rims and twigs as a light.
    component Twig: ShaderEffect {
        id: twig
        property string piece: ""
        property var source: Image { source: Quickshell.shellPath("assets/painted/bar-pane-" + twig.piece + ".png"); smooth: true; mipmap: true }
        property size res: Qt.size(width, height)
        property real from: x - panes.mid
        property real root: 0
        property real time: 200 + panes.tide.p
        property real flash: panes.bar.gleam
        property real far: panes.far
        property real grown: panes.bar.wake
        property real reach: 0
        property real wide: reach                // how long it will be when the pane has come to rest
        property var groups: []                  // where blossoms stand on its thin part, from and to: what a pane is too short for stays away
        property real rich: { for (var i = 0; i < groups.length; i++) if (wide < groups[i][1] + 24) return groups[i][0]; return width }
        Behavior on rich { enabled: Motion.on && panes.bar.wake >= 1; SmoothedAnimation { velocity: -1; duration: Motion.pace(700) } }
        property point rims: Qt.point(panes.upper, panes.lower)
        property color shade: Painted.tones[0]
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color gold: Theme.gold
        property color ink: panes.bar.calm
        property color news: panes.bar.news
        z: -4
        fragmentShader: Quickshell.shellPath("shaders/bar-pane-twig.frag.qsb")
    }
    Twig { piece: "left"; opacity: leftPane.opacity; width: 300; height: 50; x: leftPane.x - 20; reach: leftPane.width - 2; wide: leftPane.long_ - 2; groups: [[86, 114], [162, 210], [238, 252]] }
    Twig { piece: "right"; opacity: rightPane.opacity; width: 300; height: 50; x: rightPane.x + rightPane.width + 20 - width; root: 1; reach: rightPane.width - 2; wide: rightPane.long_ - 2; groups: [[54, 96], [136, 180], [228, 242]] }
    Twig { piece: "moon"; opacity: midPane.opacity; width: 260; height: 50; x: panes.mid - 130; root: 0.5; reach: Math.max(24, midPane.arm - 22); wide: midPane.half - 22; groups: [[52, 80]] }
    Twig { piece: "front"; parent: panes.over; width: 260; height: 50; x: panes.mid - 130; z: 11; root: 0.5; opacity: panes.bar.wakeP(1) }

    // between the panes the light flies over the water, like a falling star from one to the next
    component Spark: Item {
        id: spark
        property int way: 1
        readonly property real from: way > 0 ? midPane.x + midPane.width - panes.mid : panes.mid - midPane.x
        readonly property real to: way > 0 ? rightPane.x - panes.mid : panes.mid - leftPane.x - leftPane.width
        readonly property real gone: panes.bar.gleam * panes.far
        readonly property real p: (gone - from) / Math.max(1, to - from)
        visible: panes.bar.gleam > 0 && p > 0 && p < 1; z: -7; opacity: Math.min(1, 5 * p, 5 * (1 - p)) * midPane.opacity
        x: panes.mid + way * gone; y: panes.bar.level - 7 * Math.sin(Math.PI * p); rotation: way * (p - 0.5) * 2
        Rectangle {
            readonly property real long_: Math.min(90, spark.p * (spark.to - spark.from))
            x: spark.way > 0 ? -long_ : 0; y: -0.6; width: long_; height: 1.2; antialiasing: true
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: spark.way > 0 ? 0 : 1; color: Qt.alpha(panes.bar.news, 0) }
                GradientStop { position: spark.way > 0 ? 1 : 0; color: Qt.alpha(Qt.tint(panes.bar.news, Qt.alpha(Painted.tones[2], 0.4)), 0.9) } }
        }
        Rectangle { x: -1.4; y: -1.4; width: 2.8; height: 2.8; radius: 1.4; antialiasing: true; color: Qt.tint(panes.bar.news, Qt.alpha(Painted.tones[2], 0.6)) }
    }
    Spark { way: -1 }
    Spark { way: 1 }

    // now and then a petal lets go
    Rectangle {
        readonly property real p: Math.min(1, panes.breeze.p * 11)
        readonly property int turn: Math.floor(panes.tide.p / 43)
        readonly property var spots: [-30, panes.mid - 36, 36, 32 - panes.mid, -44, 78 - panes.mid, panes.mid - 100, -22]
        visible: p < 1 && p > 0; z: -3; width: 5.4; height: 3; radius: 1.5; antialiasing: true; color: Painted.tones[2]
        x: panes.mid + spots[turn % spots.length] - 16 * p + 5 * Math.sin(p * 8); y: panes.lower + 4 + 22 * p * (0.4 + 0.6 * p); rotation: 20 + 260 * p; opacity: Math.min(1, p * 9) * (1 - p) * 1.4
        transform: Scale { origin.y: 1.5; yScale: 0.4 + 0.6 * Math.abs(Math.cos(8 * panes.breeze.p * 11)) }
    }
}
