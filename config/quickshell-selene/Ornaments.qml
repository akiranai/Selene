pragma Singleton
import Quickshell
import QtQuick
import "."

// Ornaments — the engraved ornament set's shared state (spec 2026-12-05-engraved-ornaments).
// Gold pieces in assets/ui/engraved/ are TONE maps; Engraved.qml tints them with the four
// colours below (derived from Theme, so the set follows the accent live). Star pieces
// (glint-*, moon-*) are cold colour. Pieces always load from the bundle: they're palette-
// independent, and a themed-assets dir made before this set has none of them.
// Config.ornaments: "engraved" (default) | "classic" (the older decor, unchanged).
QtObject {
    id: root
    readonly property bool engraved: Config.ornaments !== "classic"

    function url(name) { return "file://" + Quickshell.shellPath("assets/ui/engraved/" + name + ".png") }

    // tone curve stops: shadow → body → highlight → crown
    function _mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    readonly property color deep: Qt.rgba(Theme.deepgold.r * 0.45, Theme.deepgold.g * 0.45, Theme.deepgold.b * 0.45, 1)
    readonly property color gold: _mix(Theme.gold, Theme.deepgold, 0.30)
    readonly property color hi:   Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 1)
    readonly property color pale: _mix(Theme.gold, Theme.moonstone, 0.60)

    // workspace marks: the current one is full, occupied ones a first quarter, empty ones new
    function wsPhase(active, windows) { return active ? 4 : (windows > 0 ? 2 : 0) }

    // synodic phase 0..1 (0 new, 0.5 full) from the 2000-01-06 18:14 UTC new moon (as Lunaison)
    function phaseFrac(d) {
        var ref = Date.UTC(2000, 0, 6, 18, 14, 0)
        var p = ((d.getTime() - ref) / 86400000) / 29.530588853
        p = p % 1
        return p < 0 ? p + 1 : p
    }
    function phaseIndex(d) { return Math.round(phaseFrac(d) * 8) % 8 }
    property int today: phaseIndex(new Date())
    property Timer _tick: Timer {
        interval: 3600000; running: true; repeat: true
        onTriggered: root.today = root.phaseIndex(new Date())
    }
}
