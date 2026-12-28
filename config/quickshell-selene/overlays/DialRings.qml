import "."
import ".."   // shell-root module — Config / Motion from any subdir
import Quickshell
import QtQuick

// DialRings — the launcher's clock dial: three engraved rings that spin against each
// other and click into alignment, while the sun sinks and the great moon rises to crown
// the dial. Pure presentation driven by one clock: `prog` 0 (closed) → 1 (open, settled).
// Art: assets/ui/dial-ring-*.png + glyph-*.png (scripts/build-dial-assets.py, palette-
// tinted); a user decor pack can override any slot by file name.
Item {
    id: root
    property real discSize: 520
    property real prog: 0          // story clock, driven by the host
    property bool plain: false     // a painted disc draws its own rings (DialFace): only sun and moon here
    property real walk: 0          // while menus change: how far the moon has walked, degrees; its size; how much of the sun is left
    property real moonSize: 1
    property bool moonHere: true   // another window draws it just now
    property real sunShare: 1
    property bool idle: false      // slow drift on the middle band once open

    readonly property real u: discSize / 520                 // design px → item px
    readonly property real orbitR: (258 + 50) * u            // sun/moon orbit: the moon crowns the top finial (tip r≈287)

    function clamp01(x) { return Math.max(0, Math.min(1, x)) }
    function smooth(a, b, x) { var t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t) }
    function easeOutBack(x) { var c1 = 1.25, c3 = c1 + 1; return 1 + c3 * Math.pow(x - 1, 3) + c1 * Math.pow(x - 1, 2) }
    function easeInOutCubic(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2 }
    function slot(name) { return Config.decorUrl(name) || Config.assetUrl("ui/" + name + ".png") }
    // themed-asset dirs made before the dial existed lack these files → fall back to the bundle
    function bundled(name) { return "file://" + Quickshell.shellPath("assets/ui/" + name + ".png") }
    // the fallback is a flag, not a source overwrite, so the slot binding survives: a palette
    // regen (assetVersion bump) or decor rescan retries the live slot
    function layerAt(i) { return [outerL, middleL, innerL, sunG, moonG][i] }
    function resetFallbacks() { for (var i = 0; i < 5; i++) layerAt(i).useBundled = false }
    Connections {
        target: Config
        function onAssetVersionChanged() { root.resetFallbacks() }
        function onDecorFilesChanged()   { root.resetFallbacks() }
    }

    // ring progress with a small overshoot "click"; settle = how far into rest
    readonly property real k: easeOutBack(clamp01((prog - 0.05) / 0.80))
    readonly property real settle: clamp01((prog - 0.05) / 0.80)
    readonly property real ringOpacity: smooth(0, 0.35, prog)

    // slow drift of the middle band: pauses (never snaps back) when the dial leaves idle;
    // the host zeroes it while hidden
    property real drift: 0
    Connections {   // stepped by the slow clock: a paused animation still woke the shell while closed
        target: Motion
        enabled: root.idle
        function onAmbientTick(dt) { root.drift = (root.drift + dt * 360 / 418) % 360 }   // ≈0.86°/s
    }
    readonly property real outerRot:  (1 - k) * 120
    readonly property real middleRot: -(1 - k) * 195 + drift
    readonly property real innerRot:  (1 - k) * 300

    // sun and moon sweep the same way round the orbit; the moon ends at 12 o'clock
    readonly property real sw: easeInOutCubic(clamp01((prog - 0.10) / 0.75))
    readonly property real sunAngle:  -90 - sw * 180
    readonly property real moonAngle:  90 - sw * 180 + walk
    readonly property real sunOpacity:  ringOpacity > 0 ? (1 - 0.85 * sw) * sunShare : 0
    readonly property real moonOpacity: moonHere ? (0.3 + 0.7 * sw) * ringOpacity : 0

    anchors.centerIn: parent
    width: discSize; height: discSize

    component Layer: Image {
        required property string slotName
        required property real displaySize
        anchors.centerIn: parent
        width: displaySize * root.u; height: width
        property bool useBundled: false
        source: root.plain ? "" : useBundled ? root.bundled(slotName) : root.slot(slotName)       // 9 MB that nobody would see
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(displaySize * 2, displaySize * 2)
        smooth: true; mipmap: true; asynchronous: true
        opacity: root.ringOpacity
        visible: !root.plain
    }
    Layer { id: outerL; slotName: "dial-ring-outer";  displaySize: 580; rotation: root.outerRot }
    Layer { id: middleL; slotName: "dial-ring-middle"; displaySize: 420; rotation: root.middleRot }
    Layer { id: innerL; slotName: "dial-ring-inner";  displaySize: 250; rotation: root.innerRot }

    component Glyph: Image {
        required property string slotName
        required property real displaySize
        required property real angle
        property real share: 1
        x: root.width / 2 + Math.cos(angle * Math.PI / 180) * root.orbitR - width / 2
        y: root.height / 2 + Math.sin(angle * Math.PI / 180) * root.orbitR - height / 2
        width: displaySize * share * root.u; height: width
        property bool useBundled: false
        source: useBundled ? root.bundled(slotName) : root.slot(slotName)
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(displaySize * 2, displaySize * 2)
        smooth: true; mipmap: true; asynchronous: true
    }
    Glyph { id: sunG; slotName: "glyph-sun";  displaySize: 80; angle: root.sunAngle;  opacity: root.sunOpacity }
    Glyph { id: moonG; slotName: "glyph-moon"; displaySize: 96; share: root.moonSize; angle: root.moonAngle; opacity: root.moonOpacity; visible: !small.visible }
    MoonWidget {
        id: small
        visible: root.plain && !Config.decorUrl("glyph-moon"); bezel: 2; glow: false; size: 31.2 * root.u
        x: root.width / 2 + Math.cos(root.moonAngle * Math.PI / 180) * root.orbitR - size / 2
        y: root.height / 2 + Math.sin(root.moonAngle * Math.PI / 180) * root.orbitR - size / 2
        opacity: root.moonOpacity
    }
}
