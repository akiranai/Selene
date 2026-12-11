import "."
import ".."   // shell-root module
import QtQuick

// Radial stardust burst — the toast dissolve flourish, reusable. Centre it on
// the thing that just happened (launched app, switched device, unlocked moon)
// and call burst(). Sparks are the neutral baked sprite (palette doctrine:
// accents stay procedural — pass a tint for the under-glow only).
//
//   Stardust { id: dust; anchors.centerIn: icon }
//   onLaunched: dust.burst()
Item {
    id: root
    property color tint: Theme.gold
    property int   count: 8
    property real  travel: 34       // px each spark flies
    property int   life: 520        // ms
    property real  sparkSize: 11
    width: 2; height: 2             // anchor point — sparks overflow freely

    property real seed: 0
    property real p: 0
    function burst() {
        seed = Math.random() * 360
        rep.model = 0; rep.model = count   // re-roll spark angles
        if (Motion.on) anim.restart()
    }
    NumberAnimation { id: anim; target: root; property: "p"; from: 0.001; to: 1; duration: root.life; easing.type: Easing.OutCubic }

    // soft accent under-glow that blooms and dies with the burst
    Rectangle {
        anchors.centerIn: parent
        property real d: 18 + 26 * root.p
        width: d; height: d; radius: d / 2
        color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.22 * (1 - root.p))
        visible: root.p > 0 && root.p < 1
    }
    Repeater {
        id: rep
        model: 0
        Image {
            required property int index
            readonly property real ang: (root.seed + index * 360 / Math.max(1, rep.count)) * Math.PI / 180
            source: Config.assetUrl("ui/stardust-spark.png")
            width: root.sparkSize; height: root.sparkSize
            sourceSize: Qt.size(22, 22)
            x: 1 - width / 2 + Math.cos(ang) * root.travel * root.p
            y: 1 - height / 2 + Math.sin(ang) * root.travel * root.p
            opacity: root.p < 1 ? (1 - root.p) : 0
            rotation: index * 45 + root.p * 110
            visible: root.p > 0 && root.p < 1
        }
    }
}
