import "."
import QtQuick

// Opening surge for the disc family — a gold flare laps the 520px disc rim once
// as the surface summons (the card-life shader driven surge-only: fire, plume,
// smoke and breath all zeroed). Mirrors EclipseFlash's close. Anchor over the
// disc Item and feed `trigger`; a rising edge fires one lap, and the whole item
// is only visible while the lap runs — zero idle cost.
Item {
    id: root
    property bool trigger: false
    property real surgeP: 1
    visible: surgeAnim.running
    // drawn in starlight, a clock has no metal at first: the flare waits for it. `own`: the menu itself knows when
    property bool own: false
    // from menu to menu the clock stays: nothing opens, so nothing flares
    onTriggerChanged: { wait.stop(); if (trigger && Motion.on && !CarouselManager.styled) { if (own || Motion.clockStory !== 2) lap(); else wait.restart() } }
    function lap() { surgeP = 0; surgeAnim.restart() }
    Timer { id: wait; interval: Motion.clockStoryDur * 0.74; onTriggered: root.lap() }
    Connections { target: ModalState; function onActiveChanged() { wait.stop() } }      // closed before it came
    NumberAnimation { id: surgeAnim; target: root; property: "surgeP"; from: 0; to: 1
                      duration: Motion.pace(700); easing.type: Easing.OutQuad }

    Image { id: rimSrc;  visible: false; anchors.fill: shaderQuad
            source: Config.assetUrl("ui/disc-rim.png");  sourceSize: Qt.size(350, 350); asynchronous: true }
    Image { id: maskSrc; visible: false; anchors.fill: shaderQuad
            source: Config.assetUrl("ui/disc-mask.png"); sourceSize: Qt.size(350, 350); asynchronous: true }
    ShaderEffect {
        id: shaderQuad
        // the baked canvas is 700px for a 520px disc — margins place the rim on the disc's
        anchors.fill: parent
        anchors.margins: -Math.round(parent.width * 0.173)
        fragmentShader: Qt.resolvedUrl("../shaders/card-life.frag.qsb")
        blending: true
        property real time: 0
        property real seed: 0
        property real boost: 0
        property real smokeAmp: 0
        property real flash: 0
        property real topExt: 0
        property real surge: root.surgeP
        property real fireAmp: 0
        property real plumeAmp: 0
        property color goldC: Theme.gold
        property color starC: Theme.starlight
        property color astralC: Theme.astral
        property color crystalC: Theme.crystal
        property var rimTex: rimSrc
        property var maskTex: maskSrc
    }
}
