import "."
import Quickshell
import QtQuick
import "../.."
import "pack.js" as Pack

// Fireflies: up to eight, each with a will of its own. They follow the pointer, gather about it when it rests, and go out one by one
Item {
    id: root
    property var way
    property real life: 1.6
    property var flies: []                  // where, which way, how much of it is there, its past, its own ways
    property bool busy: false
    property real late: 0
    readonly property real k: Config.cursorTrailSize
    readonly property real beat: Config.cursorTrailStay / 30     // how often the line it draws gets a new point
    Component.onCompleted: { var f = []; for (var i = 0; i < 8; i++) { var r = Math.random(); f.push({ x: 0, y: 0, vx: 0, vy: 0, on: 0, g: 0, h: [], a: 6.283 * i / 8 + r, turn: (i % 2 ? 1 : -1) * (0.9 + 0.8 * r), rate: 1.7 + 1.3 * Math.random(), o: 6.283 * Math.random(), far: 20 + 5.5 * ((i * 5) % 8), stay: 2.2 + 0.42 * ((i * 3) % 8) + 0.4 * r }) } flies = f }
    function step(dt) {
        var w = way, t = w.time, calm = Pack.ease(0.1, 1.3, w.rest), any = false, pts = [], now = []; late += dt; var keep = late >= beat; if (keep) late = Math.min(late - beat, beat)
        for (var i = 0; i < 8; i++) {
            var f = flies[i], stays = w.here && i < Config.trailFliesMany && w.rest < f.stay * Config.trailFliesStay / 5.5, p = Pack.was(w, 0.09 + 0.075 * i), r = f.far * (1 + 0.55 * calm) * Config.trailFliesFar
            if (f.on < 0.004 && stays) { f.x = w.x; f.y = w.y; f.vx = 60 * Math.cos(f.a); f.vy = 60 * Math.sin(f.a); f.h = []; for (var k = 0; k < 16; k++) f.h.push([f.x, f.y]) }
            f.on += ((stays ? 1 : 0) - f.on) * (1 - Math.exp(-dt / (stays ? 0.16 + 0.10 * i : 0.45))); if (!stays && f.on < 0.004) f.on = 0
            f.a += f.turn * dt * (1 + 0.6 * Math.sin(t * 0.8 + f.o)); var gx = p.x + Math.cos(f.a) * r + 9 * Math.sin(t * 2.1 + f.o), gy = p.y - 6 + Math.sin(f.a) * r * 0.78 + 8 * Math.sin(t * 2.7 + 2 * f.o)
            f.vx += ((gx - f.x) * 34 - f.vx * 8.2) * dt; f.vy += ((gy - f.y) * 34 - f.vy * 8.2) * dt; f.x += f.vx * dt; f.y += f.vy * dt
            f.g = f.on * (0.26 + 0.86 * Math.pow(0.5 + 0.5 * Math.sin(t * f.rate + f.o), 2)); if (f.on > 0) any = true
            if (keep && f.h.length) { f.h.unshift([f.x, f.y]); f.h.length = 16 }
            for (var m = 0; m < 8; m++) pts.push(f.h.length ? [f.h[2 * m][0], f.h[2 * m][1], f.h[2 * m + 1][0], f.h[2 * m + 1][1]] : [0, 0, 0, 0])
            now.push([f.x, f.y, f.g, Tint.own ? (i % 3 === 1 ? 1 : 0) : 0.275 + 0.275 * Math.sin(3 * f.o)])      // of one's own two colours each has one
        }
        busy = any; if (!any) return; Pack.lay(lines, "h", pts, 0, 16); lines.along = late / beat; Pack.lay(lines, "w", now, 0, 2); Pack.lay(lights, "w", now, 0, 2)
    }
    component Art: ShaderEffect { anchors.fill: parent; visible: root.busy; cullMode: ShaderEffect.NoCulling; mesh: GridMesh { resolution: Qt.size(cols, 1) }
        vertexShader: Quickshell.shellPath("shaders/trail-fly.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-fly.frag.qsb")
        property real cols; property real part; property real along: 0; property real time: 0; property real unit: root.k; property real own: Tint.own ? 1 : 0
        property matrix4x4 h0; property matrix4x4 h1; property matrix4x4 h2; property matrix4x4 h3; property matrix4x4 h4; property matrix4x4 h5; property matrix4x4 h6; property matrix4x4 h7
        property matrix4x4 h8; property matrix4x4 h9; property matrix4x4 h10; property matrix4x4 h11; property matrix4x4 h12; property matrix4x4 h13; property matrix4x4 h14; property matrix4x4 h15
        property matrix4x4 w0; property matrix4x4 w1
        readonly property var ink: Tint.trail; property color shade: ink.shade; property color middle: ink.middle; property color light: ink.light; property color low: ink.low; property color high: ink.high
        property color warm: ink.warm; property color gold: Tint.own ? ink.low : Qt.rgba(warm.r, warm.g * 0.80, warm.b * 0.46, 1); property color other: Tint.own ? ink.high : Tint.fly }
    Art { id: lines; cols: 8 * 34; part: 0 }
    Art { id: lights; cols: 8 * 4; part: 1 }
}
