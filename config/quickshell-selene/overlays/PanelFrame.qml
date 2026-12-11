import "."
import QtQuick

// Panel frame for rectangular panels. Fill the host panel with this.
//   engraved (default, Config.ornaments): the engraved set's panel frame — engraved outer rule,
//     inner hairline, a fine tick track on the edges, corner brackets with pearls — tiled so the
//     ticks never stretch, tinted from Theme; star glints twinkle at the corners. Pick `radius`
//     to match the host's corner (10 / 12 / 18 baked).
//   classic: the older ornate nine-patch (gold filament, filigree curls, gem studs) as before.
Item {
    id: root
    property real frameOpacity: 0.9
    property int radius: 12
    property bool forceClassic: false
    readonly property bool engraved: Ornaments.engraved && !forceClassic
    readonly property int _r: radius <= 11 ? 10 : (radius <= 15 ? 12 : 18)

    // ── engraved ──
    Engraved {
        anchors.fill: parent
        visible: root.engraved
        piece: "panel-frame-" + root._r
        mode: "nine"; border: 46; margin: 6
        opacity: root.frameOpacity
    }
    Glint { visible: root.engraved; x: -width / 2 + 3; y: -height / 2 + 3; size: 12; seed: 1 }
    Glint { visible: root.engraved; x: parent.width - width / 2 - 3; y: parent.height - height / 2 - 3; size: 12; seed: 4 }
    Glint { visible: root.engraved; x: parent.width - width / 2 - 3; y: -height / 2 + 3; size: 8; seed: 7 }
    Glint { visible: root.engraved; x: -width / 2 + 3; y: parent.height - height / 2 - 3; size: 8; seed: 13 }

    // ── classic ──
    BorderImage {
        anchors.fill: parent
        visible: !root.engraved
        source: visible ? Config.assetUrl("ui/panel-frame.png") : ""
        border { left: 48; top: 48; right: 48; bottom: 48 }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: true
        opacity: root.frameOpacity
    }
}
