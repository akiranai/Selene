import "."
import ".."
import Quickshell
import QtQuick

// The next four days as paper slips on threads, hanging from the lower branch of the painted tree (LockContent, only
// with the "tree" background). Places are measured in heights from the right edge, like the tree itself.
Item {
    id: root
    property real time: 0
    property real k: 1               // PaintedNight.fit
    property var days: []            // WeatherData.daily
    property string family: Theme.fontSerif
    property var phaseOf             // day number → 0..1
    readonly property real u: height * k / 1440
    // from the right edge, thread start from the top (both in heights), thread length and width in pixels at 1440
    readonly property var spots: [[0.628, 0.500, 66, 88], [0.560, 0.494, 104, 72], [0.488, 0.478, 62, 72], [0.426, 0.470, 112, 72]]
    Repeater {
        model: Math.min(4, root.days.length)
        Item {
            id: slip
            required property int index
            readonly property var s: root.spots[index]
            readonly property var d: root.days[index]
            readonly property real wide: s[3] * root.u
            x: root.width - s[0] * root.height * root.k - wide / 2
            y: root.height * (0.922 - root.k * (0.922 - s[1]))
            width: wide; height: s[2] * root.u + paper.height
            readonly property real sway: Motion.on ? Math.sin(root.time * 0.83 + index * 1.9) * 0.7 + Math.sin(root.time * 1.37 + index * 4.1) * 0.3 : 0
            transform: Rotation { origin.x: slip.width / 2; origin.y: 0; angle: slip.sway * 2.6 }
            Rectangle {      // the thread comes out of the blossoms
                antialiasing: true
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(1, 1.6 * root.u); height: slip.s[2] * root.u + 10 * root.u
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Painted.tones[2], 0) }
                    GradientStop { position: 0.45; color: Qt.alpha(Painted.tones[2], 0.55) }
                    GradientStop { position: 1; color: Qt.alpha(Painted.tones[2], 0.75) }
                }
            }
            Image { id: art; visible: false; source: Quickshell.shellPath("assets/painted/lock-slip.png"); mipmap: true }
            Item {
                id: paper
                y: slip.s[2] * root.u; width: slip.wide; height: width * art.implicitHeight / Math.max(1, art.implicitWidth)
                visible: art.status === Image.Ready
                transform: Rotation { origin.x: paper.width / 2; origin.y: 0; angle: Motion.on ? Math.sin(root.time * 1.21 + slip.index * 2.7) * 1.5 : 0 }
                ShaderEffect {
                    anchors.fill: parent
                    fragmentShader: Quickshell.shellPath("shaders/lock-slip.frag.qsb")
                    property var paper: art
                    property real phase: root.phaseOf ? root.phaseOf(slip.index) : 0.5
                    property real turn: slip.sway
                    property real kind: LockNature.ink(slip.d.code)
                    property real inkR: 0.19
                    property real inkY: 1.02
                    property size size: Qt.size(width, height)
                    property color shade: Painted.tones[0]
                    property color mid: Painted.tones[1]
                    property color light: Painted.tones[2]
                }
                Text { textFormat: Text.PlainText
                    anchors.horizontalCenter: parent.horizontalCenter; y: parent.width * 0.42
                    text: slip.index === 0 ? Config.t("lock.today") : slip.d.dow
                    color: Painted.tones[0]; font.family: root.family; font.weight: Font.Normal
                    font.pixelSize: Math.min(parent.width * 0.235, parent.width * 0.80 / Math.max(1, text.length) * 1.75)
                }
                Text { textFormat: Text.PlainText
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: parent.width * 0.04; y: parent.width * 1.24
                    text: slip.d.high + "°"; color: Painted.tones[0]; font.family: root.family; font.weight: Font.Normal; font.pixelSize: parent.width * 0.36
                }
                Text { textFormat: Text.PlainText
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: parent.width * 0.03; y: parent.width * 1.66
                    text: slip.d.low + "°"; color: Qt.alpha(Painted.tones[0], 0.68); font.family: root.family; font.weight: Font.Normal; font.pixelSize: parent.width * 0.235
                }
            }
        }
    }
}
