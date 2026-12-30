import "."
import Quickshell
import QtQuick
import "pack.js" as Pack
import "../.."

// Moon mist: the pointer stirs real air (shaders/trail-flow.frag), and the mist it leaves curls in it like silk (trail-smoke.frag, trail-mist.frag).
// Two sets of sheets take turns, and one that the screen has not drawn yet is left alone: a step that is written over would leave a gap in the mist
Item {
    id: root
    property var way
    property real life: 1.0
    readonly property real k: Config.cursorTrailSize
    readonly property real stay: Config.cursorTrailStay
    readonly property real curls: Config.trailMistCurls      // 0.5: as it was made
    readonly property bool busy: way.rest < 5.5 * stay
    readonly property size air: Qt.size(Math.ceil(width / 9), Math.ceil(height / 9))
    readonly property real dot: Config.lightScenes ? 4.5 : 3
    readonly property size dots: Qt.size(Math.ceil(width / dot), Math.ceil(height / dot))
    property point was: Qt.point(0, 0)
    property real late: 0
    property real due: 0
    property bool turn: false
    readonly property real push: 0.35 + 0.8 * curls
    Connections { target: root.way || null; function onWoke() { root.was = Qt.point(root.way.x, root.way.y) } }
    function step(dt) {
        late += dt; var flow = turn ? flowA : flowB, smoke = turn ? smokeA : smokeB; if (!Pack.ready(root, dt, 1 / 75) || smoke.sheet.waiting) return
        turn = !turn
        var d = Math.min(late, 1 / 40), w = way, dx = w.x - was.x, dy = w.y - was.y, l = Math.hypot(dx, dy), pace = Math.min(1, l / d / 420), hold = Math.min(1, 520 / Math.max(1, l / d)); late = 0
        flow.dt = smoke.dt = d; flow.time = smoke.time = w.time
        flow.from = Qt.point(was.x / 9, was.y / 9); flow.to = Qt.point(w.x / 9, w.y / 9); flow.push = l > 0.05 && w.here ? Qt.point(dx / 9 * hold * push, dy / 9 * hold * push) : Qt.point(0, 0)
        smoke.from = Qt.point(was.x / dot, was.y / dot); smoke.to = Qt.point(w.x / dot, w.y / dot); smoke.give = w.here && l > 0.05 ? (2 + 6 * pace) * d : 0; was = Qt.point(w.x, w.y)
        flow.sheet.draw(); smoke.sheet.draw(); look.smoke = smoke.sheet
    }
    Item {
        visible: false
        Flow { id: flowA; last: flowedB; sheet: flowedA } Flow { id: flowB; last: flowedA; sheet: flowedB }
        Smoke { id: smokeA; last: smokedB; flow: flowedA; sheet: smokedA } Smoke { id: smokeB; last: smokedA; flow: flowedB; sheet: smokedB }
    }
    component Flow: ShaderEffect { width: root.air.width; height: root.air.height; blending: false; fragmentShader: Quickshell.shellPath("shaders/trail-flow.frag.qsb")
            property var last; property Again sheet; property real dt: 0; property real time: 0; property real wide: 2.9 * root.k; property size size: root.air; property point from; property point to; property point push
            property real curl: root.curls < 0.5 ? 0.92 * root.curls : 0.46 + 0.5 * (root.curls - 0.5); property real air: 0.012 * root.curls; property real rise: ({ still: 0, breath: 0.0022, rises: 0.0060 })[Config.trailMistRise] }
    component Smoke: ShaderEffect { width: root.dots.width; height: root.dots.height; blending: false; fragmentShader: Quickshell.shellPath("shaders/trail-smoke.frag.qsb")
            property var last; property var flow; property Again sheet; property real dt: 0; property real time: 0; property real wide: 16.8 * root.k / root.dot; property real stay: root.stay; property real calm: Math.max(0, 1 - 2 * root.curls); property real give: 0; property real grain: root.dot / 3; property size size: root.dots; property size air: root.air; property point from; property point to }
    Again { id: flowedA; cells: root.air; sourceItem: flowA }
    Again { id: flowedB; cells: root.air; sourceItem: flowB }
    Again { id: smokedA; cells: root.dots; sourceItem: smokeA }
    Again { id: smokedB; cells: root.dots; sourceItem: smokeB }
    // half as fine as the screen: the mist itself is coarser than that, and this is the step that takes nine looks for every dot
    ShaderEffect { id: look; anchors.fill: parent; visible: root.busy; layer.enabled: visible; layer.smooth: true; layer.textureSize: Qt.size(Math.ceil(width * 1.5 / root.dot), Math.ceil(height * 1.5 / root.dot)); fragmentShader: Quickshell.shellPath("shaders/trail-mist.frag.qsb"); property var smoke: smokedA; property size size: root.dots; property real grain: root.dot / 3
        property real thick: Config.trailMistThick; property real own: Tint.own ? 1 : 0; readonly property var ink: Tint.trail; property color shade: ink.shade; property color middle: ink.middle; property color light: ink.light; property color low: ink.low; property color high: ink.high; property color warm: ink.warm }
}
