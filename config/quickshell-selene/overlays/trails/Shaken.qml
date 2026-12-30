import "."
import QtQuick
import "../.."

// What falls from the pointer while it is shaken large, if that is to be something of the season (Config.cursorDustKind): petals, sparks, leaves, snow; each with its own weight
Item {
    id: root
    readonly property int season: Effects.fxSeason
    readonly property real k: Math.sqrt(Config.cursorSize / 24)
    property real next: 0                   // when the next one may come off, in ms by the clock on the wall: t stands still while nothing is to be seen
    readonly property bool busy: pieces.busy || sparks.busy
    // at: where a point of the arrow is on the screen (px from its tip, at size 24); notch: the one between its wings; vx, vy: how fast it is flung. It comes off the lower edge and needs a push
    // to get out from behind the pointer, which lies over all of it. Sparks rise, so most of them come out at the sides, where nothing is above them
    function drop(t, at, notch, vx, vy) {
        var r = Math.random, side = 2 * r() - 1, far = Math.abs(side), wing = side < 0 ? [2.5, 21] : [15, 15], out = season === 1 && far > 0.3, high = 1 - 0.6 * r()
        var p = out ? at(wing[0] * high, wing[1] * high) : at(notch[0] + (wing[0] - notch[0]) * far, notch[1] + 1 + (wing[1] - notch[1] - 1) * far); next = Date.now() + (season === 1 ? 1.4 : 1) * (80 + 110 * r()) / Config.cursorDustMany
        if (season === 1) sparks.drop(t, p.x, p.y, vx + k * (out ? (side < 0 ? -1 : 1) * (36 + 60 * r()) : 40 * side), vy + k * (out ? -8 - 56 * r() : 50 + 30 * r()), k * (1.25 + 0.6 * r()), 2.2 + 1.2 * r())
        else pieces.drop(t, p.x, p.y, vx + k * (30 * side + 24 * (r() - 0.5)), vy + k * [24, 0, 24, 50][season], k * [5.6, 0, 8.4, 5.0][season] * (1 + 0.7 * r()), 2.3 + 1.2 * r(), ["petal", "", "red", "snow"][season])
    }
    function step(t) { pieces.step(t); sparks.step(t) }
    Falling { id: pieces; anchors.fill: parent; leafy: root.season === 2 }      // the painted leaves are read now, not when the first of them is to fall
    Sparks { id: sparks; anchors.fill: parent; each: 1; up: 0; late: 0; glow: 1 }
}
