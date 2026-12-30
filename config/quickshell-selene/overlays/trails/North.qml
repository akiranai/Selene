import "."
import Quickshell
import QtQuick
import "../.."
import "pack.js" as Pack

// Northern light that folds. Seen from above its hem is a line on a wide floor, and eddies along that line roll it up; we look at the floor at a flat angle,
// so a curl shows as a curtain that goes behind and in front of itself
Item {
    id: root
    property var way
    property real k: Config.cursorTrailSize
    property real stay: Config.cursorTrailStay
    property real high: Config.trailNorthHigh
    property real lively: Config.trailNorthLively
    Behavior on k { enabled: Motion.on; NumberAnimation { duration: 300 } }
    Behavior on stay { enabled: Motion.on; NumberAnimation { duration: 300 } }
    Behavior on high { enabled: Motion.on; NumberAnimation { duration: 300 } }
    Behavior on lively { enabled: Motion.on; NumberAnimation { duration: 300 } }
    readonly property real life: 2.9 * stay
    onLifeChanged: if (way) way.life = life
    readonly property real quick: Math.pow(Math.min(1, stay), -0.7)      // with a short time to stand it also grows faster,
    readonly property real rolls: Math.pow(stay, -0.7)                   // and with a long one it folds more slowly
    readonly property real flat: 0.4        // px on the screen for one px of depth
    property bool busy: false               // set step by step: these lists change in place, and a binding on their length never hears of that
    property var hem: []                    // points of the hem, newest first: point()
    property var eddies: []                 // newest first. x, z, s, of as there; r: its size; turn: how far it turns in its life; hold
    property var stroke: null               // one for every time the pointer was set down: end: how long it is, soft: px over which its end fades
    property real due: 0                    // px until the next eddy
    property real pace: 0                   // px a second on the floor; it forgets slowly
    property int sense: 1                   // which way the eddies turn
    property real ax: 0                     // the way it went at the last eddy
    property real az: 0
    property real drift: 0                  // the clock of all that glimmers and breathes in it: a livelier one runs faster
    Connections {
        target: root.way || null
        function onWent(x0, y0, x1, y1, dt) { var up = 18 * root.k * root.high; if (Config.trailNorthStars) stars.along(x0, y0 - up, x1, y1 - up, root.way.time, dt, root.way.speed) }
        function onWoke() { root.begin() }
    }
    // x, z: where it is on the floor, z0 where it was; s: how far along the way, on the floor; hold: 0 it lies fast, 1 it goes with the air; bx, bz: its top, ux, uz the speed of that; give: how much light;
    // k: the size it was born with, u: s in that size. Its pattern is made of that, so it stays where it is while the size changes
    function point(x, z, s, u, give) { return { x: x, z: z, z0: z, s: s, u: u, k: k, t: way.time, of: stroke, give: give, hold: 0, bx: x, bz: z, ux: 0, uz: 0, tip: 0, tx: 0, ty: -4, lit: 0, front: 0 } }
    // the pointer was set down. "u" only falls where a new stroke begins: that is how the shader knows that nothing is to be drawn between the two
    function begin() {
        if (way.pts.length < 2) { hem = []; eddies = []; drift = 100 * Math.random() } else while (hem.length && hem[0].of.end === 0) hem.shift()      // a start that nothing followed
        stars.lastBorn = -9; stroke = { end: 0, soft: 30 }; hem.unshift(point(way.x, way.y / flat, 0, hem.length ? hem[0].u - 1000 : 0, 0.7)); due = 50 * k; pace = ax = az = 0
    }
    function eddy(p, l, across) {
        var r = l * (0.19 + 0.09 * across); eddies.unshift({ x: p.x, z: p.z, s: p.s, of: p.of, t: way.time, r: r, turn: sense * (3.8 + 3.2 * Math.random()), hold: 0, w: 0, rr: 1, near: 1 / (12 * r), vx: 0, vz: 0 }); due = l * (0.65 + 0.7 * Math.random()) / (1 + 0.6 * Math.max(0, lively - 1))      // livelier: more folds, not tighter ones
    }
    function grow(dt) {
        if (!stroke) begin()
        var w = way, h = hem[0], b = hem[1], x = w.x, z = w.y / flat, vx = w.vx, vz = w.vy / flat, v = Math.hypot(vx, vz), least = Math.max(12 * Math.min(1, k), v * life / Math.min(116, 84 * Math.max(1, stay))), d, c, l
        pace = Math.max(v, pace * Math.exp(-dt / 0.3)); l = Math.max(130, Math.min(300, 90 + pace * 0.24)); l = Math.max(k * l, Math.min(l, 2 * least))      // no eddy smaller than the points can show
        if (!b || b.of !== stroke || h.s - b.s > least) { h = point(h.x, h.z, h.s, h.u, h.give); h.t = hem[0].t; hem.unshift(h); if (hem.length > 128) hem.length = 128 }
        d = Math.hypot(x - h.x, z - h.z); if (d > 0.03) { h.t = w.time; h.give += (0.4 + 0.6 * Math.hypot(x - h.x, w.y - h.z * flat) / d - h.give) * (1 - Math.exp(-dt / 0.024)) }      // into the depth a way is long and shows little
        h.x = x; h.z = h.z0 = z; h.s = stroke.end = h.s + d; h.u += d / k; stroke.soft += (30 + 100 * Math.min(1, w.rest / 0.5) - stroke.soft) * (1 - Math.exp(-dt / 0.3))
        c = 1 / (1 + v / 1100); h.bx = x - 0.07 * c * vx; h.bz = z - 0.07 * c * vz; h.ux = 0.1 * vx; h.uz = 0.1 * vz      // the top hangs back a little
        // large eddies after a quick movement, and they turn the way the pointer turns
        if ((due -= d) < 0) { c = ax * vz - az * vx; if (Math.abs(c) > 0.12 * Math.hypot(ax, az) * v) sense = c < 0 ? -1 : 1; else if (Math.random() < 0.4) sense = -sense; ax = vx; az = vz; eddy(h, l, Math.abs(vx) / Math.max(v, 1)) }
        while (eddies.length && w.time - eddies[eddies.length - 1].t > Math.min(life + 0.3, 3.2 / rolls)) eddies.pop()
        while (hem.length > 1 && w.time - hem[hem.length - 1].t > life + 0.15) hem.pop()
    }
    function stir(dt) {
        var H = hem, E = eddies, S = stroke, n = H.length, m = E.length, now = way.time, k = 1 - Math.exp(-dt / 0.22), near = 80 * root.k, r = rolls, f = Math.min(lively, 0.75 + 0.25 * lively) * r, i, j, e, p, a, q, x, z, dx, dz
        for (j = 0; j < m; j++) { e = E[j]; a = Math.max(0, now - e.t) * r; e.rr = e.r * e.r * (1 + 0.5 * a); e.w = f * e.turn * a / 0.25 * Math.exp(-a / 0.5) * e.rr }
        // what the eddies do to a place on the floor (Biot and Savart): first to each other, then to the hem
        for (i = 0; i < m; i++) {
            p = E[i]; x = z = 0; for (j = 0; j < m; j++) { e = E[j]; a = (p.s - e.s) * e.near; if (j === i || a > 1 || a < -1 || e.of !== p.of) continue; dx = p.x - e.x; dz = p.z - e.z; a = 1 - a * a; q = a * a * e.w / (dx * dx + dz * dz + e.rr); x -= q * dz; z += q * dx }
            p.vx = x; p.vz = z
        }
        for (i = 0; i < m; i++) { p = E[i]; p.hold += (1 - p.hold) * k; p.x += p.vx * p.hold * dt; p.z += p.vz * p.hold * dt }
        for (i = 1; i < n; i++) {
            p = H[i]; x = z = 0; for (j = 0; j < m; j++) { e = E[j]; a = (p.s - e.s) * e.near; if (a > 1 || a < -1 || e.of !== p.of) continue; dx = p.x - e.x; dz = p.z - e.z; a = 1 - a * a; q = a * a * e.w / (dx * dx + dz * dz + e.rr); x -= q * dz; z += q * dx }
            a = p.of === S ? (S.end - p.s) / near : 1; p.hold += ((a < 1 ? a * a * (3 - 2 * a) : 1) - p.hold) * k; p.x += x * p.hold * dt; p.z += z * p.hold * dt      // near the pointer it holds fast
            p.ux += (50 * (p.x - p.bx) - 10 * p.ux) * dt; p.uz += (50 * (p.z - p.bz) - 10 * p.uz) * dt; p.bx += p.ux * dt; p.bz += p.uz * dt      // the top comes after the hem
        }
    }
    function dress(dt) {
        var H = hem, n = H.length, now = way.time, o = null, soft = 30, k = 1 - Math.exp(-dt / 0.3), q = 1 - Math.exp(-dt / 0.1), big = root.k, tall = big * high, wide = flat, fast = quick, clock = drift, i, p, a, g, tip
        for (i = 0; i < n; i++) {
            p = H[i]; if (p.of !== o) { o = p.of; if (o !== stroke) o.soft += (130 - o.soft) * k; soft = o.soft }
            tip = 1; a = (o.end - p.s) / big; if (a < soft) tip = Pack.ease(-8, soft, a); a = p.s / big; if (a < 70) tip *= Pack.ease(-4, 70, a); tip = p.tip += (tip - p.tip) * q      // its two ends are low and soft
            a = (p.z - p.z0) / (70 * big); p.front = a / Math.sqrt(1 + a * a); a = (now - p.t) * fast; g = a > 1.2 ? 1 : 1 - Math.exp(-Math.pow(a / 0.28, 1.4));      // it grows out of the hem
            a = 0.8 * tall * (102 + 30 * Math.sin(p.u / 47 + 1.1 * clock) + 20 * Math.sin(p.u / 23 - 0.7 * clock)) * (1 + 0.16 * p.front) * (0.35 + 0.65 * tip)
            p.tx = (p.bx - p.x) * tall * g; p.ty = -4 - (a - (p.bz - p.z) * tall * wide) * g; p.lit = tip * p.give * p.k / big
        }
    }
    function step(dt) {
        drift += dt * Math.pow(lively, 0.8); grow(dt); var m = Math.max(1, Math.ceil(dt * 90)); for (var i = 0; i < m; i++) stir(dt / m)
        dress(dt); veil.lay(hem, flat, way.time); stars.step(way.time); busy = hem.length > 1 || stars.busy
    }
    Veil { id: veil; anchors.fill: parent; drift: root.drift; unit: 0.8 * root.k; tall: root.k * root.high; life: 2.6 * root.stay; quick: root.quick }
    Puffs { id: stars; anchors.fill: parent; each: 2; gap: 26 * root.k; life: 2.2 * root.stay; fall: -9; spread: 40 * root.k * root.high; size: 0.9 * Math.sqrt(root.k) }
}
