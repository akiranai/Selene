.pragma library
// battery-logic.js - when Laptop.qml warns, and what it says will happen. Tested by check-battery.sh.

// the warning now due (20, 10 or 5), or 0: each is given once per discharge, and a deeper one takes its place
function due(pct, warned) {
    var t = pct <= 5 ? 5 : pct <= 10 ? 10 : pct <= 20 ? 20 : 100
    return t < warned ? t : 0
}
// UPower's critical action → the words for it; an unknown one is taken for the worst
function ending(action) {
    return action === "Hibernate" || action === "HybridSleep" || action === "Suspend" ? "willSleep" : action === "Ignore" ? "" : "willPowerOff"
}
