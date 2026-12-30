.pragma library
// The search used by the launcher, the settings and the glyph picker (tests: scripts/check-search.sh).
// Accents and case never matter; initials work ("vsc" finds Visual Studio Code) and so does a small typo.

function fold(s) { return String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/œ/g, "oe").replace(/æ/g, "ae").trim() }
function words(s) { return s.split(/[^a-z0-9\u0080-\uffff]+/).filter(function(w) { return w.length }) }

// edits between two short words; swapping two neighbours counts as one. Gives up above `max`.
function distance(a, b, max) {
    if (Math.abs(a.length - b.length) > max) return max + 1
    var pp = [], p = [], c
    for (var j = 0; j <= b.length; j++) p.push(j)
    for (var i = 1; i <= a.length; i++) {
        c = [i]; var best = i
        for (j = 1; j <= b.length; j++) {
            var v = Math.min(p[j] + 1, c[j - 1] + 1, p[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1))
            if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) v = Math.min(v, pp[j - 2] + 1)
            c.push(v); if (v < best) best = v
        }
        if (best > max) return max + 1
        pp = p; p = c
    }
    return p[b.length]
}

// 0 = no match, higher = better. `extras`: other texts that may match (keywords, description…).
function score(query, name, extras) {
    var q = fold(query), n = fold(name)
    if (!q) return 1
    if (n === q) return 100
    if (n.indexOf(q) === 0) return 90
    var w = words(n), i, plain = words(q).join(" ")
    if (plain && w.join(" ").indexOf(plain) === 0) return 89      // "24 hour" is "24-hour clock"
    for (i = 0; i < w.length; i++) if (w[i].indexOf(q) === 0) return 80
    var at = n.indexOf(q)
    if (at > 0 && q.length > 1) return 65
    if (q.length > 1 && w.length > 1 && w.map(function(x) { return x[0] }).join("").indexOf(q) === 0) return 60
    var x = (extras || []).map(fold)
    if (q.length > 1) for (i = 0; i < x.length; i++) if (words(x[i]).some(function(k) { return k.indexOf(q) === 0 })) return 50
    // several words, in any order, each found somewhere
    var qs = words(q)
    if (qs.length > 1) {
        var all = n + " " + x.join(" ")
        if (qs.every(function(k) { return all.indexOf(k) >= 0 })) return 45
    }
    // a typo: compared with the start of each word, so it also works while still typing
    var max = q.length >= 8 ? 2 : q.length >= 4 ? 1 : 0
    if (max) for (i = 0; i < w.length; i++) {
        if (distance(q, w[i], max) <= max) return 30
        for (var d = -1; d <= 1; d++)
            if (w[i].length > q.length + d && distance(q, w[i].slice(0, q.length + d), max) <= max) return 25
    }
    return 0
}

// items ranked by get(item) → [name, extras, boost]; ties go to the higher boost, then the name
function rank(query, items, get, limit) {
    var out = []
    for (var i = 0; i < items.length; i++) {
        var g = get(items[i]), s = score(query, g[0], g[1])
        if (s > 0) out.push({ it: items[i], i: i, s: s, b: g[2] || 0, n: fold(g[0]) })
    }
    out.sort(function(a, b) { return b.s - a.s || b.b - a.b || (a.n < b.n ? -1 : a.n > b.n ? 1 : a.i - b.i) })       // Qt's sort is not stable
    // a typo match is only a fallback: hide it when something matched for real
    if (out.length && out[0].s > 30) out = out.filter(function(o) { return o.s > 30 })
    return out.slice(0, limit || out.length).map(function(o) { return o.it })
}

// a dangerous choice runs only on the second press on that same choice; anything not plainly marked safe asks
function confirmStep(armed, key, sure) {
    if (sure === false) return { go: true, armed: "" }
    return armed !== "" && armed === key ? { go: true, armed: "" } : { go: false, armed: key }
}

// ── long lists whose words were folded beforehand (item.k = " word word …"): emoji and glyphs ──
// every word of the query must start one of the item's; the name's own words come first
function quick(query, items, limit) {
    var qs = words(fold(query)), out = []
    if (!qs.length) return items.slice(0, limit || items.length)
    for (var i = 0; i < items.length; i++) {
        var k = items[i].k, s = 0
        for (var j = 0; j < qs.length; j++) {
            var at = k.indexOf(" " + qs[j])
            if (at < 0) { s = -1; break }
            s += (at === 0 ? 4 : at < 24 ? 2 : 1) + ((k + " ").indexOf(" " + qs[j] + " ") >= 0 ? 3 : 0)
        }
        if (s > 0) out.push({ it: items[i], i: i, s: s })
    }
    out.sort(function(a, b) { return b.s - a.s || a.i - b.i })
    return out.slice(0, limit || out.length).map(function(o) { return o.it })
}
function toned(e, tone) { return tone > 0 && e.t ? e.t.replace(/\ud83c\udffb/g, "\ud83c" + String.fromCharCode(0xdffa + tone)) : e.g }

// newest first, once each, at most `max`; `key` tells two entries apart
function remember(list, item, max, key) {
    var id = key || function(x) { return x }
    return [item].concat((list || []).filter(function(x) { return id(x) !== id(item) })).slice(0, max)
}

// is this row of `cliphist list` a text? Then the clipboard is told so: wl-copy would guess, and take a certificate, a mail or
// subtitles for something no text field accepts. Pictures, and what begins with "<" (HTML, SVG), keep the guess
function isText(row) { return !/^\[\[ binary data |^\s*<|[\x00-\x08\x0e-\x1f\ufffd]/.test(row) }
