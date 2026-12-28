import "."
import ".."
import Quickshell
import QtQuick

// Small butterflies of light over the menu lake (shaders/moon-wings.vert): a petal on the water wakes, flies half a minute on one side of the
// clock and falls apart into light. Where each one is follows from the lake's time alone. Only small shapes are drawn, no layer over the whole screen.
Item {
    id: wings
    property real time: 0                    // the lake's
    property real show: 1
    property point lean: Qt.point(0, 0)
    property var branchA                     // the lake's branches hang in front of them
    property var branchB
    property var greys
    // painting, its height in half spans, where the wings grow on it, half span in screen heights, grains of dust, seconds a whole round would take
    readonly property var flock: [["petal", 1.908, 0.520, 0.0330, 40, 76], ["lamp", 1.541, 0.592, 0.0285, 34, 82], ["petal", 1.908, 0.520, 0.0255, 30, 79], ["lamp", 1.541, 0.592, 0.0295, 34, 86]]
    visible: show > 0.004
    component Art: Image { visible: false; mipmap: true; asynchronous: true }
    Art { id: petalArt; source: Quickshell.shellPath("assets/painted/wing-petal.png") }
    Art { id: lampArt; source: Quickshell.shellPath("assets/painted/wing-lamp.png") }
    Repeater {
        model: wings.flock
        Item {
            id: one
            required property var modelData
            required property int index
            anchors.fill: parent
            component Part: ShaderEffect {
                anchors.fill: parent; cullMode: ShaderEffect.NoCulling
                vertexShader: Quickshell.shellPath("shaders/moon-wings.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/moon-wings.frag.qsb")
                property var wingTex: one.modelData[0] === "petal" ? petalArt : lampArt
                property var greys: wings.greys
                property var branchA: wings.branchA
                property var branchB: wings.branchB
                property real time: wings.time % 1200
                property real part: 0
                property real who: one.index
                property size res: Qt.size(width, height)
                property real span: one.modelData[3]
                property real tall: one.modelData[1]
                property real root: one.modelData[2]
                property real grains: one.modelData[4]
                property real show: wings.show
                property real turn: one.modelData[5]
                property real wave: wings.time
                property point lean: wings.lean
                property color light: Painted.tones[2]
                property color warm: Painted.warm
                property color low: Painted.sky[3]
                property color high: Painted.sky[4]
                property color shade: Painted.tones[0]
            }
            Part { part: 0 }
            Part { part: 1; mesh: GridMesh { resolution: Qt.size(32, 20) } }
            Part { part: 3; mesh: GridMesh { resolution: Qt.size(2 * one.modelData[4] - 1, 1) } }
            Part { part: 2; mesh: GridMesh { resolution: Qt.size(48, 32) } }
            Part { part: 4 }
        }
    }
}
