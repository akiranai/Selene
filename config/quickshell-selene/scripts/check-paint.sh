#!/usr/bin/env bash
# check-paint.sh - paint-logic.js: the colours of the painted night for any palette, and the list of palettes Vision keeps.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh paint-logic.js <<'J'
var red = { "void": "#140a0c", midnight: "#1e0e12", nebula: "#3a2030", astral: "#9a5f7a", crystal: "#b56a72", starlight: "#f0d4d8", moonstone: "#f6e9e3", gold: "#cf4a4a", aurora: "#82d2ba", magenta: "#ad5f82" }
function far(a, b) { return Math.max.apply(null, a.map(function(v, i) { return Math.abs(v - b[i]) })) }
var plain = named(paint({}))
is("built-in colours, tuned by hand",   [plain.warm, plain.tones, plain.sky, plain.fire], ["#ffe2a8", ["#0a1030", "#3a55b8", "#e6ecff"], ["#05071c", "#1a1a52", "#4a55c8", "#2fb4c8", "#5a4bd8"], ["#4f9dff", "#e4f4ff"]])
is("a red palette, tuned by hand",      [named(paint(red)).warm, named(paint(red)).sky], ["#ffb25a", ["#0e0408", "#3a0f18", "#b0402e", "#ff9a4a", "#c02858"]])
is("no palette at all",                 [paint(null), paint(undefined)], [paint({}), paint({})])
var green = { "void": "#04120a", midnight: "#0a2014", nebula: "#1e4a30", astral: "#3c7a50", crystal: "#5ac080", starlight: "#d0ffe0", moonstone: "#f0fff4", gold: "#d0c060", aurora: "#90f0a0", magenta: "#80b0a0" }
is("an own palette: its gold is the warm light, its aurora stands in the sky", [named(paint(green)).warm, named(paint(green)).sky[3], named(paint(green)).sky[4]], ["#d0c060", "#90f0a0", "#80b0a0"])
var steps = [], last = null, where = ""; for (var i = 0; i <= 60; i++) { var t = Object.assign({}, red, { crystal: "#" + (0xb5 - i).toString(16) + "6a" + (0x72 + i).toString(16) }), now = paint(t); if (last) steps.push(far(now.slice(0, 27), last.slice(0, 27))); last = now }
is("a colour that is changed slowly changes the night slowly, never in a jump", Math.max.apply(null, steps) < 0.02, true)
is("every figure is one, between 0 and 1", [{}, red, green, { "void": "oops", crystal: 7, gold: null, aurora: "#fff" }].every(function(t) { return paint(t).length === 33 && paint(t).every(function(v) { return isFinite(v) && v >= 0 && v <= 1 }) }), true)
is("a broken colour counts as missing", full({ "void": "oops", crystal: 7, gold: "#ABCDEF" }), Object.assign({}, PLAIN, { gold: "#abcdef" }))
is("half way between two nights",       [blend([0, 1], [1, 0], 0.5), blend([0, 1], [1, 0], 0), blend([0, 1], [1, 0], 1)], [[0.5, 0.5], [0, 1], [1, 0]])
is("the same colours, written otherwise", [same({}, null), same({ gold: "#E2B96A" }, {}), same({ gold: "#ffffff" }, {})], [true, true, false])
is("five colours for the constellation", [swatches({ swatches: ["#111111", "#222222", "#333333", "#444444", "#555555", "#666666"] }), swatches({ accent: "#123456", tokens: { crystal: "#abcdef" } })], [["#111111", "#222222", "#333333", "#444444", "#555555"], ["#123456", "#abcdef", "#9d5bd2", "#6abfbf", "#f5ede4"]])
is("too few of them",                   swatches({ accent: "#123456", swatches: ["#111111"] }).length, 5)
var list = [{ name: "A" }, { name: "B" }, { name: "C" }]
is("an edited palette keeps its place",  place(list, { name: "B", x: 1 }, "B").map(function(p) { return p.name + (p.x || "") }), ["A", "B1", "C"])
is("a new name: renamed, not doubled",   place(list, { name: "Z" }, "B").map(function(p) { return p.name }), ["A", "Z", "C"])
is("a new palette stands at the end",    place(list, { name: "D" }, "").map(function(p) { return p.name }), ["A", "B", "C", "D"])
is("the name of another one is not taken away from it", [free("B", list, ""), free("B", list, "B"), free("B", list.concat([{ name: "B 2" }]), "A"), free("Q", list, "")], ["B 2", "B", "B 3", "Q"])
var tuned = [{}, red].map(function(t) { return named(paint(t)) })
is("words on a tuned night keep their colour, or very nearly", tuned.map(function(n) { return far(_rgb(legible(n.tones[2], n.sky[2])), _rgb(n.tones[2])) < 0.06 }), [true, true])
is("words too dark for their ground are lifted until they can be read, no further", [["#1f9d6a", "#4a55c8"], ["#000000", "#05071c"], ["#2d9d1f", "#b0402e"]].map(function(w) { var c = contrast(legible(w[0], w[1]), w[1]); return c >= 4.5 && c < 4.75 }), [true, true, true])
is("their colour can still be seen in them", (function(c) { return c[1] > c[0] && c[1] > c[2] })(_rgb(legible("#1f9d6a", "#1a1a52"))), true)
is("where not even white can be read at night: white", legible("#808080", "#f0f0f0"), "#ffffff")
var pale = { "void": "#fbf6ea", midnight: "#f3ead6", nebula: "#d9cdb4", astral: "#a08c6a", crystal: "#3a6ea8", starlight: "#4a4238", moonstone: "#241f18", gold: "#8a5a10", aurora: "#1f7a55", magenta: "#8a3a78" }
is("only a palette that is light all over makes a day", [{}, red, green, pale, { crystal: "#cfe6ff", astral: "#e0d0ff" }].map(function(t) { return isDay(named(paint(t))) }), [false, false, false, true, false])
is("by day words get darker until they can be read, no further", [["#f5ede4", "#f6efe2"], ["#808080", "#f0f0f0"], ["#ffe2a8", "#d8c8a8"]].map(function(w) { var h = legible(w[0], w[1], 4.5, true), c = contrast(h, w[1]); return c >= 4.5 && c < 5 && _bright(_rgb(h)) < _bright(_rgb(w[1])) }), [true, true, true])
is("words that can be read by day stay as they are", legible("#241f18", "#f3ead6", 4.5, true), "#241f18")
is("the words of a light palette can be read on its own sky", (function(n) { return [n.tones[2], n.warm].every(function(c) { return contrast(legible(c, n.sky[1], 4.5, isDay(n)), n.sky[1]) >= 4.5 }) })(named(paint(pale))), true)
var hops = [], back = 0; for (var j = 0; j < 1000; j++) { var hop = way((j + 1) / 1000) - way(j / 1000); hops.push(hop); if (hop < 0) back++ }
is("light on its way: from nothing to everywhere, always onwards, never in a jump", [way(-1), way(0), way(1), way(2), back, Math.max.apply(null, hops) < 0.0025], [0, 0, 1, 1, 0, true])
is("the year goes by: a season stays, then turns into the next, winter into blossom", [turnOfYear(0, 3, 600, 40), turnOfYear(600, 3, 600, 40), turnOfYear(620, 3, 600, 40), turnOfYear(640, 3, 600, 40), turnOfYear(1900, 3, 600, 40)], [[3, 0, 0], [3, 0, 0], [3, 0, 0.5], [0, 1, 0], [1, 2, 0.5]])
is("a clock that was set back stays in the first season", turnOfYear(-5000, 2, 600, 40), [2, 3, 0])
is("no list yet",                       place(null, { name: "D" }, "").length, 1)
// the lake at rest: the scene may slow down, never jump or run back
function sleepy(step) { var s = { at: 0, flow: 1, lost: 0 }, was = 0, big = 0, back = 0, seen = []
    for (var t = step; t <= 60000; t += step) { s = drift(s, t, t > 20000 && t <= 45000, 7000, 1400); var time = t - s.lost; big = Math.max(big, time - was); back = Math.min(back, time - was); was = time; if (t % 5000 === 0) seen.push(Math.round(time)) }
    return { big: big, back: back, seen: seen, end: s } }
