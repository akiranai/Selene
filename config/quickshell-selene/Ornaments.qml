pragma Singleton
import Quickshell
import QtQuick
import "almanac-logic.js" as Almanac
import "."

// Ornaments — the colours of the engraved ornaments.
// The cartouche in assets/ui/engraved/ is a TONE map; EngravedTitle.qml tints it with the four
// colours below (derived from Theme, so it follows the accent live). The star (Glint.qml) is cold
// colour. Both always load from the bundle: they need no other picture for another palette.
QtObject {
    id: root

    function url(name) { return "file://" + Quickshell.shellPath("assets/ui/engraved/" + name + ".png") }

    // tone curve stops: shadow → body → highlight → crown
    function _mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    readonly property color deep: Qt.rgba(Theme.deepgold.r * 0.45, Theme.deepgold.g * 0.45, Theme.deepgold.b * 0.45, 1)
    readonly property color gold: _mix(Theme.gold, Theme.deepgold, 0.30)
    readonly property color hi:   Qt.rgba(Theme.gold.r, Theme.gold.g, Theme.gold.b, 1)
    readonly property color pale: _mix(Theme.gold, Theme.moonstone, 0.60)

    // 0 new, 0.5 full
    function phaseFrac(d) { return Almanac.phaseAt(d.getTime()) }

}
