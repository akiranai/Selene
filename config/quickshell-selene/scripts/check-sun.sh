#!/usr/bin/env bash
# check-sun.sh - sun-logic.js against known sunrises and sunsets.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
TZ=Europe/Paris bash scripts/js-check.sh sun-logic.js <<'J'
function near(what, got, want) { is(what + " (" + got.toFixed(2) + ")", Math.abs(got - want) < 0.15, true) }
var p = [48.85, 2.35]
var w = sunTimes(new Date(2026, 11, 21), p[0], p[1]), s = sunTimes(new Date(2026, 5, 21), p[0], p[1])
near("Paris, winter sunrise 8:41", w.rise, 8.68); near("Paris, winter sunset 16:56", w.set, 16.93)
near("Paris, summer sunrise 5:47", s.rise, 5.78); near("Paris, summer sunset 21:58", s.set, 21.97)
function at(h, m) { return part(new Date(2026, 11, 21, h, m || 0), p[0], p[1]) }
is("the four parts of a day", [at(3), at(8, 30), at(12), at(17), at(22)], ["night", "dawn", "day", "dusk", "night"])
is("dimmed from sunset to sunrise", [isNight(new Date(2026, 11, 21, 8, 0), 48.85, 2.35), isNight(new Date(2026, 11, 21, 12, 0), 48.85, 2.35), isNight(new Date(2026, 11, 21, 17, 30), 48.85, 2.35)], [true, false, true])
is("polar night and midnight sun", [part(new Date(2026, 11, 21, 12), 78, 15), part(new Date(2026, 5, 21, 0), 78, 15)], ["night", "day"])
is("southern polar summer", part(new Date(2026, 11, 21, 0), -78, 15), "day")
J