is("a lake that falls asleep never runs faster than life, and never back", [sleepy(20).big <= 20.0001, sleepy(20).back >= 0], [true, true])
is("it stands from the end of the slowing until somebody touches it",      [sleepy(20).seen[5], sleepy(20).seen[8], sleepy(20).end.flow], [23500, 23500, 1])
is("few looks or many, the same moment",                                   sleepy(2500).seen.map(function(v, i) { return Math.abs(v - sleepy(20).seen[i]) < 30 }).indexOf(false), -1)
is("touched half way down: it picks up from there",                        (function() { var a = drift({ at: 0, flow: 1, lost: 0 }, 3500, true, 7000, 1400), b = drift(a, 3510, false, 7000, 1400); return [a.flow, b.flow > a.flow && b.flow < a.flow + 0.01] })(), [0.5, true])
is("a screen has its own picture, or the one for all of them", [wallpaperOf({ A: "/x.png" }, "b.png", "/d/", "A"), wallpaperOf({ A: "/x.png" }, "b.png", "/d/", "B"), wallpaperOf({ A: "we:12" }, "", "/d/", "A")], ["/x.png", "/d/b.png", "we:12"])
is("nothing chosen yet, or a screen that is new: the painted gate, never a black screen", [wallpaperOf({}, "", "/d/", "A"), wallpaperOf(null, undefined, "/d/", "A"), wallpaperOf({ A: "selene:open-lake" }, "", "/d/", "B")], ["selene:moon-gate", "selene:moon-gate", "selene:moon-gate"])
var gift = starters()
is("a new desktop has four more sets of colours", [gift.length, gift.map(function(p) { return p.name }).filter(function(n, i, l) { return l.indexOf(n) === i }).length], [4, 4])
is("each of them whole: a name, a mode, an accent, six colours, fifteen tokens", gift.every(function(p) { return p.name && p.mode === "theme" && _ok(p.accent) && p.swatches.length === 6 && p.swatches.every(_ok) && Object.keys(p.tokens).length === 15 && same(full(p.tokens), p.tokens) }), true)
is("and each has its night tuned by hand", gift.map(function(p) { return HAND.some(function(h) { return h.t.every(function(c, i) { return c === p.tokens[USED[i]] }) }) }), [true, true, true, true])
gift[0].name = "X"; gift[0].tokens.gold = "#000000"
is("a changed one does not change what others start with", [starters()[0].name === "X", starters()[0].tokens.gold === "#000000"], [false, false])
J
