import "."
import ".."
import Quickshell
import QtQuick

// What moves by itself in the painted night of the lock screen: fireflies that gather round the tree while music plays,
// and on a clear night now and then a surprise (a shooting star, a heron before the moon). The star is drawn by
// PaintedNight's shader, which reads it from here; each screen has its own luck.
Item {
    id: life
    property bool running: true
    property real time: 0
    property real k: 1               // PaintedNight.fit
    property point moon
    property real beat: 0
    property bool music: false

    // ── surprises ──
    property real star: 0
    property int _last: -1
    readonly property bool clear: LockNature.rain < 0.05 && LockNature.cloud < 0.3 && LockNature.fog < 0.05
    Timer {
        id: luck
        running: life.running && Motion.on && Config.lockSurprises && !Painted.resting; repeat: true
        interval: 45000
        onRunningChanged: if (running) interval = 30000 + Math.random() * 45000
        onTriggered: { life.surprise(); interval = 120000 + Math.random() * 210000 }      // two to five and a half minutes
    }
    // the star and the heron take turns; under clouds and rain neither could be seen
    function surprise() { if (clear) show(_last < 0 ? Math.floor(Math.random() * 2) : 1 - _last) }
    function show(n) { _last = n; if (n === 0) starRun.restart(); else heronRun.restart() }
    NumberAnimation { id: starRun; target: life; property: "star"; from: 0; to: 1; duration: 1100; onStopped: life.star = 0 }
    NumberAnimation { id: heronRun; target: heron; property: "f"; from: 0; to: 1; duration: 9000; onStopped: heron.f = 0 }
    ShaderEffect {
        id: heron
        property real f: 0
        visible: f > 0 && f < 1
        width: life.height * 0.105 * life.k; height: width
        x: life.moon.x * life.width - width / 2 + (f - 0.52) * life.height * 1.45; y: life.moon.y * life.height - height / 2 + (0.5 - f) * life.height * 0.12 + Math.sin(life.time * 1.1) * life.height * 0.004
        opacity: Math.min(1, f * 7, (1 - f) * 7)
        fragmentShader: Quickshell.shellPath("shaders/lock-heron.frag.qsb")
        property real flap: Math.sin(f * 9 * 5.2) * 0.85 + 0.12
        property color ink: Qt.darker(Painted.tones[0], 1.3)
    }

    // ── fireflies: one mesh of small squares, so only the pixels near a light cost anything ──
    property real gather: music && Config.lockFireflies ? 1 : 0
    Behavior on gather { enabled: Motion.on; NumberAnimation { duration: 4200; easing.type: Easing.InOutSine } }
    property real pulse: 0
    onBeatChanged: pulse += (beat - pulse) * 0.16
    ShaderEffect {
        anchors.fill: parent
        visible: Config.lockFireflies
        readonly property int count: 60
        mesh: GridMesh { resolution: Qt.size(119, 1) }      // two columns of corners for each of the 60
        vertexShader: Quickshell.shellPath("shaders/lock-swarm.vert.qsb")
        fragmentShader: Quickshell.shellPath("shaders/lock-swarm.frag.qsb")
        property real time: life.time
        property real gather: life.gather
        property real beat: life.pulse
        property size size: Qt.size(width, height)
        property point tree: Qt.point(1 - 0.52 * life.k * height / Math.max(1, width), 0.922 - 0.562 * life.k)
        property real k: life.k
        property color warm: Painted.warm
    }
}
