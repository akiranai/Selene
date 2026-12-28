#!/usr/bin/env bash
# check-battery.sh - battery-logic.js: when a low battery is announced, and with which words.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh battery-logic.js <<'J'
function run(levels) { var w = 100; return levels.map(function(p) { var t = due(p, w); if (t) w = t; return t }) }
is("each once on the way down", run([21, 20, 19, 11, 10, 9, 6, 5, 4, 2]), [0, 20, 0, 0, 10, 0, 0, 5, 0, 0])
is("woken from sleep nearly empty: only the last", run([40, 4, 3]), [0, 5, 0])
is("a level that wavers does not repeat it", run([20, 21, 20, 10, 11, 10]), [20, 0, 0, 10, 0, 0])
is("what happens when empty", ["PowerOff", "Hibernate", "HybridSleep", "Suspend", "Ignore", ""].map(ending), ["willPowerOff", "willSleep", "willSleep", "willSleep", "", "willPowerOff"])
J
