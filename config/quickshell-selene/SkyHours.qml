pragma Singleton
import QtQuick

// SkyHours — the nine hours of the night. Every menu lives at one of them and a change of menu turns on to the next: the lake behind the
// menus (overlays/MenuLake.qml) takes the colours of its northern light from here, and so does the bar, at the hour of the wall clock.
//
// An hour is three colours: the foot of the light (`hem`), its upper end (`tip`) and the pale `veil` over it. They are the chosen art
// direction, nudged toward the live palette by hc(), so an hour follows a change of palette without losing its lightness.
QtObject {
    id: sky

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

    // rebuilt whenever a colour of the palette (or the chosen colour of the aurora) changes
    readonly property var _hours: {
        var T = Theme, green = Qt.color(Config.cosmicAuroraColor), pale = hc("#bfe3ff", T.starlight)
        function h(tip, veil, hem) { return { hem: hem || green, tip: tip, veil: veil || pale } }
        return {
            "launcher-dusk": h(T.magenta),      // before the launcher's sun has set
            "launcher":  h(T.gold),
            "calendar":  h(T.gold),
            "console":   h(T.magenta),
            "overview":  h(T.cyan, hc("#96e4dc", T.teal)),
            "power":     h(T.magenta, hc("#c86880", T.rose), T.rose),
            "astrolabe": h(T.magenta),
            "skychart":  h(T.magenta),
            "meteore":   h(T.gold, hc("#c8e8ff", T.starlight)),
            "settings":  h(T.starlight, hc("#e1eeff", T.starlight)),
            "switcher":  h(T.magenta)
        }
    }
    readonly property var carouselOrder: ["launcher", "calendar", "console", "overview", "power",
                                          "astrolabe", "skychart", "meteore", "settings"]
    // the hour a surface lives at (the menus, and what else lies on the lake; anything else: midnight)
    function hour(name) { return _hours[name] || _hours["calendar"] }

    function _mixc(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    // an hour in, an hour out: blending from a blend turns on smoothly from whatever is on the screen
    function blend(a, b, t) {
        t = Math.max(0, Math.min(1, t))
        return { hem: _mixc(a.hem, b.hem, t), tip: _mixc(a.tip, b.tip, t), veil: _mixc(a.veil, b.veil, t) }
    }

    // the wall clock's night hour: 18:00 nightfall (launcher) → 06:00 pre-dawn (settings) through the menus' hours, 1.5 h apart; the day
    // holds dusk, easing out of pre-dawn 06→07 and into nightfall 17→18. h: hours 0..24 (fractions ok)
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

    // the clock hour right now, re-read each minute
    function _nowH() { var d = new Date(); return d.getHours() + d.getMinutes() / 60 }
    property real _h: _nowH()
    property var clock: clockHour(_h)          // bound to the colours too: written by the clock it would keep the old ones until the next minute
    property Timer _clockTick: Timer { interval: 60000; running: true; repeat: true
                                       onTriggered: _h = _nowH() }
}
