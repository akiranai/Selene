import "."
import ".."
import QtQuick
import "../.."

// Petals, whole blossoms or leaves: the pointer shakes them loose, each falls in its own way (Falling.qml), with a little gold dust between them
Item {
    id: root
    property var way
    readonly property real k: Config.cursorTrailSize
    readonly property real stay: Config.cursorTrailStay
    property real life: 1.0
    readonly property bool busy: petals.busy || gold.busy
    // which, how many beside as many petals, half their length: at least, and how much more. Leaves have the colours of the season; in winter only a few dry ones are left
    readonly property var falls: ({ petal: ["petal", 1, 5.0, 5.4], flower: ["flower", 0.62, 7.2, 4.4], leaf: [["green", "green", "red", "dry"][Effects.fxSeason], Effects.fxSeason === 3 ? 0.36 : 0.70, 8.4, 5.6] })[Config.trailPetalsShape]
    property real walked: 0
    property real next: 30
    property real last: -9
    Connections { target: root.way || null; function onWent(x0, y0, x1, y1, dt) {
        var w = root.way, f = root.falls, m = Config.trailPetalsMany * f[1], n = petals.list.length / m; gold.along(x0, y0, x1, y1, w.time, dt, w.speed); root.walked += Math.hypot(x1 - x0, y1 - y0); if (root.walked < root.next / m || n > 31 || w.time - root.last < (0.045 + 0.10 * n * n / 1024) / m) return
        var a = 6.283 * Math.random(); root.walked = 0; root.next = 20 + 46 * Math.random(); root.last = w.time
        petals.drop(w.time, x1 + 5 * Math.cos(a), y1 + 5 * Math.sin(a), w.vx + 45 * Math.cos(a), w.vy + 45 * Math.sin(a), root.k * (f[2] + f[3] * Math.pow(Math.random(), 1.3)), root.stay * (2.7 + 1.7 * Math.random()), f[0])
    } }
    function step(dt) { petals.step(way.time); gold.step(way.time) }
    Puffs { id: gold; anchors.fill: parent; each: 2; gap: 24; life: 1.7 * root.stay; fall: 20; spread: 30 * root.k; size: 0.75 * root.k }
    // the wind outside, in px a second: even a storm lets them float. It blows away from where it comes from; from the north or south a little of it still goes sideways
    readonly property real outside: { var s = -Math.sin(WeatherData.windDir * Math.PI / 180); return 70 * (1 - Math.exp(-WeatherData.windSpeed / 38)) * (s < 0 ? Math.min(s, -0.3) : Math.max(s, 0.3)) }
    Falling { id: petals; anchors.fill: parent; leafy: Config.trailPetalsShape === "leaf"; gusts: Config.trailPetalsWind === "real" && WeatherData.live; wind: gusts ? root.outside : Config.trailPetalsWind === "none" ? 0 : 8 }
}
