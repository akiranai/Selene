pragma Singleton
import Quickshell
import QtQuick
import "../.."

// The colours of what follows the pointer: those of the palette, or two of one's own (Config.cursorTrailTint)
Singleton {
    id: root
    readonly property bool own: Config.cursorTrailTint === "own"
    readonly property color first: hex(Config.cursorTrailColor) ? Config.cursorTrailColor : Theme.gold
    readonly property bool two: hex(Config.cursorTrailColor2)
    readonly property color second: two ? Config.cursorTrailColor2 : first
    readonly property Ink trail: own ? mine : Config.cursorTrailTint === "sky" && Effects.trailKind === "aurora" ? sky : palette      // that one is for the northern light alone
    readonly property Ink palette: Ink { shade: Painted.tones[0]; middle: Painted.tones[1]; light: Painted.tones[2]; low: Painted.sky[3]; high: Painted.sky[4]; warm: Painted.warm; gold: Qt.rgba(warm.r, warm.g * 0.84, warm.b * 0.56, 1); fresh: Qt.rgba(0.62, 1, 0.92, 1); rose: Qt.rgba(0.80, 0.52, 0.98, 1); clear: Qt.rgba(0.90, 1, 1, 1) }
    readonly property Ink mine: Ink { shade: root.mix(root.first, "#04050c", 0.86); middle: root.mix(root.first, "#04050c", 0.34); light: root.mix(root.first, "#ffffff", 0.68); low: root.first; high: root.second; warm: root.mix(root.second, "#ffffff", 0.40); gold: root.second; fresh: root.mix(root.first, "#ffffff", 0.45); rose: root.mix(root.second, "#ffffff", 0.40); clear: root.mix(root.first, "#ffffff", 0.86) }
    // the real northern light: the green of oxygen below, the violet of nitrogen above, and where they end a breath of rose
    readonly property Ink sky: Ink { shade: "#04140f"; middle: "#3f9a86"; light: "#e2fff0"; low: "#26d873"; high: "#7a3fd6"; warm: Painted.warm; gold: palette.gold; fresh: "#a4ffba"; rose: "#ee68c8"; clear: "#e6ffea"; reach: 0.16 }
    // leaves, from their shadow to their light: those of spring and summer, and those of autumn, which take the warm light of the palette. And the greenish ones among sparks
    readonly property var green: [Qt.rgba(0.025, 0.125, 0.125, 1), Qt.rgba(0.16, 0.46, 0.44, 1), Qt.rgba(0.36, 0.65, 0.50, 1), Qt.rgba(0.62, 0.84, 0.56, 1)]
    readonly property var red: { var w = palette.warm; return [Qt.rgba(0.23, 0.045, 0.07, 1), Qt.rgba(w.r * 0.56, w.g * 0.15, w.b * 0.15, 1), Qt.rgba(w.r * 0.98, w.g * 0.47, w.b * 0.19, 1), Qt.rgba(w.r, w.g * 0.86, w.b * 0.52, 1)] }
    readonly property color fly: Qt.rgba(0.86, 0.95, 0.52, 1)
    // fresh, rose, clear: what northern light adds to low, to high, and to the brightest place of its lower edge; reach: how much higher than usual low goes up in it
    component Ink: QtObject { property color shade; property color middle; property color light; property color low; property color high; property color warm; property color gold; property color fresh; property color rose; property color clear; property real reach: 0 }
    function hex(c) { return /^#[0-9a-fA-F]{6}$/.test(c || "") }      // the field in Settings may hold half a colour
    function mix(a, b, f) { a = Qt.color(a); b = Qt.color(b); return Qt.rgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, 1) }
}
