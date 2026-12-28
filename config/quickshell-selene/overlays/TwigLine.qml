import "."
import ".."   // shell-root module: Motion / Theme / Painted from any subdir
import "../twig-blossoms.js" as Blossoms
import Quickshell
import QtQuick

// TwigLine: how far something is, as a blossoming twig: on a piece of a clock's circle (volume, brightness and microphone in the Console), or
// straight (the sign of volume and brightness: the circle is very large then). Its blossoms open one after another up to the level, with gold
// dust, and close again behind it and let a petal go; the large one is what one pulls at. Muted: no light in it, everything closed.
// Wood: shaders/dial-twig, blossoms and what drifts about them: shaders/dial-bloom, pictures and places: scripts/build-dial-twig.py.
Item {
    id: root
    anchors.fill: parent
    property real value: 0
    property int row: 0                       // which of the painted twigs (scripts/build-dial-twig.py)
    property real way: 200                    // radius of the line
    property real startA: 0                   // degrees, 0 = 3 o'clock, clockwise; it runs a hundred degrees from there
    property real unit: 1                     // its size
    property point mid: Qt.point(width / 2, height / 2)      // of the circle
    property real rim: 0                      // it comes out from behind a rim of this radius (below 0: behind an upright edge so far before its start)
    property bool brisk: false                // for a sign that is there for a moment only: it grows at once
    property bool shows: true                 // false: nobody knows how far it is
    property bool on: true                    // false: muted
    property bool held: false                 // the hand or the keys are on it, or near: the large blossom shines
    property bool pulled: false               // the hand pulls at it: it does not wait for the twig to grow
    property bool keyed: false                // the keys are on it: the same gold ring as round a seat
    property bool awake: true                 // the menu is open
    property color tint: Theme.gold
    readonly property var flowers: Blossoms.twigs[row]
    // it grows when there is something to grow from: once the ring of the clock is metal, or the shadow has moved off it (Motion.clockStory); in a
    // change of menu, once the things of this one come in (DiscVeil)
    function patience() { return brisk ? 0 : CarouselManager.transitioning ? 0.5 * CarouselManager.styleDur : Motion.clockStory === 2 ? 0.72 * Motion.clockStoryDur : Motion.clockStory === 1 ? 0.66 * Motion.clockStoryDur : 160 }

    // ── when each blossom opened, or closed (below 0) ──
    readonly property real took: 0.62         // seconds, as in the shader
    readonly property real dawn: 10           // the clock starts here, so what never opened has been closed for long: it lets no petal go
    property real time: 0
    property real freshTill: 0                // until then something opens or closes: every picture of the screen counts
    property var when_: []
    property var open_: []
    property real lastLevel: 0
    property real late: 0                     // when it began to grow; each blossom has its turn after that
    function due(i) { return late + (brisk ? 0.12 + 0.34 * flowers[i][0] + 0.05 * (i % 3) : 0.40 + 1.10 * flowers[i][0] + 0.13 * (i % 3)) }
    readonly property real level: shows ? Math.max(0, Math.min(1, value)) : 0
    readonly property bool alive: shows && on
    // how far off its line the wood is at the level: the large blossom sits on it
    readonly property real seat: { var w = Blossoms.wood[row], k = level * (w.length - 1), i = Math.min(w.length - 2, Math.floor(k)); return w[i] + (w[i + 1] - w[i]) * (k - i) }
    function wanted(f) { return alive && f[0] <= level + 0.004 }
    function begin() {
        story.stop(); hurry.stop(); time = dawn; lastLevel = level; late = dawn + patience() / 1000; wait.duration = patience(); var w = [], o = []
        for (var i = 0; i < flowers.length; i++) { var yes = wanted(flowers[i]); o.push(yes); w.push(!yes ? -0.0001 : Motion.on ? due(i) : 0.0001) }
        when_ = w; open_ = o; if (Motion.on) { grown = 0; freshTill = late + 3; story.restart() } else { grown = 1; time = 100; freshTill = 0 }
        tell()
    }
    function follow() {
        if (!awake || when_.length === 0) return
        var w = when_, o = open_, any = false, last = lastLevel; lastLevel = level
        for (var i = 0; i < flowers.length; i++) {
            var yes = wanted(flowers[i]); if (yes === o[i]) continue
            var t = time - Math.abs(w[i]), gone = t >= took ? 0 : t <= 0 ? took : took - t                    // on its way: it turns round where it is
            var at = t <= 0 && !yes ? 0.0001 : t <= 0 || !Motion.on ? time - took : t >= took ?      // one that never opened lets no petal go
                     Math.max(yes ? due(i) : 0, time + 0.30 * Math.abs(flowers[i][0] - last)) : time - gone
            o[i] = yes; w[i] = yes ? at : -at; any = true
        }
        if (any) { freshTill = Math.max(freshTill, time + 3); tell() }
    }
    onLevelChanged: follow()
    onAliveChanged: follow()
    onAwakeChanged: if (awake) begin()
    Component.onCompleted: if (awake) begin()
    property real grown: 0
    SequentialAnimation { id: story
        PauseAnimation { id: wait }
        NumberAnimation { target: root; property: "grown"; from: 0; to: 1; duration: Motion.pace(root.brisk ? 460 : 1600); easing.type: Easing.OutQuad } }
    NumberAnimation { id: hurry; target: root; property: "grown"; to: 1; duration: Motion.pace(260); easing.type: Easing.OutQuad }
    onHeldChanged: freshTill = Math.max(freshTill, time + 0.6)
    onPulledChanged: {
        if (!pulled || !story.running) return
        story.stop(); hurry.restart(); late = 0; var w = when_; for (var i = 0; i < w.length; i++) if (w[i] > time) w[i] = time + 0.3 * flowers[i][0]; tell()
    }
    // slow things need no more than the shared clock; while blossoms open each picture counts
    Connections { target: Motion; enabled: root.awake && !each.running; function onAmbientTick(dt) { root.time += dt } }
    FrameAnimation { id: each; running: root.awake && root.visible && Motion.on && root.time < root.freshTill; onTriggered: root.time += Math.min(0.1, frameTime) }

    function four(a) { var m = []; for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) m.push(a(4 * c + r)); return Qt.matrix4x4(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12], m[13], m[14], m[15]) }
    function tell() { for (var k = 0; k < 3; k++) blooms["e" + k] = four(function(i) { var w = root.when_[16 * k + i]; return w === undefined ? -0.0001 : w }) }

    ShaderEffect {
        id: wood_
        anchors.fill: parent
        mesh: GridMesh { resolution: Qt.size(64, 1) }
        vertexShader: Quickshell.shellPath("shaders/dial-twig.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/dial-twig.frag.qsb")
        property var wood: bark
        Image { id: bark; visible: false; source: Quickshell.shellPath("assets/painted/dial-twig.png"); smooth: true; mipmap: true }
        property real way: root.way
        property real from: (root.startA + 90) * Math.PI / 180
        property real unit: root.unit
        property real row: root.row
        property real grown: root.grown
        property real v: root.level
        property real lit: root.alive ? 1 : 0
        Behavior on lit { enabled: Motion.on; NumberAnimation { duration: Motion.pace(420) } }
        property real rim: root.rim
        property real curl: root.rim > 0 ? 1 / (80 * root.unit) : 0
        property point mid: root.mid
        property color enamel: Painted.tones[1]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color ink: Painted.ink
        property color tint: root.tint
    }
    ShaderEffect {
        id: blooms
        anchors.fill: parent
        readonly property int cells: 216       // 40 blossoms, the large one and its light, 94 of dust, 80 petals
        mesh: GridMesh { resolution: Qt.size(4 * blooms.cells, 1) }
        vertexShader: Quickshell.shellPath("shaders/dial-bloom.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/dial-bloom.frag.qsb")
        property var bloom: petals
        Image { id: petals; visible: false; source: Quickshell.shellPath("assets/painted/dial-blossom.png"); smooth: true; mipmap: true }
        property real way: root.way
        property real from: wood_.from
        property real unit: root.unit
        property real grown: root.grown
        property real v: root.level
        property real lit: wood_.lit
        property real warm: root.held ? 1 : 0
        Behavior on warm { enabled: Motion.on; NumberAnimation { duration: Motion.pace(180); easing.type: Easing.OutCubic } }
        property real time: root.time
        property real cols: 4 * cells
        property real grip: root.shows || root.held ? 1 : 0
        property real seat: root.seat
        property real drift: Motion.on ? 1 : 0
        property point mid: root.mid
        function part(k) { return root.four(function(i) { var f = root.flowers[4 * k + Math.floor(i / 4)]; return !f ? 0 : i % 4 === 3 ? f[3] * 1000 + f[4] + 360 : f[i % 4] }) }
        property matrix4x4 b0: part(0)
        property matrix4x4 b1: part(1)
        property matrix4x4 b2: part(2)
        property matrix4x4 b3: part(3)
        property matrix4x4 b4: part(4)
        property matrix4x4 b5: part(5)
        property matrix4x4 b6: part(6)
        property matrix4x4 b7: part(7)
        property matrix4x4 b8: part(8)
        property matrix4x4 b9: part(9)
        property matrix4x4 e0
        property matrix4x4 e1
        property matrix4x4 e2
        property color enamel: Painted.tones[1]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color ink: Painted.ink
        property color tint: root.tint
        property color gold: Theme.gold
        property color light: Painted.tones[2]
    }
    Rectangle {
        readonly property real a: wood_.from + root.level * 349.07 * root.unit / root.way
        visible: opacity > 0.01; opacity: root.keyed ? 1 : 0; width: 38; height: 38; radius: 19; antialiasing: true; color: "transparent"; border.color: Theme.gold; border.width: 2
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(180) } }
        x: root.mid.x + (root.way + root.seat * root.unit) * Math.sin(a) - 19; y: root.mid.y - (root.way + root.seat * root.unit) * Math.cos(a) - 19
    }
}
