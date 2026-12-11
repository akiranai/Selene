import "."
import ".."   // shell-root module — Config / Motion from any subdir
import Quickshell
import QtQuick

// DiscCrown — the launcher's clock dial carried to every disc: the engraved outer ring
// (dial-ring-outer, the same baked art as DialRings) and the great moon standing at this
// disc's hour on the dial. The carousel is a clock: launcher's moon crowns 12 o'clock, each
// next disc's moon stands 40° further round (9 discs = one turn of the night). Settled art:
// nothing spins or replays on open — it fades in with the disc's own clock (`prog`), so a
// swap arrival shows it already in place. Decor packs override either slot by file name.
Item {
    id: root
    property real discSize: 520
    property real prog: 1                    // the host's open clock 0..1 (opacity only)
    property int  hourIndex: 0               // carousel position (CarouselManager.surfaces order)

    readonly property real u: discSize / 520
    readonly property real orbitR: (258 + 50) * u
    readonly property real angle: -90 + hourIndex * 40
    readonly property real fade: { var t = Math.max(0, Math.min(1, prog / 0.45)); return t * t * (3 - 2 * t) }

    function slot(name) { return Config.decorUrl(name) || Config.assetUrl("ui/" + name + ".png") }
    function bundled(name) { return "file://" + Quickshell.shellPath("assets/ui/" + name + ".png") }
    Connections {
        target: Config
        function onAssetVersionChanged() { ring.useBundled = false; moon.useBundled = false }
        function onDecorFilesChanged()   { ring.useBundled = false; moon.useBundled = false }
    }

    anchors.centerIn: parent
    width: discSize; height: discSize

    Image {
        id: ring
        anchors.centerIn: parent
        width: 580 * root.u; height: width
        property bool useBundled: false
        source: useBundled ? root.bundled("dial-ring-outer") : root.slot("dial-ring-outer")
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(1160, 1160)
        smooth: true; mipmap: true; asynchronous: true
        rotation: 0                              // the launcher's settled orientation (finials on the cardinals)
        opacity: root.fade
    }
    Image {
        id: moon
        width: 96 * root.u * 0.8; height: width
        x: root.width / 2 + Math.cos(root.angle * Math.PI / 180) * root.orbitR - width / 2
        y: root.height / 2 + Math.sin(root.angle * Math.PI / 180) * root.orbitR - height / 2
        property bool useBundled: false
        source: useBundled ? root.bundled("glyph-moon") : root.slot("glyph-moon")
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(192, 192)
        smooth: true; mipmap: true; asynchronous: true
        opacity: root.fade
    }
}
