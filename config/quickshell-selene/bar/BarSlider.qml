import "."
import QtQuick
import QtQuick.Shapes

// BarSlider — arc-gauge flyout (132×118) that drops below a bar icon, matching
// the Console's arc language: a half-arc fills with the value, knob draggable
// along it, value + label in the centre, mute chip at the bottom.
// Provider-agnostic: bind `value`/`muted`/`accentColor`/`label`, handle
// `valueRequested` + `muteToggled`. Positioned by manualX/manualY (own surface).
Item {
    id: root

    property real  value: 0.0           // 0.0 - 1.0
    property bool  muted: false
    property bool  mutable: true
    property color accentColor: Theme.starlight
    property string label: ""           // "VOL" / "LUX" / "MIC"
    property int   iconActive: 0xe050   // Material Symbols cp for the unmuted state
    property int   iconMuted:  0xe04d   // …and the muted state

    // explicit placement (this surface ≠ the bar surface, so no anchorTarget mapping)
    property real manualX: 0
    property real manualY: 0

    property bool open: false
    // arc draw-in on each fresh open
    property real sweepIn: 1
    onOpenChanged: if (open) { if (Motion.on) { sweepIn = 0; sweepInAnim.restart() } else sweepIn = 1 }
    NumberAnimation { id: sweepInAnim; target: root; property: "sweepIn"; to: 1; duration: 320; easing.type: Easing.OutCubic }

    readonly property int flyoutWidth: 132
    readonly property int flyoutHeight: 118

    signal valueRequested(real v)
    signal muteToggled()

    // gauge geometry — half-arc over the top, 180° → 360°
    readonly property real gcx: flyoutWidth / 2
    readonly property real gcy: 76
    readonly property real gr: 48

    width: flyoutWidth
    height: flyoutHeight
    // gate on opacity, not `open` — `visible: open` hid the item before the
    // 160ms fade-out could play (the flyout hard-popped off)
    visible: opacity > 0.01
    x: manualX
    y: manualY
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.92
    transformOrigin: Item.Top
    // unfurl from the bar: drop in with a soft overshoot, retreat up while fading
    transform: Translate {
        y: open ? 0 : -8
        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
    }
    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on scale   { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent; radius: 14
        color: Theme.tint(Theme.midnight, 0.94)
        border.width: 1
        border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.45)
    }
    PanelDecor { anchors.fill: parent; cornerSize: 20; inset: 2 }   // decor pack accents

    // track + fill arcs
    Shape {
        anchors.fill: parent; antialiasing: true; preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.rgba(0.36, 0.55, 0.90, 0.22); strokeWidth: 7
            fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.gcx; centerY: root.gcy; radiusX: root.gr; radiusY: root.gr; startAngle: 180; sweepAngle: 180 }
        }
        ShapePath {
            strokeColor: root.muted ? Qt.rgba(0.62, 0.69, 0.85, 0.4) : root.accentColor
            strokeWidth: 7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.gcx; centerY: root.gcy; radiusX: root.gr; radiusY: root.gr
                // sweepIn draws the arc to its value on open (it used to appear pre-filled)
                startAngle: 180; sweepAngle: 180 * Math.max(0, Math.min(1, root.value)) * root.sweepIn
                Behavior on sweepAngle { SpringAnimation { spring: 3.5; damping: 0.3; epsilon: 0.4 } }
            }
        }
    }
    // knob — rides the arc at the current value
    Rectangle {
        // rides the drawing arc on open (sweepIn), then tracks the live value
        readonly property real ka: (180 + 180 * Math.max(0, Math.min(1, root.value)) * root.sweepIn) * Math.PI / 180
        width: 13; height: 13; radius: 6.5
        x: root.gcx + root.gr * Math.cos(ka) - 6.5
        y: root.gcy + root.gr * Math.sin(ka) - 6.5
        color: root.muted ? Qt.darker(Theme.starlight, 1.25) : root.accentColor
        border.width: 1; border.color: Theme.moonstone
        // spring along the arc so the knob settles with the value like the fill does
        Behavior on x { enabled: Motion.on; SpringAnimation { spring: 3.4; damping: 0.30; epsilon: 0.5 } }
        Behavior on y { enabled: Motion.on; SpringAnimation { spring: 3.4; damping: 0.30; epsilon: 0.5 } }
    }

    // centre readout
    Text {
        id: valueText
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 48 }
        text: root.muted ? "—" : Math.round(root.value * 100) + ""
        color: root.muted ? Qt.darker(Theme.starlight, 1.25) : root.accentColor
        font { family: Theme.fontMono; pixelSize: 18; weight: Font.Bold }
    }
    Text {
        anchors { top: valueText.bottom; topMargin: -1; horizontalCenter: parent.horizontalCenter }
        text: root.label
        color: Qt.darker(Theme.starlight, 1.25)
        font { family: Theme.fontSans; pixelSize: Theme.textXS; weight: Font.Bold; letterSpacing: 1 }
    }

    // drag anywhere on the gauge's upper region; wheel nudges
    MouseArea {
        anchors.fill: parent
        anchors.bottomMargin: 30   // keep the mute chip clickable
        preventStealing: true
        onPressed: (mouse) => apply(mouse.x, mouse.y)
        onPositionChanged: (mouse) => { if (pressed) apply(mouse.x, mouse.y) }
        onWheel: (event) => { root.valueRequested(root.value + (event.angleDelta.y > 0 ? 0.04 : -0.04)) }
        function apply(mx, my) {
            var a = Math.atan2(my - root.gcy, mx - root.gcx) * 180 / Math.PI   // -180..180
            if (a > 0) a = a > 90 ? -180 : 0                                   // clamp below-axis to ends
            root.valueRequested(Math.max(0, Math.min(1, (a + 180) / 180)))
        }
    }

    Rectangle {
        id: muteBtn
        anchors { bottom: parent.bottom; bottomMargin: 7; horizontalCenter: parent.horizontalCenter }
        width: 30; height: 22; radius: 6
        color: root.muted ? Theme.tint(Theme.rose, 0.18)
                          : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.12)
        border.width: 1
        border.color: root.muted ? Theme.tint(Theme.rose, 0.6)
                                  : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.45)
        Behavior on color        { enabled: Motion.on; ColorAnimation { duration: 160 } }
        Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 160 } }
        visible: root.mutable
        scale: muteMa.pressed ? 0.92 : 1.0
        Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        Text {
            id: muteGlyph
            anchors.centerIn: parent
            text: String.fromCharCode(root.muted ? root.iconMuted : root.iconActive)
            color: root.muted ? Theme.rose : Qt.darker(Theme.starlight, 1.25)
            font.family: "Material Symbols Outlined"; font.pixelSize: 14
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
            onTextChanged: if (Motion.on) muteDip.restart()
            SequentialAnimation { id: muteDip
                NumberAnimation { target: muteGlyph; property: "opacity"; to: 0.3; duration: 60 }
                NumberAnimation { target: muteGlyph; property: "opacity"; to: 1; duration: 140; easing.type: Easing.OutCubic }
            }
        }
        MouseArea { id: muteMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.muteToggled() }
    }

    HoverHandler { id: hover }
    readonly property bool hovered: hover.hovered
}
