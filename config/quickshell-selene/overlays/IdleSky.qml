import "."
import ".."
import Quickshell
import QtQuick

// The sky behind the screensaver "Orbit": the one of Super+Tab, a little calmer. Drifting stars, northern light, the painted sea of clouds
// along the lower edge, two dark globes, mist.
Item {
    id: sky
    property real time: 0
    readonly property point heart: Qt.point(0.5, 0.99)      // what the clouds turn round
    readonly property var globes: [ {x: 0.90, y: 0.80, d: 96, v: 0.5, far: 0.1, t: 200, tilt: -0.42}, {x: 0.10, y: 0.24, d: 44, v: 0.3, far: 0.45, t: 220, tilt: 0.1} ]
    readonly property real k: Math.max(0.85, height / 1080)
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Quickshell.shellPath("shaders/arcanum-sky.frag.qsb")
        property real time: sky.time
        property size res: Qt.size(width, height)
        property point par: Qt.point(0, 0)
        property color skyTop: Painted.sky[0]
        property color skyLow: Painted.sky[1]
        property color haze: Painted.sky[2]
        property color aurA: Painted.sky[3]
        property color aurB: Painted.sky[4]
        property color gold: Theme.gold
    }
    Image { id: seaSrc; visible: false; source: Quickshell.shellPath("assets/painted/sea.png") }
    ShaderEffect {
        readonly property real off: Math.abs(sky.heart.x - 0.51) * sky.width
        width: sky.width * 1.06 + 2 * off; height: Math.min(width * 640 / 1536, sky.height * 0.785)
        x: (sky.heart.x + 0.001) * sky.width - width * 0.51; y: sky.height * (sky.heart.y - 0.02) - height * centre.y
        fragmentShader: Quickshell.shellPath("shaders/painted-sea.frag.qsb")
        property var source: seaSrc
        property real phase: (sky.time / 26) % 1
        property real twist: 0.55
        property real squash: 0.62
        property real strength: 0.70
        property point centre: Qt.point(0.51, 0.45)
        property color shade: Painted.tones[0]
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
    }
    Repeater {
        model: sky.globes
        ShaderEffect {
            required property var modelData
            required property int index
            width: modelData.d * 1.3 * sky.k; height: width
            x: sky.width * modelData.x - width / 2 + Math.sin(sky.time * 0.045 + index * 1.7) * 60 * modelData.v
            y: sky.height * modelData.y - width / 2 + Math.cos(sky.time * 0.06 + index * 2.3) * 14 * modelData.v
            fragmentShader: Quickshell.shellPath("shaders/dark-world.frag.qsb")
            property real sz: width
            property real ext: 1.3
            property real turn: sky.time * 6.2831853 / modelData.t
            property real seed: 3.7 + index * 5.3
            property real kind: 1
            property real ring: 0
            property real tilt: modelData.tilt
            property real dist: modelData.far
            property color deep: Painted.sky[0]
            property color body: Qt.darker(Painted.tones[1], 1.25)
            property color lit: Painted.tones[2]
            property color glow: Painted.sky[2]
        }
    }
    ShaderEffect {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: parent.height * 0.24
        fragmentShader: Quickshell.shellPath("shaders/mist.frag.qsb")
        property real time: sky.time
        property real ratio: width / height
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
    }
}
