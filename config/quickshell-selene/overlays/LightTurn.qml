import ".."
import "../paint-logic.js" as Paint
import QtQuick

// The colours of a painted lake (PaintedLake.qml), and how new ones arrive: their light spreads out from the moon over sky and
// water. Up to three nights can be on their way at once, one behind the other, like rings on water.
//   be(night)      these colours at once              follow(night)  the colours that are there turn into these, soon and quietly
//   to(night)      their light sets out from the moon                (a slider that is dragged)
// A night is what paint-logic.js makes of a palette's tokens.
Item {
    id: turn
    property bool gentle: Motion.on          // false: every change at once
    property int span: 1900                  // ms over the whole screen
    property var nights: []                  // oldest first, at most four
    property vector3d come: Qt.vector3d(0, 0, 0)      // how far the second, third and fourth have come, 0..1
    readonly property bool busy: nights.length > 1 || _aim !== null
    property var _set: []                    // when each of them set out
    property var _aim: null
    property real _now: 0

    function _near(a, b) { return !!a && !!b && a.every(function(v, i) { return Math.abs(v - b[i]) < 0.0015 }) }
    function _far(k) { return k < nights.length ? Paint.way((_now - _set[k]) * 1000 / span) : 0 }
    function _tell() { come = Qt.vector3d(_far(1), _far(2), _far(3)) }
    function _last(night) { nights = nights.slice(0, -1).concat([night]) }

    function be(night) { nights = [night]; _set = [_now]; _aim = null; _tell() }
    function to(night) {
        if (!gentle || nights.length === 0) return be(night)
        if (_aim === null && _near(night, nights[nights.length - 1])) return
        if (nights.length > 1 && _now - _set[_set.length - 1] < 0.16) { _aim = null; _last(night) }      // its light is still inside the moon: only other colours, nothing to see yet
        else if (nights.length >= 4) _aim = night                                                       // three under way already: the newest changes its colours on the way
        else { _aim = null; nights = nights.concat([night]); _set = _set.concat([_now]) }
        _tell()
    }
    function follow(night) { if (!gentle || nights.length === 0) be(night); else if (_near(night, nights[nights.length - 1])) _aim = null; else _aim = night }

    FrameAnimation {
        running: turn.busy
        onTriggered: {
            var dt = Math.min(frameTime, 0.05); turn._now += dt      // a stall must not swallow the way
            if (turn._aim) { var n = Paint.blend(turn.nights[turn.nights.length - 1], turn._aim, 1 - Math.exp(-dt / 0.11)); if (turn._near(n, turn._aim)) { n = turn._aim; turn._aim = null } turn._last(n) }
            while (turn.nights.length > 1 && turn._far(1) >= 1) { turn._set = turn._set.slice(1); turn.nights = turn.nights.slice(1) }
            turn._tell()
        }
    }
    onGentleChanged: if (!gentle && nights.length) be(_aim || nights[nights.length - 1])

    // two sheets of figures for the shader: 0 sky top, sky low, haze, shade, and lying under them the high aurora; 1 middle, light, warm, low aurora
    function sheet(all, k, second) {
        var n = all[k] || all[0]; if (!n) return Qt.matrix4x4()
        var c = second ? [12, 15, 18, 21] : [0, 3, 6, 9], row = function(j) { return c.map(function(i) { return n[i + j] }) }, r = row(0), g = row(1), b = row(2)
        return Qt.matrix4x4(r[0], r[1], r[2], r[3], g[0], g[1], g[2], g[3], b[0], b[1], b[2], b[3], second ? 0 : n[24], second ? 0 : n[25], second ? 0 : n[26], 0)
    }
}
