import "."
import QtQuick

// Genshin-style bloom — a white-hot core inside a wide tinted halo, breathing
// softly (the Archives "glowing book" treatment). Parent it inside the element
// that should glow; it sits behind the content and sizes to the parent + pad.
// Painted with Canvas radial gradients: the Qt5Compat RadialGradient version
// showed its square item bounds over dark backdrops.
Item {
    id: root
    property bool active: true
    property color tint: Theme.gold
    property real pad: 10
    property real boost: 1.0   // alpha multiplier — raise when an opaque tile hides the core

    anchors.centerIn: parent
    width: Math.max(parent ? parent.width : 0, parent ? parent.height : 0) + pad * 2
    height: width
    z: -1
    visible: active

    Canvas {
        id: bloomCanvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d"); ctx.reset()
            var c = width / 2, t = root.tint
            var b = function(a) { return Math.min(1, a * root.boost) }
            var rgb = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
            var halo = ctx.createRadialGradient(c, c, 0, c, c, c)
            halo.addColorStop(0,    "rgba(" + rgb + "," + b(0.5) + ")")
            halo.addColorStop(0.55, "rgba(" + rgb + "," + b(0.14) + ")")
            halo.addColorStop(1,    "rgba(" + rgb + ",0)")
            ctx.fillStyle = halo
            ctx.beginPath(); ctx.arc(c, c, c, 0, 2 * Math.PI); ctx.fill()
            var core = ctx.createRadialGradient(c, c, 0, c, c, c * 0.45)
            core.addColorStop(0,   "rgba(255,255,255," + b(0.55) + ")")
            core.addColorStop(0.5, "rgba(255,255,255," + b(0.10) + ")")
            core.addColorStop(1,   "rgba(255,255,255,0)")
            ctx.fillStyle = core
            ctx.beginPath(); ctx.arc(c, c, c * 0.45, 0, 2 * Math.PI); ctx.fill()
        }
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        Connections {
            target: root
            function onTintChanged() { bloomCanvas.requestPaint() }
            function onBoostChanged() { bloomCanvas.requestPaint() }
        }
    }
    SequentialAnimation on scale {
        running: root.active && Motion.on; loops: Animation.Infinite
        NumberAnimation { to: 1.1; duration: 1700; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1700; easing.type: Easing.InOutSine }
    }
}
