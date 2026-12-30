import "."
import ".."
import Quickshell
import QtQuick

// What lies behind the painted lock screen: an old tree in blossom before the moon, mirrored in still water
// (one shader and four grey paintings, coloured by the palette, the moon in tonight's phase), or the user's
// own picture. No extra buffers: heavy ones have frozen the lock surface on two screens before.
Item {
    id: night
    property bool running: true
    property real dawn: 0            // unlocking: the light swells
    property real open: 0            // unlocking: the scene parts and lets the desktop through
    property real gain: Math.max(0.4, Math.min(1.6, Config.lockBackdropBright))
    property real seatX: 0.5         // where the sleeper floats, for the rings on the water
    readonly property real seatY: 0.94 - 0.086 * Math.min(height * 0.6, 700) / Math.max(1, height)      // his feet, as LockContent sets him (chibiStage); the same on every layer, or the rings jump
    property var life: null          // LockLife: its shooting star
    // weather and season (LockNature), at the clock of this scene
    property double wall: 0          // the clock of the night (Painted.nightNow), ms
    readonly property real pace: 1.16  // rain, petals and clouds were chosen at this speed: the clock they had then ran a sixth too fast at 144 Hz
    readonly property var year: LockNature.season(wall)
    // music: on a beat, but not on every one, a ring runs over the water
    property real sound: 0
    property real _calm: 0
    property int _next: 0
    property real _last: 0
    onSoundChanged: {
        _calm += (sound - _calm) * 0.08
        var now = Date.now()
        if (!running || !Motion.on || sound < 0.10 || sound < _calm * 1.18 || now - _last < 1100) return
        _last = now
        if (lean) { if (Painted.resting) return; var r = _rung.slice(); r[_next] = time / pace; _rung = r }
        else [ring0, ring1, ring2, ring3][_next].restart()
        _next = (_next + 1) % 4
    }
    property vector4d beats: lean ? Qt.vector4d(_ringAt(0), _ringAt(1), _ringAt(2), _ringAt(3)) : Qt.vector4d(b0, b1, b2, b3)
    property var _rung: [-9, -9, -9, -9]      // light drawing: when each ring set out, for its way is read from the time of the scene
    function _ringAt(i) { return Math.sin(Math.max(0, Math.min(1, (time / pace - _rung[i]) / 4.2)) * Math.PI / 2) }
    property real b0: 1; property real b1: 1; property real b2: 1; property real b3: 1
    component Ring: NumberAnimation { target: night; from: 0; to: 1; duration: 4200; easing.type: Easing.OutSine }
    Ring { id: ring0; property: "b0" }
    Ring { id: ring1; property: "b1" }
    Ring { id: ring2; property: "b2" }
    Ring { id: ring3; property: "b3" }
    // a picture that is gone or unreadable: the tree
    readonly property bool own: Painted.lockScene === "picture" && ownSrc.status !== Image.Error
    property real time: 0            // seconds since Painted.nightFrom, a little faster
    // read from the wall clock at every frame: Qt's own animations run too fast (a sixth at 144 Hz), so after some minutes the layer
    // that takes this scene over stood at another moment, even in another season
    function _step() { wall = Painted.nightNow(); time = pace * (wall - Painted.nightFrom) / 1000; if (lean) heard = sound }
    FrameAnimation { running: night.running && Motion.on && !night.lean && eyes.open; onTriggered: night._step() }
    Watched { id: eyes }
    readonly property alias watched: eyes.open      // false: the screen is dark, and nothing here moves for nobody
    // On battery, and with "Lighter scenes": the same night drawn with less work, in thirty steps a second. What moves with it reads
    // its time, else the window would still be drawn at every picture. (The tree took a laptop from 11 to 28 W; the nebula 14 W.)
    readonly property bool lean: Motion.light || Config.lightScenes
    Timer { interval: 33; repeat: true; running: night.running && Motion.on && night.lean && !Painted.hushed && eyes.open; onTriggered: night._step() }
    property real heard: 0           // the music as the light drawing takes it: once a step
    property bool _counted: false
    property bool _seen: false
    function _count(on) {
        if (on !== _counted) { _counted = on; Painted.nights += on ? 1 : -1 }
        var lit = on && watched; if (lit !== _seen) { _seen = lit; Painted.seen += lit ? 1 : -1 }
    }
    onRunningChanged: { _step(); _count(running) }
    onWatchedChanged: { _step(); _count(running) }      // first the hour, then "seen": the first screen to be lit may still move the start of the clock
    Connections { target: Painted; function onNightFromChanged() { night._rung = [-9, -9, -9, -9] } }
    Component.onCompleted: { _step(); _count(running) }
    Component.onDestruction: _count(false)

    // the tree is measured in heights and stands at the right edge; the moon behind it goes with it
    readonly property real asp: width / Math.max(1, height)
    readonly property real fit: Math.min(1, asp / 1.5)
    readonly property point moon: own ? Qt.point(0.5, 0.42) : Qt.point((asp - 0.822 * fit) / Math.max(0.1, asp), 0.922 - 0.577 * fit)

    // Loaded before the first frame, not after it: else a lake without its tree shows for a moment (about 50 ms, once). That holds up
    // everything else for a third of a second. Whoever comes over a desktop that is still to be seen (the screensaver) is patient: then
    // they are read beside it, and `ready` tells when all are there.
    property bool patient: false
    readonly property bool ready: own ? ownSrc.status !== Image.Loading : !!lake.item && lake.item.ready
    component Piece: Image { visible: false; mipmap: true; asynchronous: night.patient }
    Loader {
        id: lake
        anchors.fill: parent
        active: !night.own
        sourceComponent: Item {
            readonly property bool ready: [cloudSrc, treeSrc, farSrc, greySrc, moonSrc].every(function(p) { return p.status !== Image.Loading })
            Piece { id: cloudSrc; source: Quickshell.shellPath("assets/painted/lake-clouds.png") }
            Piece { id: treeSrc;  source: Quickshell.shellPath("assets/painted/lock-tree.png") }
            Piece { id: farSrc;   source: Quickshell.shellPath("assets/painted/lake-hills-far.png") }
            Piece { id: greySrc;  mipmap: false; source: Quickshell.shellPath("assets/painted/noise.png") }
            Piece { id: moonSrc;  source: Quickshell.shellPath("assets/painted/lake-moon.png") }
            ShaderEffect {
                anchors.fill: parent
                fragmentShader: Quickshell.shellPath(night.lean ? "shaders/lock-tree-light.frag.qsb" : "shaders/lock-tree.frag.qsb")
                property var clouds: cloudSrc
                property var hills: treeSrc
                property var farHills: farSrc
                property var moonTex: moonSrc
                property var greys: greySrc
                property real time: night.time
                property real moonR: 0.150 * night.fit
                property real moonFit: 0.985
                property real phase: Painted.moon
                property real dawn: night.dawn
                property real open: night.open
                property real gain: night.gain
                property size res: Qt.size(width, height)
                property point moonAt: night.moon
                property point seat: Qt.point(night.seatX, night.seatY)
                property color skyTop: Painted.sky[0]
                property color skyLow: Painted.sky[1]
                property color haze: Painted.sky[2]
                property color shade: Painted.tones[0]
                property color mid: Painted.tones[1]
                property color light: Painted.tones[2]
                property color warm: Painted.warm
                property vector4d beats: night.beats
                property vector4d air: Qt.vector4d(LockNature.rain, LockNature.snow, night.year[0], night.year[1])
                property vector4d more: Qt.vector4d(night.life ? night.life.star : 0, Math.min(1, (1 - Painted.flow) / 0.65), 0, night.year[2])      // what falls has gone before the wind stops
                property vector4d mood: Qt.vector4d(LockNature.fog, LockNature.wind, LockNature.carried(night.wall), LockNature.cloud)
                property real rainTime: night.time % 600
            }
        }
    }
    Image { id: ownSrc; visible: false; mipmap: true; asynchronous: night.patient; sourceSize.width: 3840
            source: Painted.lockScene === "picture" ? Painted.lockPicture : "" }
    ShaderEffect {
        anchors.fill: parent
        visible: night.own && ownSrc.status === Image.Ready
        fragmentShader: Quickshell.shellPath("shaders/lock-picture.frag.qsb")
        property var source: ownSrc
        property real time: night.time
        property real dawn: night.dawn
        property real open: night.open
        property real gain: night.gain
        property size res: Qt.size(width, height)
        property point moonAt: night.moon
        readonly property real shape: ownSrc.implicitWidth / Math.max(1, ownSrc.implicitHeight)
        property size crop: Qt.size(Math.min(1, night.asp / shape), Math.min(1, shape / night.asp))      // fill the screen, keep the proportions
        property color shade: Painted.tones[0]
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
    }
}
