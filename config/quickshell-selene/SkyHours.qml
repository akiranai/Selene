pragma Singleton
import QtQuick

// SkyHours — the nine hours of the Nod-Krai night. Every surface that shows Selene's sky
// lives at a fixed hour; swapping carousel discs turns the sky forward through them
// (spec: docs/dev/superpowers/specs/2026-12-05-sky-hours-aurora-design.md).
//
// A record holds the hour's look: colour grade (top / horizon / glow), how much of the user's
// sky picture survives (`picture`, never below 0.25) and how much of its highlights return
// (`highlight`, keeps the picture's moon luminous), star level and rotation (`starAngle`,
// 15° per hour of the real sky), abyss smoke, meteor multiplier, the aurora's three style
// weights (curtains / veils / crown) and strength, the calm hole around the disc, and the
// aurora's hem/tip colours, its veil colour and how high the veils sit (`veilY`, + = lower).
// Colours are Fable's art direction, nudged toward the live palette
// by hc() so hours follow palette changes without losing their lightness.
QtObject {
    id: sky

    readonly property var names: ["launcher-dusk", "launcher", "calendar", "console", "overview", "power",
                                  "astrolabe", "skychart", "meteore", "settings", "switcher", "lock"]

    // hex colour, its chroma pulled 25 % toward a palette token scaled to the same luminance
    function _lum(c) { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }
    function hc(hex, token) {
        var c = Qt.color(hex), t = Qt.color(token)
        var lc = _lum(c), lt = Math.max(_lum(t), 1e-4), k = lc / lt
        function ch(a, b) { return Math.max(0, Math.min(1, a + 0.25 * (b * k - a))) }
        var r = Qt.rgba(ch(c.r, t.r), ch(c.g, t.g), ch(c.b, t.b), 1)
        // scaled tokens can clip; re-normalise so the hour keeps its exact lightness
        var lr = _lum(r)
        if (lr > 1e-4) { var s = lc / lr; r = Qt.rgba(Math.min(1, r.r * s), Math.min(1, r.g * s), Math.min(1, r.b * s), 1) }
        return r
    }

    function _rec(o) {
        var d = { dip: 0, glowAmt: 0, picture: 0.3, highlight: 0.6, stars: 0.5, smoke: 0.3, meteors: 1,
                  curtains: 0, veils: 0, crown: 0, auroraAmt: 1, calm: 1,
                  hem: Qt.color(Config.cosmicAuroraColor), tip: Theme.magenta, glow: Theme.astral,
                  veil: hc("#bfe3ff", Theme.starlight), veilY: 0 }
        for (var k in o) d[k] = o[k]
        d.picture = Math.max(0.25, d.picture)
        return d
    }

    // rebuilt whenever a palette token (or the user's aurora colour) changes
    readonly property var _recs: {
        var T = Theme
        var cal = _rec({ top: hc("#050a22", T.midnight), horizon: hc("#1b2a5c", T.crystal), glow: hc("#bfe3ff", T.starlight), glowAmt: 0.15,
                         picture: 0.25, highlight: 1.0, stars: 0.5, starAngle: 45, smoke: 0.3, meteors: 0.8, crown: 0.95, tip: T.gold })
        var r = {
            "launcher-dusk": _rec({ top: hc("#262952", T.indigo), horizon: hc("#78566a", T.rose), glow: hc("#604aa0", T.astral), glowAmt: 0.5,
                                    picture: 0.45, highlight: 0.4, stars: 0.3, starAngle: -15, smoke: 0.9, meteors: 0.5, auroraAmt: 0 }),
            "launcher":  _rec({ top: hc("#0a1238", T.indigo), horizon: hc("#2a3a7c", T.crystal), glow: hc("#604aa0", T.astral), glowAmt: 0.35,
                                picture: 0.35, highlight: 0.7, stars: 0.55, starAngle: 0, smoke: 0.6, crown: 0.6, veils: 0.3, tip: T.gold }),
            "calendar":  cal,
            "console":   _rec({ top: hc("#06102a", T.midnight), horizon: hc("#123a52", T.teal), glow: hc("#7fdcb0", T.aurora), glowAmt: 0.25,
                                picture: 0.25, stars: 0.45, starAngle: 60, smoke: 0.4, curtains: 1.0, tip: T.magenta }),
            "overview":  _rec({ top: hc("#071a2e", T.midnight), horizon: hc("#1d5560", T.teal), glow: hc("#6abfbf", T.teal), glowAmt: 0.15,
                                picture: 0.30, stars: 0.6, starAngle: 75, veils: 0.6, curtains: 0.35, tip: T.cyan,
                                veil: hc("#96e4dc", T.teal), veilY: 0.02 }),
            "power":     _rec({ top: hc("#08050f", T.void_), horizon: hc("#501a36", T.rose), glow: hc("#c45470", T.rose), glowAmt: 0.8,
                                picture: 0.25, highlight: 0.35, stars: 0.2, starAngle: 90, smoke: 0.9, meteors: 0.5, veils: 0.3,
                                hem: T.rose, tip: T.magenta, veil: hc("#c86880", T.rose), veilY: 0.21 }),
            "astrolabe": _rec({ top: hc("#0b0e3a", T.indigo), horizon: hc("#263280", T.crystal), glow: hc("#5a4a9c", T.astral), glowAmt: 0.2,
                                picture: 0.40, highlight: 0.7, stars: 0.5, starAngle: 105, smoke: 0.35, curtains: 1.0, crown: 0.55, tip: T.magenta }),
            "skychart":  _rec({ top: hc("#020309", T.void_), horizon: hc("#0a1024", T.midnight), glowAmt: 0,
                                picture: 0.25, highlight: 0.5, stars: 1.7, starAngle: 112.5, smoke: 0.15, veils: 1.0, auroraAmt: 0.025, veilY: -0.04 }),
            "meteore":   _rec({ top: hc("#081430", T.midnight), horizon: hc("#26427a", T.crystal), glow: hc("#e2b96a", T.gold), glowAmt: 0.1,
                                picture: 0.30, stars: 0.8, starAngle: 120, meteors: 2.0, veils: 0.5, tip: T.gold,
                                veil: hc("#c8e8ff", T.starlight), veilY: -0.02 }),
            "settings":  _rec({ top: hc("#182250", T.crystal), horizon: hc("#7688c4", T.starlight), glow: hc("#bfe3ff", T.starlight), glowAmt: 0.2,
                                picture: 0.36, stars: 0.2, starAngle: 130, smoke: 0.1, meteors: 0.5, veils: 0.25, tip: T.starlight,
                                veil: hc("#e1eeff", T.starlight), veilY: -0.07 }),
            "switcher":  _rec({ top: cal.top, horizon: cal.horizon, glow: cal.glow, glowAmt: cal.glowAmt, picture: cal.picture, highlight: cal.highlight,
                                stars: cal.stars, starAngle: cal.starAngle, smoke: cal.smoke, meteors: cal.meteors, veils: 0.3 }),
            "lock":      _rec({ top: cal.top, horizon: cal.horizon, glow: cal.glow, glowAmt: cal.glowAmt, picture: cal.picture, highlight: cal.highlight,
                                stars: cal.stars, starAngle: cal.starAngle, smoke: cal.smoke, meteors: 0, crown: 0.6, tip: T.gold })
        }
        return r
    }

    function hour(name) { return _recs[name] || _recs["calendar"] }

    readonly property var carouselOrder: ["launcher", "calendar", "console", "overview", "power",
                                          "astrolabe", "skychart", "meteore", "settings"]
    // the hour a surface lives at (carousel discs + the Alt-Tab switcher; anything else: midnight)
    function forSurface(name) { return _recs[name] || _recs["calendar"] }
    // crossing between the last and first hour (pre-dawn ↔ nightfall) skips the day
    function isWrap(from, to) { return (from === "settings" && to === "launcher") || (from === "launcher" && to === "settings") }
    // darkening bump for a wrap swap: 0 at both ends, ~0.85 mid-way
    // a copy of an hour with no wrap dip — for surfaces that borrow the hour mid-turn and hold it
    function settled(h) { var o = {}; for (var k in h) o[k] = h[k]; o.dip = 0; return o }
    function dipAt(t) { var s = Math.sin(Math.PI * Math.max(0, Math.min(1, t))); return 0.85 * s * s }

    // blend two records; colours per channel, numbers linearly. `forward`: the star angle may
    // only grow (the night turns on past 360° instead of rewinding). Blending FROM a blend
    // retargets smoothly (a record in, a record out).
    // colours may arrive as strings (Config stores hex); mixing a string gives black
    function _mixc(a, b, t) { a = Qt.color(a); b = Qt.color(b); return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function _isColour(v) { return v !== undefined && v !== null && (v.r !== undefined || (typeof v === "string" && v.charAt(0) === "#")) }
    function blend(a, b, t, forward) {
        t = Math.max(0, Math.min(1, t))
        var o = {}
        for (var k in a) {
            var va = a[k], vb = b[k]
            if (typeof va === "number") o[k] = va + (vb - va) * t
            else if (_isColour(va) && _isColour(vb)) o[k] = _mixc(va, vb, t)
            else o[k] = t < 0.5 ? va : vb
        }
        var tb = b.starAngle
        if (forward) while (tb < a.starAngle) tb += 360
        o.starAngle = a.starAngle + (tb - a.starAngle) * t
        return o
    }

    // the record a swap turns TO, its star angle unwrapped from `from`: dir > 0 turns forward
    // (past 360°), dir < 0 turns back; a plain jump (no wrap) takes the short way; with reduced
    // motion the stars stay put (only colours and strengths cross-fade)
    function towards(from, to, dir, wrap, reduced) {
        var o = {}
        for (var k in to) o[k] = to[k]
        var a = from.starAngle, b = to.starAngle
        if (reduced) { o.starAngle = a; return o }
        if (dir >= 0) { while (b < a) b += 360 } else { while (b > a) b -= 360 }
        if (!wrap) { if (b - a > 180) b -= 360; if (a - b > 180) b += 360 }
        o.starAngle = b
        return o
    }

    // the idle screensaver walks the whole night: each hour holds ~52 s, then eases into the
    // next over ~8 s; pre-dawn → nightfall dips through near-black (never through day)
    function walk(minutes) {
        var n = carouselOrder.length
        var m = ((minutes % n) + n) % n
        var i = Math.floor(m), f = m - i
        var a = hour(carouselOrder[i]), b = hour(carouselOrder[(i + 1) % n])
        var e = Math.max(0, (f - 52 / 60) / (8 / 60))
        e = e * e * (3 - 2 * e)
        var wrap = i === n - 1
        var r = blend(a, b, e, true)   // the wrap ends at 360°, which is launcher's 0° on the sky
        r.dip = wrap ? dipAt(e) : 0
        return r
    }

    // the wall clock's night hour (the living bar, notifications): 18:00 nightfall (launcher) →
    // 06:00 pre-dawn (settings) through the carousel's hours, 1.5 h apart; the day holds dusk,
    // easing out of pre-dawn 06→07 and into nightfall 17→18. h: hours 0..24 (fractions ok)
    function clockHour(h) {
        h = ((h % 24) + 24) % 24
        var sm = function(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x) }
        var n = carouselOrder.length, t = (h - 18 + 24) % 24
        if (t <= 12) {
            var m = t / 12 * (n - 1), i = Math.min(n - 2, Math.floor(m))
            return blend(hour(carouselOrder[i]), hour(carouselOrder[i + 1]), sm(m - i))
        }
        if (h < 7)  return blend(hour(carouselOrder[n - 1]), hour("launcher-dusk"), sm(h - 6))
        if (h >= 17) return blend(hour("launcher-dusk"), hour(carouselOrder[0]), sm(h - 17))
        return hour("launcher-dusk")
    }

    // the clock hour right now, re-read each minute (shared by the bar and the toasts)
    function _nowH() { var d = new Date(); return d.getHours() + d.getMinutes() / 60 }
    property var clock: clockHour(_nowH())
    property Timer _clockTick: Timer { interval: 60000; running: true; repeat: true
                                       onTriggered: clock = clockHour(_nowH()) }

    // the carousel sky publishes what it shows (the shortcuts overlay borrows it)
    property var current: hour("calendar")
    property bool carouselActive: false
}
