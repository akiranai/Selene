import "."
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Carousel particle-dissolve curtain (carousel-final/). A fullscreen Top-of-Overlay surface
// shown only while CarouselManager.transitioning — renders the particle + central-anchor
// shaders over the disc region, hiding the underlying window swap. Click-through (empty mask).
// The shader item is a 720px square (covers the particle range; square = no aspect distortion;
// fullscreen 240-iteration loops would be far too heavy). Reduced motion → no particles.
PanelWindow {
    id: root
    // on the lake the clock itself stays: no light in its middle, and no window to build in the middle of a change
    visible: CarouselManager.transitioning && Config.menuScene === "nebula" && !CarouselManager.reduced

    // drive the carousel from outside (keybinds, scripts, tests)
    IpcHandler {
        target: "carousel"
        function next(): void { CarouselManager.next() }
        function prev(): void { CarouselManager.prev() }
    }
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:carousel"
    mask: Region {}   // purely visual → desktop/surfaces stay interactive

    function v3(c) { return Qt.vector3d(c.r, c.g, c.b) }
    readonly property var fromS: CarouselManager.surfaces[CarouselManager.fromIdx]
    readonly property var toS:   CarouselManager.surfaces[CarouselManager.toIdx]
    readonly property string shaderDir: "file://" + Quickshell.shellDir + "/shaders/"

    // The transition is now: continuous shared nebula (selene:backdrop) + a comet sweeping
    // across it (in that nebula shader) + the outgoing/incoming discs cross-dissolving. The
    // old particle curtain is retired. Only the central gold anchor remains here, on top.

    // ── central gold anchor ──
    ShaderEffect {
        anchors.centerIn: parent
        width: 90; height: 90
        visible: !CarouselManager.reduced
        fragmentShader: root.shaderDir + "carousel-anchor.frag.qsb"
        property real intensity: Math.max(0, 1.0 - Math.abs(CarouselManager.progress - 0.5) * 2.5)
        blending: true
    }
}
