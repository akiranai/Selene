import "."
import ".."
import Quickshell
import Quickshell.Wayland
import QtQuick
import "trails"
import "trails/pack.js" as Pack

// What follows the pointer (overlays/trails/*.qml), what a click leaves, and what falls from it while it is shaken large: one window per screen that nobody can click on. The
// pointer's place comes from the shared poll of Effects; here it becomes a calm path (way), and every kind draws itself from that. The clock stands still, and the screen
// is left alone, once nothing of it is left to see. It lies above the menus too: layer rule "selene-trail" in hyprland.lua
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "selene:cursortrail"
    exclusiveZone: -1
    mask: Region {}
    readonly property var kinds: ({ mist: "Mist", aurora: "North", blossom: "Blossom", fireflies: "Fireflies", twig: "Twig",
                                    braid: "Lines", comet: "Lines" })
    readonly property string kind: Config.cursorTrail ? kinds[Effects.trailKind] || "" : ""      // its file
    // always there while it may be needed: to put a window on the screen makes the whole desktop wait for 40 ms
    visible: (kind !== "" || Config.cursorClick !== "none" || left || Config.cursorShake && Effects.dynCursorsActive) && !Effects.gamesActive && Config.animations
    property bool left: false                // something of a click is still to be seen: that may finish, even if the setting says "none" by now
    Component.onCompleted: Effects.trailWanted = true

    readonly property real sx: screen ? screen.x : 0
    readonly property real sy: screen ? screen.y : 0
    Connections { target: Effects
        function onCursorMoved(hopped) { root.track(hopped) }
        function onCursorShaken(x, y) { root.glitter(x - root.sx, y - root.sy) }
        function onClicked(x, y) { x -= root.sx; y -= root.sy; if (touch.item && x >= 0 && y >= 0 && x < root.width && y < root.height) { touch.item.press(way.time, x, y); root.left = true; root.wake() } } }

    // how the pointer stands: large, turned, leaning, stretched (trails/pack.js)
    readonly property real large: Math.max(1, Effects.cursorMag) * Config.cursorSize / 24
    property var stand: ({})
    function pose(x, y) {
        var m = Pack.pose(stand, Effects.dynCursorsActive ? Config.cursorDynMode : "", { length: Config.cursorRotateLength, full: Config.cursorTiltFull, tilt: Config.cursorTiltLimit, stretch: Config.cursorStretchLimit }, x, y, way.time)
        return Effects.cursorMag > 1.01 ? [1, 0, 0, 1] : m      // shaken large, the plugin lets it stand upright
    }
    function at(m, x, y, px, py) { return Qt.point(x + large * (px * m[0] + py * m[1]), y + large * (px * m[2] + py * m[3])) }      // a point of the arrow (px from its tip, at size 24), when its tip is at x, y
    readonly property var notch: Config.cursorLook === "golden" ? [5, 16] : [7, 13]      // between its two wings: there a trail leaves it
    function back(x, y) { return at(pose(x, y), x, y, notch[0], notch[1]) }
    // shaken large, the pointer has its star dust: a painted trail waits until it is small again (those of trails/Lines.qml hang on the pointer, large or small)
    readonly property bool waits: Effects.cursorMag > 1.3 && kind !== "Lines"
    // only behind quick movements (Config.cursorTrailQuick): a quick one wakes it, and it goes back to sleep once the hand has been slow for a moment
    property bool awake: false
    readonly property bool asleep: Config.cursorTrailQuick && !awake
    onAsleepChanged: if (asleep) way.here = false
    property real pace: 0                    // px a second, by the clock on the wall
    property real paceAt: 0
    property real paceX: 0
    property real paceY: 0
    Timer { id: calm; interval: 300; onTriggered: { root.awake = false; root.pace = 0 } }
    function quick(x, y, hopped) {
        var now = Date.now(), dt = Math.max(4, now - paceAt); pace = hopped || dt > 100 ? 0 : pace + (1000 * Math.hypot(x - paceX, y - paceY) / dt - pace) * (1 - Math.exp(-dt / 30))
        paceAt = now; paceX = x; paceY = y; if (pace > 1400) awake = true; if (awake && pace > 350) calm.restart()
    }
    function track(hopped) {
        var x = Effects.cx - sx, y = Effects.cy - sy, b
        if (Config.cursorTrailQuick) quick(x, y, hopped)
        if (hopped) Pack.carry(stand, x, y)
        if (waits || asleep && kind !== "Lines" || x < 0 || y < 0 || x > width || y > height) { pose(x, y); way.here = false; return }
        if (!way.here || hopped) { way.here = true; way.px = x; way.py = y; b = back(x, y); way.jump(b.x, b.y); return }
        if (way.rest > 0.2) { b = back(way.px, way.py); if (Math.hypot(b.x - way.tx, b.y - way.ty) > 2) way.jump(b.x, b.y) }      // it grew or shrank while it lay still
        if (Math.abs(x - way.px) + Math.abs(y - way.py) < 0.5) return
        way.px = x; way.py = y; way.rest = 0; wake()
    }
    function wake() { if (!clock.running) { clock.last = clock.due = 0; way.woke(); clock.start() } }
    // the dust comes off the lower edge of the arrow, from one wing over the notch to the other, and sinks. What is of the season chooses its own place (trails/Shaken.qml), and goes on a little the way the hand went
    property var hand: ({ at: 0, x: 0, y: 0, vx: 0, vy: 0 })      // how fast it shakes the pointer, px a second
    function glitter(x, y) {
        if (!visible || !Config.cursorShake || x < 0 || y < 0 || x > width || y > height) return
        if (year.item) {
            var h = hand, now = Date.now(), dt = now - h.at, g = 1 - Math.exp(-dt / 30), part = function(v, most) { return Math.max(-most, Math.min(most, 0.10 * v)) }
            if (dt > 100) h.vx = h.vy = 0; else if (dt > 0) { h.vx += (1000 * (x - h.x) / dt - h.vx) * g; h.vy += (1000 * (y - h.y) / dt - h.vy) * g }
            h.at = now; h.x = x; h.y = y; if (now < year.item.next) return
            var m = pose(x, y); year.item.drop(way.time, function(px, py) { return at(m, x, y, px, py) }, notch, part(h.vx, 150), part(h.vy, 60)); wake(); return
        }
        if (stars.busy && way.time - stars.lastBorn < 0.04) return
        var u = 2 * Math.random(), end = u < 1 ? [2.5, 21] : [15, 15]; u = Math.abs(u - 1)
        var p = at(pose(x, y), x, y, notch[0] + (end[0] - notch[0]) * u, notch[1] + 1 + (end[1] - notch[1] - 1) * u); stars.drop(p.x, p.y, way.time, way.time - stars.lastBorn > 0.15); wake()
    }

    QtObject {
        id: way
        property bool here: false
        property real px: 0                    // where the pointer is, its tip
        property real py: 0
        property real tx: 0                    // and its back
        property real ty: 0
        property real x: 0                     // the calm path behind it
        property real y: 0
        property real vx: 0                    // px a second
        property real vy: 0
        property real speed: 0
        property real time: 10                 // seconds; it only runs while there is something to see
        property real rest: 100                // since the pointer moved
        property real far: 0                   // px it has gone
        property real life: 2.0                // how long a kind needs a point of the path
        property var pts: []                   // newest first: x, y, when, how far
        signal woke()                          // it starts, here
        signal went(real x0, real y0, real x1, real y1, real dt)
        // the pen is lifted and set down somewhere else: what is there goes on fading, and nothing is drawn between the two (joined in pack.js, trail-path.glsl)
        function jump(x_, y_) {
            tx = x = x_; ty = y = y_; vx = vy = speed = 0; if (pts.length === 1 || pts.length > 1 && !Pack.joined(pts[0], pts[1])) pts.shift()      // a start that nothing followed
            if (pts.length) far += 1000 + Math.hypot(x_ - pts[0].x, y_ - pts[0].y)
            pts.unshift({ x: x_, y: y_, t: time, s: far }); if (pts.length > 64) pts.length = 64; woke()
        }
        function step(dt) {
            time += dt; rest += dt; if (here && rest < 0.2) { var p = root.back(px, py); tx = p.x; ty = p.y }
            var g = 1 - Math.exp(-dt / 0.016), ox = x, oy = y; x += (tx - x) * g; y += (ty - y) * g
            var dx = x - ox, dy = y - oy, d = Math.hypot(dx, dy), k = 1 - Math.exp(-dt / 0.05); far += d
            vx += (dx / dt - vx) * k; vy += (dy / dt - vy) * k; speed = Math.hypot(vx, vy)
            if (!pts.length) pts = [{ x: ox, y: oy, t: time - dt, s: far - d }]
            if (d > 0.02) { Pack.put(pts, ox, oy, { x: x, y: y, t: time, s: far }, Math.max(9, speed * life / 54)); went(ox, oy, x, y, dt) }
            while (pts.length > 1 && time - pts[pts.length - 1].t > life + 0.4) pts.pop()
        }
    }
    Loader { id: art; anchors.fill: parent; opacity: root.asleep && root.kind === "Lines" ? 0 : Config.cursorTrailLight; visible: opacity > 0.01
             Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 240; easing.type: Easing.InOutQuad } }      // those hang on the pointer all the time: they fade in and out
             active: root.visible && root.kind !== ""; source: root.kind === "" ? "" : "trails/" + root.kind + ".qml"; onLoaded: { item.way = way; way.life = item.life } }
    Puffs { id: stars; anchors.fill: parent; each: Math.round(12 * Config.cursorDustMany); life: 2.3; fall: 62; spread: 1.7 * Config.cursorSize; size: 1.35; ground: 1.1; down: 1 }
    Loader { id: year; anchors.fill: parent; active: root.visible && Config.cursorShake && Config.cursorDustKind === "season"; sourceComponent: Shaken {} }
    Loader { id: touch; anchors.fill: parent; opacity: Config.cursorTrailLight; active: root.visible && (Config.cursorClick !== "none" || root.left); sourceComponent: Touch {} }
    FrameAnimation {
        id: clock
        property real last: 0
        property real due: 0
        onTriggered: {
            last += frameTime; if (!Pack.ready(clock, frameTime, 1 / Math.max(24, Config.animFps))) return
            var dt = Math.min(last, 0.05); last = 0; way.step(dt); if (art.item) art.item.step(dt); stars.step(way.time); if (year.item) year.item.step(way.time); if (touch.item) touch.item.step(way.time)
            if (root.left && !(touch.item && touch.item.busy)) root.left = false
            if (way.rest > 0.4 && !stars.busy && ![art, year, touch].some(function(l) { return l.item && l.item.busy })) { way.pts = []; stop() }
        }
    }
    onVisibleChanged: if (!visible) { clock.stop(); way.pts = []; stars.list = []; left = false }
}
