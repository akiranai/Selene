import "."
import ".."   // shell-root module: SlowPhase
import QtQuick
import QtQuick.Window

// Glint — a four-point star from the engraved set (cold colour, never tinted). Twinkles slowly
// (opacity .55↔1, scale .9↔1.05) on its own hashed period/phase so a row of glints never
// pulses in step; still when motion is off, behind games, hidden, or `live: false`.
Item {
    id: root
    property int size: 8          // 5 | 8 | 12 (display px of the star's long spike)
    property int seed: 0
    property bool live: true
    readonly property bool twinkling: Motion.on && tw.running
    readonly property int period: 3500 + ((seed * 977) % 2500)
    property alias t: tw.p
    width: size * 2; height: size * 2

    Image {
        anchors.centerIn: parent
        width: root.size * 2; height: root.size * 2
        source: Ornaments.url("glint-" + root.size)
        smooth: true; mipmap: true; asynchronous: true
        readonly property real s: 0.5 + 0.5 * Math.sin(2 * Math.PI * root.t)
        opacity: root.twinkling ? 0.55 + 0.45 * s : 1
        scale: root.twinkling ? 0.9 + 0.15 * s : 1
    }
    SlowPhase {
        id: tw
        p: (root.seed * 0.6180339) % 1
        period: root.period
        running: root.live && !Effects.gamesActive && !Motion.covered && root.visible
                 && (root.Window.window ? root.Window.window.visible : false)
    }
}
