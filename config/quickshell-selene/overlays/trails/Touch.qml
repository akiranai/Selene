import "."
import Quickshell
import QtQuick
import "../.."

// What a click leaves (Config.cursorClick): a few petals, some sparks, or a ring as on still water. One for each press, light, and over quickly
Item {
    id: root
    readonly property real k: Math.sqrt(Config.cursorTrailSize)       // the sliders of the trail count here too, but less
    readonly property real stay: Math.sqrt(Config.cursorTrailStay)
    property real time: 0
    property real last: 0                   // when the click before was, in ms by the clock on the wall: t stands still while nothing is to be seen
    readonly property int what: Tint.own ? 0 : Effects.fxSeason       // petals, green leaves, red leaves, snow
    readonly property bool busy: petals.busy || sparks.busy || rings.busy
    function press(t, x, y) {
        var now = Date.now(), soon = now - last < 450, r = Math.random, n, i, a, v; last = now; time = t
        if (Config.cursorClick === "ring") rings.drop(t, x, y)
        else if (Config.cursorClick === "sparks") sparks.drop(t, x, y, 0, 0, k, 1.9 * stay, soon)
        else for (i = 0, n = soon ? 2 : 3 + Math.floor(3 * r()); i < n; i++) {      // up and to the sides, one after the other, no two alike
            a = ((i + r()) / n - 0.5) * 2.4 + 0.3 * (r() - 0.5); v = k * (70 + 130 * r())
            petals.drop(t + 0.12 * r(), x + 4 * Math.sin(a), y - 3, v * Math.sin(a), -v * (0.45 + 0.55 * Math.cos(a)) - 14, k * [1, 1.4, 1.4, 1][what] * (4.2 + 3.8 * r()), stay * (1.7 + 0.9 * r()), ["petal", "green", "red", "snow"][what])
        }
    }
    function step(t) { time = t; petals.step(t); sparks.step(t) }
    Repeater {
        id: rings
        model: 8                            // that many at a time; the next click takes the oldest
        property real last: -9
        readonly property real seconds: 1.25 * root.stay
        readonly property bool busy: root.time - last < seconds
        function drop(t, x, y) { var o = itemAt(0); for (var i = 1; i < count; i++) if (itemAt(i).born < o.born) o = itemAt(i); o.x = x - o.width / 2; o.y = y - o.height / 2; o.seed = 0.01 + 0.98 * Math.random(); o.born = last = t }
        ShaderEffect {
            property real born: -9
            property real gone: (root.time - born) / rings.seconds
            property real seed: 0.5
            property real half_: 196
            property real tint: Tint.own ? 0.8 : 0.5
            width: 2 * half_ * root.k; height: width; visible: gone > 0 && gone < 1; fragmentShader: Quickshell.shellPath("shaders/click-ring.frag.qsb")
            readonly property var ink: Tint.trail; property color shade: ink.shade; property color middle: ink.middle; property color light: ink.light; property color low: ink.low; property color high: ink.high
        }
    }
    Falling { id: petals; anchors.fill: parent; leafy: Config.cursorClick === "petals" && (root.what === 1 || root.what === 2) }      // the painted leaves are read now, not at the first click: that one would leave nothing
    Sparks { id: sparks; anchors.fill: parent; up: 205 * root.k }
}
