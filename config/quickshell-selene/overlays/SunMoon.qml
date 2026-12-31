import "."
import ".."   // shell-root module: Config
import Quickshell
import QtQuick

// SunMoon — while the launcher opens, the sun sinks and the little moon rises to crown its clock (DialFace). Pure presentation driven by one
// clock: `prog` 0 (closed) → 1 (open, settled). The sun is assets/ui/glyph-sun.png (scripts/build-dial-assets.py, in the palette's colours).
Item {
    id: root
    property real discSize: 520
    property real prog: 0          // story clock, driven by the host
    property real walk: 0          // while menus change: how far the moon has walked, degrees
    property bool moonHere: true   // another window draws it just now
    property real sunShare: 1      // … and how much of the sun is left

    readonly property real u: discSize / 520                 // design px → item px
    readonly property real orbitR: (258 + 50) * u            // sun/moon orbit: the moon crowns the top finial (tip r≈287)

    function clamp01(x) { return Math.max(0, Math.min(1, x)) }
    function smooth(a, b, x) { var t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t) }
    function easeInOutCubic(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2 }

    readonly property real settle: clamp01((prog - 0.05) / 0.80)       // how far into rest: the light round the rim waits for it
    readonly property real come: smooth(0, 0.35, prog)

    // sun and moon sweep the same way round the orbit; the moon ends at 12 o'clock
    readonly property real sw: easeInOutCubic(clamp01((prog - 0.10) / 0.75))
    readonly property real sunAngle:  -90 - sw * 180
    readonly property real moonAngle:  90 - sw * 180 + walk
    readonly property real sunOpacity:  come > 0 ? (1 - 0.85 * sw) * sunShare : 0
    readonly property real moonOpacity: moonHere ? (0.3 + 0.7 * sw) * come : 0

    anchors.centerIn: parent
    width: discSize; height: discSize

    Image {
        id: sun
        width: 80 * root.u; height: width
        x: root.width / 2 + Math.cos(root.sunAngle * Math.PI / 180) * root.orbitR - width / 2
        y: root.height / 2 + Math.sin(root.sunAngle * Math.PI / 180) * root.orbitR - height / 2
        opacity: root.sunOpacity
        // a palette's own picture may be missing: then the one that comes with Selene. A flag, not another source, so the next palette is tried again
        property bool useBundled: false
        Connections { target: Config; function onAssetVersionChanged() { sun.useBundled = false } }
        source: useBundled ? "file://" + Quickshell.shellPath("assets/ui/glyph-sun.png") : Config.assetUrl("ui/glyph-sun.png")
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(160, 160)
        smooth: true; mipmap: true; asynchronous: true
    }
    MoonWidget {
        bezel: 2; glow: false; size: 31.2 * root.u
        x: root.width / 2 + Math.cos(root.moonAngle * Math.PI / 180) * root.orbitR - size / 2
        y: root.height / 2 + Math.sin(root.moonAngle * Math.PI / 180) * root.orbitR - size / 2
        opacity: root.moonOpacity
    }
}
