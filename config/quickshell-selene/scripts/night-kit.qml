import QtQuick
import "../paint-logic.js" as Paint

// The painted lake in single coloured pictures (shaders/night-pieces.glsl) and as one finished scene, for other programs.
// Run by night-kit.sh, without a window on the screen:  qml night-kit.qml -- out=DIR tokens=JSON [colours=1]
Item {
    id: kit
    width: 4; height: 4
    function arg(k, d) { var a = Qt.application.arguments, r = d; a.forEach(function(x) { if (x.indexOf(k + "=") === 0) r = x.slice(k.length + 1) }); return r }
    readonly property string out: arg("out", "/tmp")
    readonly property url pics: Qt.resolvedUrl("../assets/painted")
    readonly property var night: Paint.paint(JSON.parse(arg("tokens", "{}")))
    readonly property real phase: 0.13                       // always the young moon: a new moon would leave the sky empty
    // the scene all pieces are cut from: 16:10, the moon upper right, a branch from the upper right corner; places in heights
    readonly property real asp: 1.6
    readonly property real moonX: asp - 0.232
    readonly property real moonY: 0.205
    readonly property real spW: 0.80
    function sheet(second) {
        var n = night, c = second ? [12, 15, 18, 21] : [0, 3, 6, 9], row = function(j) { return c.map(function(i) { return n[i + j] }) }, r = row(0), g = row(1), b = row(2)
        return Qt.matrix4x4(r[0], r[1], r[2], r[3], g[0], g[1], g[2], g[3], b[0], b[1], b[2], b[3], second ? 0 : n[24], second ? 0 : n[25], second ? 0 : n[26], 0)
    }
    // name, kind, part, place (left, top, right, bottom in heights), pixels per height, time
    readonly property real hz: 0.672
    readonly property var pieces: {
        var a = asp, w = spW, sx = a + 0.05 - w, sy = -0.05, o = []
        o.push({ n: "sky", k: 0, part: [0, 0], at: [0, 0, 2.4, 1], px: 640, t: 40, moon: [-60, 0], asp: 2.4 })
        o.push({ n: "moon", k: 1, part: [0.62, 0.55], at: [moonX - 0.34, moonY - 0.34, moonX + 0.34, moonY + 0.34], px: 1000, t: 0, r: 0.085 })
        o.push({ n: "clouds-high", k: 2, part: [0, 0], at: [0, 0.36, 4.6, 0.60], px: 440, t: 0, asp: 4.6, moon: [0.5, 0.2] })
        o.push({ n: "shore-left", k: 3, part: [0, 0], at: [-0.10, 0.48, 1.05, 0.86], px: 900, t: 12 })
        o.push({ n: "shore-right", k: 3, part: [1, 0], at: [a - 0.76, 0.53, a + 0.16, 0.86], px: 900, t: 12 })
        for (var i = 0; i < 3; i++) o.push({ n: "path-" + (i + 1), k: 4, part: [0.85, 0], at: [moonX - 0.42, hz, moonX + 0.42, 1], px: 900, t: 20 + i * 1.7 })
        o.push({ n: "lilies-left", k: 5, part: [0, 0], at: [0, hz + 0.01, 0.76, hz + 0.01 + 0.76 / 2.4], px: 1300, t: 5, banks: [0.76, 0.76, 0.01, 0.01] })
        o.push({ n: "lilies-right", k: 5, part: [1, 0], at: [a - 0.76, hz + 0.01, a, hz + 0.01 + 0.76 / 2.4], px: 1300, t: 5, banks: [0.76, 0.76, 0.01, 0.01] })
        o.push({ n: "branch", k: 6, part: [0, 0], at: [sx, 0, a, sy + w * 0.75], px: 1300, t: 3 })
        for (i = 0; i < 3; i++) o.push({ n: "aurora-" + (i + 1), k: 7, part: [1.25, 0], at: [0, 0, 2.4, 0.66], px: 300, t: 30 + i * 9, asp: 2.4, moon: [0.86, 0.2] })
        ;[[0.4, 1], [2.1, 0.7], [4.0, 0.45]].forEach(function(p, i) { o.push({ n: "petal-" + (i + 1), k: 8, part: p, at: [0, 0, 0.05, 0.05], px: 1300, t: 0 }) })
        return o
    }
    component Piece: Image { visible: false; mipmap: true; asynchronous: false }
    Piece { id: cloudSrc; source: kit.pics + "/cloud-banks.png" }
    Piece { id: formSrc;  source: kit.pics + "/cloud-forms.png"; mipmap: false }
    Piece { id: farSrc;   source: kit.pics + "/lake-hills-far.png" }
    Piece { id: moonSrc;  source: kit.pics + "/lake-moon.png" }
    Piece { id: leftSrc;  source: kit.pics + "/lilies-lake-left.png" }
    Piece { id: rightSrc; source: kit.pics + "/lilies-lake-right.png" }
    Piece { id: treeSrc;  source: kit.pics + "/menu-branch-a.png" }
    property int turn: -1
    property var now: turn >= 0 && turn < pieces.length ? pieces[turn] : null
    readonly property size res: now ? Qt.size((now.asp || asp) * now.px, now.px) : Qt.size(16, 10)
    readonly property point moonAt: now ? (now.moon ? Qt.point(now.moon[0], now.moon[1]) : Qt.point(moonX / asp, moonY)) : Qt.point(0, 0)
    readonly property vector4d spray: Qt.vector4d(0.05 - spW, -0.05, spW, spW * 0.75)
    ShaderEffect {
        id: airsIn; width: Math.max(1, Math.round(kit.res.width * 0.6)); height: 3 * Math.max(1, Math.round(kit.res.height * 0.79 * 0.6))
        fragmentShader: Qt.resolvedUrl("../shaders/moon-gate-air.frag.qsb")
        property var hills: treeSrc
        property var clouds: cloudSrc
        property real time: kit.now ? kit.now.t : 0
        property size res: kit.res
        property point moonAt: kit.moonAt
        property real gx: -0.6
        property vector4d spray: kit.spray
        property real moonR: one.moonR
        property real phase: one.phase
    }
    ShaderEffectSource { id: airsSrc; visible: false; sourceItem: airsIn; hideSource: true; smooth: true; format: ShaderEffectSource.RGBA16F; width: airsIn.width; height: airsIn.height; textureSize: Qt.size(width, height) }
    ShaderEffect {
        id: one
        width: kit.now ? Math.round((kit.now.at[2] - kit.now.at[0]) * kit.now.px) : 4; height: kit.now ? Math.round((kit.now.at[3] - kit.now.at[1]) * kit.now.px) : 4
        fragmentShader: Qt.resolvedUrl("../shaders/night-pieces.frag.qsb")
        property var clouds: cloudSrc
        property var forms: formSrc
        property var hills: treeSrc
        property var farHills: farSrc
        property var moonTex: moonSrc
        property var airs: airsSrc
        property var bankL: leftSrc
        property var bankR: rightSrc
        property var lotus: treeSrc
        property real time: kit.now ? kit.now.t : 0
        property real horizon: 0.60
        property real moonR: kit.now && kit.now.r ? kit.now.r : 0.085
        property real moonFit: 0.985
        property real phase: kit.now && kit.now.k === 1 ? kit.phase : 0.42      // the light on leaves and water: a friendly bright night
        property real arrived: 1
        property real gain: 1
        property size res: kit.res
        property point moonAt: kit.moonAt
        property vector4d beats: Qt.vector4d(1, 1, 1, 1)
        property vector4d air: Qt.vector4d(0, 0, 0, 0)
        property vector4d more: Qt.vector4d(0, 0, 0, 0)
        property vector4d mood: Qt.vector4d(0, 0.2, 0, 0)
        property real rainTime: 0
        property real gx: -0.6
        property vector4d banks: kit.now && kit.now.banks ? Qt.vector4d(kit.now.banks[0], kit.now.banks[1], kit.now.banks[2], kit.now.banks[3]) : Qt.vector4d(0.76, 0.76, 0.01, 0.01)
        property vector4d stand: Qt.vector4d(0, 0, 0, 0)
        property vector4d spray: kit.spray
        property vector4d spread: Qt.vector4d(0, 0, 0, 0)
        property matrix4x4 n0a: kit.sheet(false)
        property matrix4x4 n0b: kit.sheet(true)
        property matrix4x4 n1a: n0a
        property matrix4x4 n1b: n0b
        property matrix4x4 n2a: n0a
        property matrix4x4 n2b: n0b
        property matrix4x4 n3a: n0a
        property matrix4x4 n3b: n0b
        property vector4d view: kit.now ? Qt.vector4d(kit.now.at[0], kit.now.at[1], kit.now.at[2], kit.now.at[3]) : Qt.vector4d(0, 0, 1, 1)
        property vector4d part: kit.now ? Qt.vector4d(kit.now.part[0], kit.now.part[1], 0, 0) : Qt.vector4d(0, 0, 0, 0)
        property real piece: kit.now ? kit.now.k : 0
    }
    // one after the other: set, let two frames pass, take the picture
    property int wait: 0
    FrameAnimation { running: true; onTriggered: { if (kit.wait-- > 0) return; if (kit.wait === -1) kit.take() } }
    function next() { turn += 1; if (turn >= pieces.length) { whole.active = true; return } wait = 2 }
    function take() {
        var p = now, ok = one.grabToImage(function(r) { var f = kit.out + "/" + p.n + ".png"; console.log((r.saveToFile(f) ? "ok " : "FAILED ") + p.n + " " + p.at.join(",")); kit.next() })
        if (!ok) { console.log("FAILED " + p.n); Qt.exit(1) }
    }
    // at last all of them together, as painted.css of the skins does it: a still picture for programs that can show only that
    Loader {
        id: whole; active: false
        sourceComponent: Item {
            id: scene; width: 2560; height: 1440
            readonly property real u: height
            component Part: Image { property var at: [0, 0, 1, 1]; property bool east: false; asynchronous: false; cache: false; smooth: true; mipmap: true
                source: "file://" + kit.out + "/" + name + ".png"; property string name: ""
                x: east ? scene.width - (kit.asp - at[0]) * scene.u : at[0] * scene.u; y: at[1] * scene.u; width: (at[2] - at[0]) * scene.u; height: (at[3] - at[1]) * scene.u }
            function place(n) { return kit.pieces.filter(function(p) { return p.n === n })[0].at }
            Part { name: "sky"; at: [0, 0, 2.4, 1]; x: (scene.width - width) / 2 }
            Part { name: "moon"; at: scene.place(name); east: true }
            Part { name: "aurora-2"; at: [0, 0, scene.width / scene.u, 0.66] }
            Part { name: "clouds-high"; at: scene.place(name) }
            Part { name: "shore-left"; at: scene.place(name) }
            Part { name: "shore-right"; at: scene.place(name); east: true }
            Part { name: "path-1"; at: scene.place(name); east: true }
            Part { name: "lilies-left"; at: scene.place(name) }
            Part { name: "lilies-right"; at: scene.place(name); east: true }
            Part { name: "branch"; at: scene.place(name); east: true }
        }
        onLoaded: kit.wholeWait = 3
    }
    property int wholeWait: -1
    FrameAnimation { running: whole.active; onTriggered: { if (kit.wholeWait < 0) return; if (kit.wholeWait-- > 0) return
        whole.item.grabToImage(function(r) { console.log((r.saveToFile(kit.out + "/scene.png") ? "ok " : "FAILED ") + "scene"); console.log("done"); Qt.quit() }) } }
    Component.onCompleted: {
        var n = Paint.named(night), c = { top: n.sky[0], low: n.sky[1], haze: n.sky[2], shade: n.tones[0], middle: n.tones[1], light: n.tones[2], warm: n.warm, "aurora-low": n.sky[3], "aurora-high": n.sky[4] }
        console.log("colours " + JSON.stringify(c)); if (arg("colours", "") !== "") Qt.quit(); else next()
    }
}
