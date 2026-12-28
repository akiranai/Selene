import "."
import ".."
import Quickshell
import QtQuick
import QtQuick.Window

// The frame of a window of the shell (Sheet.qml puts it round every one, and brings it in). Fill the host panel with this.
//   painted (the menus' "lake"): the clock's enamel band made narrow, a moon on each side.
//   engraved (Config.ornaments, with the earlier sky): the engraved set's panel frame — engraved outer rule,
//     inner hairline, a fine tick track on the edges, corner brackets with pearls — tiled so the
//     ticks never stretch, tinted from Theme; star glints twinkle at the corners. Pick `radius`
//     to match the host's corner (10 / 12 / 18 baked).
//   classic: the older ornate nine-patch (gold filament, filigree curls, gem studs) as before.
Item {
    id: root
    property real frameOpacity: 0.9
    property int radius: 12
    readonly property bool painted: Config.menuScene !== "nebula"
    property vector4d beads: Qt.vector4d(1, 1, 1, 1)      // moons at the top, right, bottom, left; left 2 = a full one
    property real at: 0                                   // the upper one, from the middle
    property color tone: "transparent"                    // laid over band and moons: an urgent message is rose
    readonly property bool moons: width >= 120 && height >= 90
    readonly property bool engraved: Ornaments.engraved && !painted
    readonly property int _r: radius <= 11 ? 10 : (radius <= 15 ? 12 : 18)

    // ── painted ──
    ShaderEffect {
        visible: root.painted
        anchors { fill: parent; margins: -8 }
        fragmentShader: Quickshell.shellPath("shaders/panel-rim.frag.qsb")
        property real radius: root.radius
        property real px: 1 / Math.max(1, Screen.devicePixelRatio)
        property real open: 1
        property real marg: 8
        property size size: Qt.size(width, height)
        property vector4d beads: root.moons ? root.beads : Qt.vector4d(0, 0, 0, 0)
        property real at: root.at
        property color ink: Qt.tint(Painted.ink, root.tone)
        property color gold: Theme.gold
        property color enamel: Qt.tint(Painted.tones[1], root.tone)
        property color glass: Painted.sky[0]
    }

    // ── engraved ──
    Engraved {
        anchors.fill: parent
        visible: root.engraved
        piece: "panel-frame-" + root._r
        mode: "nine"; border: 46; margin: 6
        opacity: root.frameOpacity
    }
    Glint { visible: root.engraved && root.frameOpacity > 0; x: -width / 2 + 3; y: -height / 2 + 3; size: 12; seed: 1 }
    Glint { visible: root.engraved && root.frameOpacity > 0; x: parent.width - width / 2 - 3; y: parent.height - height / 2 - 3; size: 12; seed: 4 }
    Glint { visible: root.engraved && root.frameOpacity > 0; x: parent.width - width / 2 - 3; y: -height / 2 + 3; size: 8; seed: 7 }
    Glint { visible: root.engraved && root.frameOpacity > 0; x: -width / 2 + 3; y: parent.height - height / 2 - 3; size: 8; seed: 13 }

    // ── classic ──
    BorderImage {
        anchors.fill: parent
        visible: !root.engraved && !root.painted
        source: visible ? Config.assetUrl("ui/panel-frame.png") : ""
        border { left: 48; top: 48; right: 48; bottom: 48 }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: true
        opacity: root.frameOpacity
    }
}
