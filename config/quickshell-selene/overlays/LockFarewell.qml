import "."
import ".."
import QtQuick

// The clock, the weather, the sleeper … leaving after an unlock. Shown twice at the same place: first on the
// lock itself, then, once that has let go, on the parting layer above the desktop (LockDawn). Both read
// the same start time, so one takes over from the other in the middle of the movement.
Item {
    id: root
    property var show: null          // { start: ms, parts: [{ url, x, y, w, h, wait }] }
    property real ms: 0
    readonly property int life: 1050
    readonly property int pad: 130
    property int loaded: 0
    // the real pieces stay until the pictures are not only loaded but also drawn, a few frames more: until then the
    // pictures are drawn unseen. Both together made every letter bolder for a moment
    property bool ready: false
    onLoadedChanged: if (show && loaded >= show.parts.length) drawn.start()
    Timer { id: drawn; interval: 60; onTriggered: root.ready = root.show !== null }
    onShowChanged: { drawn.stop(); ready = false; loaded = 0; _go() }
    Component.onCompleted: _go()
    function _go() { run.stop(); if (!show) return; ms = Math.max(0, Date.now() - show.start); run.from = ms; run.to = 1650; run.duration = Math.max(1, 1650 - ms); run.start() }
    NumberAnimation { id: run; target: root; property: "ms" }
    Repeater {
        model: root.show ? root.show.parts : []
        ShaderEffect {
            id: bit
            required property var modelData
            required property int index
            x: modelData.x - root.pad; y: modelData.y - root.pad
            width: modelData.w + 2 * root.pad; height: modelData.h + 2 * root.pad
            visible: p < 1 && img.status === Image.Ready; opacity: root.ready ? 1 : 0.004
            fragmentShader: Qt.resolvedUrl("../shaders/farewell.frag.qsb")
            property var source: img
            property real p: Math.max(0, Math.min(1, (root.ms - modelData.wait) / root.life))
            property real pad: root.pad
            property real seed: index * 7.3 + 1
            property real whole: modelData.whole ? 1 : 0
            property size size: Qt.size(width, height)
            property color tint: Painted.tones[2]
            Image { id: img; visible: false; source: bit.modelData.url; cache: false; onStatusChanged: if (status === Image.Ready || status === Image.Error) root.loaded++ }
        }
    }
}
