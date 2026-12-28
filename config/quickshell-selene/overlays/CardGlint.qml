import "."
import QtQuick
import Qt5Compat.GraphicalEffects

// Occasional diagonal glint sweep across a crystal card face — the collection
// scene's card shimmer. Timer-armed (sparse, randomised cadence), one ~700 ms
// flight, masked to the card hex. The OpacityMask layer is enabled ONLY while
// the sweep runs, so an idle card costs nothing; hosts arm at most one card
// at a time (the selected / front-most one).
Item {
    id: root
    property url maskUrl              // hex mask on the SAME padded canvas as the card art
    property bool armed: false        // host gates on selection / depth / Motion.on
    property real angle: 22
    property int minDelay: 8000
    property int spread: 14000
    visible: sweep.running
    layer.enabled: sweep.running
    layer.effect: OpacityMask { maskSource: maskImg }

    Timer {
        running: root.armed
        repeat: true
        interval: root.minDelay + Math.random() * root.spread
        onTriggered: { interval = root.minDelay + Math.random() * root.spread; sweep.restart() }
    }
    Rectangle {
        id: strip
        width: root.width * 0.34
        height: root.height * 1.6
        y: -root.height * 0.3
        rotation: root.angle
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.tint(Theme.starlight, 0.38) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
    NumberAnimation {
        id: sweep
        target: strip
        property: "x"
        from: -strip.width
        to: root.width + strip.width * 0.4
        duration: Motion.glintDur
        easing.type: Easing.InOutQuad
    }
    Image {
        id: maskImg
        visible: false
        anchors.fill: parent
        source: root.maskUrl
        sourceSize: Qt.size(237, 456); mipmap: true      // fixed: while a card grows, the file was read anew at every step
    }
}
