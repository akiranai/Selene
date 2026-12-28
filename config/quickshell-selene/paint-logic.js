.pragma library
// The colours of the painted night (lock screen, lake, menus, Win+Tab) for any palette, and the list of palettes Vision keeps.
// Five palettes are tuned by hand; every other night is worked out from its tokens. Near a tuned one the hand's touch fades
// out little by little, so that a colour changed slowly in Vision never makes the lake jump.
// A night here is a flat list of figures 0..1, red, green, blue of each of ORDER, one after the other.
var PLAIN = { "void": "#060818", midnight: "#0c1230", indigo: "#141d44", nebula: "#3a2f6e", astral: "#5a4a9c", magenta: "#9d5bd2", crystal: "#5b8fe6", cyan: "#8fd0ff",
              starlight: "#bfe3ff", gold: "#e2b96a", deepgold: "#b8923f", moonstone: "#f5ede4", rose: "#d4899a", teal: "#6abfbf", aurora: "#7fdcb0" }
var ORDER = ["sky top", "sky low", "haze", "shade", "middle", "light", "warm", "aurora low", "aurora high", "fire body", "fire bright"]
// what of a palette goes into its night, and the five by hand: those tokens, and the night in ORDER
var USED = ["void", "midnight", "nebula", "astral", "crystal", "starlight", "moonstone", "gold", "aurora", "magenta"]
var HAND = [
    { t: ["#060818", "#0c1230", "#3a2f6e", "#5a4a9c", "#5b8fe6", "#bfe3ff", "#f5ede4", "#e2b96a", "#7fdcb0", "#9d5bd2"], night: ["#05071c", "#1a1a52", "#4a55c8", "#0a1030", "#3a55b8", "#e6ecff", "#ffe2a8", "#2fb4c8", "#5a4bd8", "#4f9dff", "#e4f4ff"] },
    { t: ["#060a1a", "#0c1430", "#2c3a6e", "#6478c4", "#66c2e8", "#d6f0fb", "#f2f6fb", "#e6c87a", "#8fe0c0", "#8a90d8"], night: ["#021020", "#08395e", "#2f8fd0", "#04203c", "#1f86c4", "#dcfbff", "#e6fffb", "#49e0d0", "#2a6fe0", "#2fd0e6", "#e6fffb"] },
    { t: ["#0a0a16", "#14142c", "#383052", "#a78fcc", "#93a8da", "#ece4f8", "#f4eefb", "#d8c2cc", "#b8d8c8", "#bf9ede"], night: ["#0b0618", "#2c1a4e", "#8a62cc", "#1c0f34", "#7a58b4", "#f6e6fb", "#ffe6f4", "#7fb0f0", "#d070d8", "#b58cff", "#fdeeff"] },
    { t: ["#140a0c", "#1e0e12", "#3a2030", "#9a5f7a", "#b56a72", "#f0d4d8", "#f6e9e3", "#cf4a4a", "#82d2ba", "#ad5f82"], night: ["#0e0408", "#3a0f18", "#b0402e", "#1e060c", "#a2322a", "#ffd9a0", "#ffb25a", "#ff9a4a", "#c02858", "#ff7a35", "#fff0c4"] },
    { t: ["#05101a", "#0a1622", "#20384f", "#5a7fb2", "#6cc0e2", "#d2f2fa", "#e8f2f8", "#a6bcc8", "#79d8c8", "#6c92ca"], night: ["#02040a", "#0c1c30", "#3f6f9c", "#04070f", "#35608c", "#eefaff", "#ffffff", "#9fe8f4", "#3a62b0", "#8fdcff", "#ffffff"] }]

