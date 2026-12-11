import "."
import QtQuick
import QtQuick.Shapes

// Orbital telemetry dial: a thin gold/teal arc that fills to `value` (0..1).
Item {
    id: root
    property real value: 0.5
    property string label: ""
    property color arc: Theme.teal
    implicitWidth: 18
    implicitHeight: 18

    Shape {
        anchors.fill: parent
        ShapePath {
            strokeColor: Qt.rgba(1, 1, 1, 0.12)
            strokeWidth: 2.5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.width / 2; centerY: root.height / 2
                radiusX: root.width / 2 - 2; radiusY: root.height / 2 - 2
                startAngle: -90; sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: root.arc
            strokeWidth: 2.5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.width / 2; centerY: root.height / 2
                radiusX: root.width / 2 - 2; radiusY: root.height / 2 - 2
                startAngle: -90
                sweepAngle: 360 * Math.max(0, Math.min(1, root.value))
                Behavior on sweepAngle { NumberAnimation { duration: Theme.durMed; easing.type: Theme.ease } }
            }
        }
    }
}
