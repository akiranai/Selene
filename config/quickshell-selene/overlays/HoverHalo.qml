import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import QtQuick

// Shared hover micro-interaction — a soft halo that blooms beneath any
// interactive pip/orb/icon, with a small dip while pressed. Parent it inside
// the interactive item and bind `hovered`/`pressed` to its hover/press state;
// it sizes itself to the parent plus `pad` and sits behind the content.
// Painted with a Canvas radial gradient — the Qt5Compat RadialGradient version
// showed its square item bounds over dark backdrops (same fix as GlowBloom).
Item {
    id: root
    property bool hovered: false
    property bool pressed: false
    property color tint: Theme.gold
    property real pad: 7
    property real strength: 0.38   // peak core alpha

    anchors.centerIn: parent
    width: Math.max(parent ? parent.width : 0, parent ? parent.height : 0) + pad * 2
    height: width
    z: -1
    opacity: hovered ? (pressed ? 0.85 : 1) : 0
    scale: hovered ? (pressed ? 0.88 : 1) : 0.7
    visible: opacity > 0.01

    Canvas {
        id: haloCanvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d"); ctx.reset()
            var c = width / 2, t = root.tint
            var rgb = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
            var g = ctx.createRadialGradient(c, c, 0, c, c, c)
            g.addColorStop(0,    "rgba(" + rgb + "," + root.strength + ")")
            g.addColorStop(0.45, "rgba(" + rgb + "," + root.strength * 0.3 + ")")
            g.addColorStop(1,    "rgba(" + rgb + ",0)")
            ctx.fillStyle = g
            ctx.beginPath(); ctx.arc(c, c, c, 0, 2 * Math.PI); ctx.fill()
        }
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        Connections {
            target: root
            function onTintChanged() { haloCanvas.requestPaint() }
            function onStrengthChanged() { haloCanvas.requestPaint() }
        }
    }

    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
    Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutBack } }
}