// what a new desktop starts with beside the built-in colours: four sets whose nights are tuned above
var STARTERS = [
    { name: "Water Lily", mode: "theme", accent: "#5fb4d6", swatches: ["#5fb4d6", "#a6e2f5", "#e6c87a", "#8a90d8", "#74cccc", "#f2f6fb"],
      tokens: { astral: "#6478c4", aurora: "#8fe0c0", crystal: "#66c2e8", cyan: "#a6e2f5", deepgold: "#b8943f", gold: "#e6c87a", indigo: "#16224a", magenta: "#8a90d8", midnight: "#0c1430", moonstone: "#f2f6fb", nebula: "#2c3a6e", rose: "#e89ab0", starlight: "#d6f0fb", teal: "#74cccc", "void": "#060a1a" } },
    { name: "Wisteria", mode: "theme", accent: "#c2acdc", swatches: ["#c2acdc", "#bf9ede", "#ece4f8", "#93a8da", "#d4aac8", "#20203e"],
      tokens: { astral: "#a78fcc", aurora: "#b8d8c8", crystal: "#93a8da", cyan: "#c8d6f2", deepgold: "#a88f98", gold: "#d8c2cc", indigo: "#20203e", magenta: "#bf9ede", midnight: "#14142c", moonstone: "#f4eefb", nebula: "#383052", rose: "#d4aac8", starlight: "#ece4f8", teal: "#a0c4cc", "void": "#0a0a16" } },
    { name: "Red Plum", mode: "theme", accent: "#d63b46", swatches: ["#d63b46", "#e8707a", "#ad5f82", "#5fc4ac", "#f6e9e3", "#2c1820"],
      tokens: { astral: "#9a5f7a", aurora: "#82d2ba", crystal: "#b56a72", cyan: "#d89aa0", deepgold: "#97333a", gold: "#cf4a4a", indigo: "#2c1820", magenta: "#ad5f82", midnight: "#1e0e12", moonstone: "#f6e9e3", nebula: "#3a2030", rose: "#e8707a", starlight: "#f0d4d8", teal: "#5fc4ac", "void": "#140a0c" } },
    { name: "First Frost", mode: "theme", accent: "#76d2e6", swatches: ["#76d2e6", "#9fe2f2", "#a6bcc8", "#6c92ca", "#e8f2f8", "#102236"],
      tokens: { astral: "#5a7fb2", aurora: "#79d8c8", crystal: "#6cc0e2", cyan: "#9fe2f2", deepgold: "#788f9a", gold: "#a6bcc8", indigo: "#102236", magenta: "#6c92ca", midnight: "#0a1622", moonstone: "#e8f2f8", nebula: "#20384f", rose: "#b3a0cc", starlight: "#d2f2fa", teal: "#6fd0d0", "void": "#05101a" } }
]
function starters() { return JSON.parse(JSON.stringify(STARTERS)) }
// the wallpaper of a screen: its own, the picture for all of them, or the painted gate (a desktop is never just black)
function wallpaperOf(map, file, dir, screen) { return (map || {})[screen] || (file ? dir + file : "selene:moon-gate") }

function _ok(c) { return typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c) }
function _rgb(hex) { return [1, 3, 5].map(function(i) { return parseInt(hex.substr(i, 2), 16) / 255 }) }
function _hex(v) { return "#" + v.map(function(x) { return ("0" + Math.round(Math.max(0, Math.min(1, x)) * 255).toString(16)).slice(-2) }).join("") }
function _mix(a, b, t) { return a.map(function(v, i) { return v + (b[i] - v) * t }) }
// the same hue, stronger and brighter: the body of a fire
function _vivid(c) {
    var top = Math.max(c[0], c[1], c[2]), low = Math.min(c[0], c[1], c[2]), s = top > 0 ? (top - low) / top : 0, S = Math.min(1, s * 1.2), V = Math.max(0.95, top)
    return c.map(function(v) { return s > 0 ? V * (1 - S * (top - v) / (top - low)) : V })
}
function _brighter(c, k) { var top = Math.max(c[0], c[1], c[2]) * k; return c.map(function(v) { return Math.min(1, v * k + Math.max(0, top - 1) * 0.6) }) }

// all fifteen tokens of a palette: what it leaves out or writes wrongly is built in
function full(tokens) { var t = {}; for (var k in PLAIN) t[k] = tokens && _ok(tokens[k]) ? tokens[k].toLowerCase() : PLAIN[k]; return t }
function same(a, b) { return JSON.stringify(full(a)) === JSON.stringify(full(b)) }

function _worked(c) {      // c: the figures of USED
    var v = {}; USED.forEach(function(k, i) { v[k] = c[i] })
    return [_mix(v["void"], v.midnight, 0.3), _mix(v.midnight, v.nebula, 0.6), _mix(v.astral, v.crystal, 0.5),
            _mix(v.midnight, v.nebula, 0.3), _mix(v.nebula, v.crystal, 0.55), _mix(v.starlight, v.moonstone, 0.5),
            v.gold, v.aurora, v.magenta, _vivid(v.crystal), _brighter(v.starlight, 1.1)].reduce(function(all, x) { return all.concat(x) }, [])
}
var _hand = HAND.map(function(h) { var c = h.t.map(_rgb), w = _worked(c), n = h.night.map(_rgb).reduce(function(all, x) { return all.concat(x) }, [])
    return { c: c, more: n.map(function(v, i) { return v - w[i] }) } })
var REACH = 0.08      // how far from a tuned palette the hand still shows (squared distance over all its tokens)

