#!/usr/bin/env bash
# check-trail.sh - overlays/trails/pack.js: how the pointer stands when the plugin turns, leans or stretches it (its trail leaves at the back), and the drawn line
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh overlays/trails/pack.js <<'J'
var set = { length: 20, full: 60, tilt: 1000, stretch: 3000 }, o, m, i
function back(m) { return [Math.round(7 * m[0] + 13 * m[1]), Math.round(7 * m[2] + 13 * m[3])] }      // the notch between its wings, px from the tip
function go(mode, vx, vy, s) { o = {}; for (i = 0; i <= 60 * s; i++) m = pose(o, mode, set, 100 + vx * i / 60, 100 + vy * i / 60, i / 60); return m }
is("without the plugin it stands as it is drawn", back(go("", 900, 900, 1)), [7, 13])
is("turning: pulled to the right it points there, its back is on the left", back(go("rotate", 600, 0, 1)), [-13, 7])
is("and it stays like that when it rests", back(pose(o, "rotate", set, o.x, o.y, 9)), [-13, 7])
is("pulled down (a hand is never quite straight), its back is above", back(go("rotate", 6, 600, 1)), [-7, -13])
is("pulled up, it stands as it is drawn", back(go("rotate", 0, -600, 1)), [7, 13])
o = {}; pose(o, "rotate", set, 0, 0, 0); m = pose(o, "rotate", set, 200, 0, 0.01); is("one long way in one step is enough to turn it", back(m), [-13, 7])
go("rotate", 600, 0, 1); carry(o, 5000, 900); is("put somewhere else it keeps its way", back(pose(o, "rotate", set, 5000, 900, 2)), [-13, 7])
function lean(m) { return Math.round(Math.atan2(m[2], m[0]) * 180 / Math.PI) }
is("leaning: as far as it may, at its speed and above", [lean(go("tilt", 1000, 0, 1)), lean(go("tilt", 4000, 0, 1)), lean(go("tilt", -4000, 300, 1))], [60, 60, -60])
is("at half that speed three quarters of it", lean(go("tilt", 500, 0, 1)), 45)
go("tilt", 1000, 0, 1); pose(o, "tilt", set, o.x, o.y, 1.05); is("upright again after a tenth of a second", lean(pose(o, "tilt", set, o.x, o.y, 1.17)), 0)
is("put somewhere else it does not lean", (pose(o = {}, "tilt", set, 0, 0, 0), carry(o, 3000, 0), lean(pose(o, "tilt", set, 3000, 0, 0.01))), 0)
is("stretching: twice as long along the way, half as wide", go("stretch", 3000, 0, 1).map(function(v) { return Math.round(v * 100) / 100 }), [2, 0, 0, 0.5])
is("the same downwards", go("stretch", 0, -9000, 1).map(function(v) { return Math.round(v * 100) / 100 }), [0.5, 0, 0, 2])

// the drawn line: newest first; "s" runs on by 1000 px more where the pen was lifted
var line = [{ x: 30, y: 0, s: 1030, t: 3 }, { x: 0, y: 0, s: 1000, t: 2 }, { x: 0, y: 500, s: -500, t: 1 }]
is("a line only where the pointer went", [joined(line[0], line[1]), joined(line[1], line[2])], [true, false])
is("half way along it", (function(p) { return [Math.round(p.x), Math.round(p.y), Math.round(p.dx)] })(on(line, 1015)), [15, 0, 1])
is("nothing between two places it hopped", on(line, 200), null)
// the path itself: which places of the pointer become points of it
function walk(places, least) { var p = [{ x: places[0][0], y: places[0][1], t: 0, s: 0 }], far = 0; for (var i = 1; i < places.length; i++) { var a = places[i - 1], b = places[i]
    far += Math.hypot(b[0] - a[0], b[1] - a[1]); put(p, a[0], a[1], { x: b[0], y: b[1], t: i / 144, s: far }, least) } return p }
var shake = []; for (i = 0; i <= 88; i++) { m = i % 22; shake.push([m <= 11 ? 15 * m : 15 * (22 - m), 0]) }      // four times 165 px to and back
var ends = walk(shake, 60).filter(function(p) { return p.x === 0 || p.x === 165 }).length; is("shaken to and fro it keeps every corner", ends, 9)
var line2 = []; for (i = 0; i <= 600; i++) line2.push([4 * i, 0]); m = walk(line2, 60); is("a straight way has a point every so many px, and never more than 64", [m.length, m[1].x - m[2].x, walk(line2, 9).length], [39, 64, 64])
m = walk([[0, 0], [30, 0], [50, 0], [58, 0]], 60); is("the newest point goes along with the pointer", [m.length, m[0].x, m[1].x], [2, 58, 0])
m = [{ x: 900, y: 0, t: 1, s: 1100 }, { x: 50, y: 0, t: 0, s: 50 }]; put(m, 900, 0, { x: 902, y: 0, t: 1.1, s: 1102 }, 60); is("after a hop the first step is a point of its own", m.length, 3)
var c = { due: 0 }, n = 0; for (i = 0; i < 1650; i++) n += ready(c, 0.00606, 1 / 144) ? 1 : 0; is("ten seconds of ticks a little faster than the screen: no picture is left out", n > 1400, true)
J