function paint(tokens) {
    var t = full(tokens), c = USED.map(function(k) { return _rgb(t[k]) }), night = _worked(c)
    var far = _hand.map(function(h) { var d = 0; h.c.forEach(function(x, i) { for (var j = 0; j < 3; j++) d += (x[j] - c[i][j]) * (x[j] - c[i][j]) }); return d })
    _hand.forEach(function(h, k) {      // each hand counts wholly at its own palette and not at all at the others
        var near = Math.exp(-far[k] / REACH); far.forEach(function(d, j) { if (j !== k) near *= d / (d + far[k]) })
        if (near > 0.0005) night = night.map(function(v, i) { return v + near * h.more[i] })
    })
    return night.map(function(v) { return Math.max(0, Math.min(1, v)) })
}
function blend(a, b, t) { return t <= 0 ? a : t >= 1 ? b : a.map(function(v, i) { return v + (b[i] - v) * t }) }
function _bright(c) { var l = c.map(function(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }); return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2] }
function contrast(a, b) { var x = _bright(_rgb(a)) + 0.05, y = _bright(_rgb(b)) + 0.05; return Math.max(x, y) / Math.min(x, y) }
// a palette that is light all over makes a day instead of a night
function isDay(hues) { return _bright(_rgb(hues.sky[0])) > 0.25 }
// a colour for words on this ground: the same, or as much lighter (by day: darker) as it needs to be read; an own palette may have any
function legible(ink, ground, least, day) {
    var c = _rgb(ink), end = day ? [0, 0, 0] : [1, 1, 1]
    for (var t = 0; t < 1; t += 0.02) { var h = _hex(_mix(c, end, t)); if (contrast(h, ground) >= (least || 4.5)) return h }
    return _hex(end)
}
// how far a light has come after x of its time, both 0..1: it leaves the moon slowly and is still under way when it reaches the edge
function way(x) { x = Math.max(0, Math.min(1, x)); return x * x * (2 - x) }
// the season of a day, by the calendar: 0 blossom, 1 summer, 2 autumn, 3 winter
function seasonOf(ms, south) { return (Math.floor((new Date(ms).getMonth() + 10) % 12 / 3) + (south ? 2 : 0)) % 4 }
// the seasons go by: `first` stays for `hold`, turns into the next one during `turn`, and so on. [now, next, share of next], 0 blossom … 3 winter
function turnOfYear(gone, first, hold, turn) {
    var s = Math.max(0, gone) / (hold + turn), n = Math.floor(s), f = Math.max(0, ((s - n) * (hold + turn) - hold) / turn)
    return [(first + n) % 4, (first + n + 1) % 4, Math.round(f * 1e6) / 1e6]
}
// the same night under the names the painted surfaces ask for
// The painted night comes to rest and wakes again. s: { at, flow, lost } = last look (ms), how fast it moves (1..0), ms it has slept.
// Constant slowing, like a boat that glides to a stop; any length of time between two looks gives the same result.
function drift(s, now, resting, down, up) {
    var dt = Math.max(0, now - s.at), to = resting ? 0 : 1, dur = resting ? down : up, ramp = Math.min(dt, Math.abs(to - s.flow) * dur)
    var flow = ramp < dt ? to : s.flow + (to > s.flow ? 1 : -1) * ramp / dur
    return { at: now, flow: flow, lost: s.lost + ramp * (1 - (s.flow + flow) / 2) + (dt - ramp) * (1 - to) }
}
function named(night) {
    var h = []; for (var i = 0; i < ORDER.length; i++) h.push(_hex(night.slice(i * 3, i * 3 + 3)))
    return { warm: h[6], tones: [h[3], h[4], h[5]], sky: [h[0], h[1], h[2], h[7], h[8]], fire: [h[9], h[10]] }
}

// ── the list ──
function swatches(p) {
    var s = (p && p.swatches || []).filter(_ok).slice(0, 5); if (s.length === 5) return s
    var t = full(p && p.tokens); return [p && _ok(p.accent) ? p.accent : t.gold, t.crystal, t.magenta, t.teal, t.moonstone]
}
// put a palette where the one called `old` stands, or one of its own name; else at the end
function place(list, p, old) {
    var out = [], put = false, at = (list || []).some(function(e) { return e && e.name === old }) ? old : p.name
    ;(list || []).forEach(function(e) { if (!e) return; if (e.name === at) { if (!put) out.push(p); put = true } else if (e.name !== p.name) out.push(e) })
    if (!put) out.push(p)
    return out
}
// a name no other palette has: "Night", "Night 2" …
function free(name, list, old) {
    var taken = {}; (list || []).forEach(function(e) { if (e && e.name !== old) taken[e.name] = true })
    if (!taken[name]) return name
    for (var n = 2; ; n++) if (!taken[name + " " + n]) return name + " " + n
}
