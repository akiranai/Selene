.pragma library
// Events, timers and sky events for the Almanac (tests: scripts/check-almanac.sh).
// Event: {id, date: "2026-12-30", time: "14:30" or "", title, category, repeat: ""|day|week|month|year,
//         remind: minutes before, -1 = never, late: a day on which it reminds when it starts}

function two(n) { return ("0" + n).slice(-2) }
function dayKey(d) { return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate()) }
// "2026-12-30" → noon of that day here (new Date("…") would read it as London time); null when it is no date. Where the clocks go forward
// at midnight (Egypt, Chile, the Azores …) one day a year has none, and asking for it gives the day before
function parseDay(s) {
    var m = /^(\d{4})-(\d\d?)-(\d\d?)/.exec(String(s || "")); if (!m) return null
    var d = new Date(+m[1], +m[2] - 1, +m[3], 12)
    return d.getMonth() === +m[2] - 1 ? d : null
}
function minutes(t) { var m = /^(\d\d?):(\d\d)$/.exec(t || ""); return m && +m[1] < 24 && +m[2] < 60 ? +m[1] * 60 + +m[2] : -1 }
// that minute of that day by the clock on the wall, also on the day the clocks change
function moment(day, min) { return new Date(day.getFullYear(), day.getMonth(), day.getDate(), 0, min).getTime() }

// does the event fall on that day? The 31st and 29 February move to the last day of short months
function occursOn(e, day) {
    var s = parseDay(e.date); if (!s) return false
    var a = Date.UTC(s.getFullYear(), s.getMonth(), s.getDate()) / 86400000, b = Date.UTC(day.getFullYear(), day.getMonth(), day.getDate()) / 86400000
    if (b < a) return false
    if (a === b) return true
    if (e.repeat === "day") return true
    if (e.repeat === "week") return (b - a) % 7 === 0
    var last = new Date(day.getFullYear(), day.getMonth() + 1, 0, 12).getDate(), fits = day.getDate() === Math.min(s.getDate(), last)
    if (e.repeat === "month") return fits
    if (e.repeat === "year") return fits && day.getMonth() === s.getMonth()
    return false
}
// by their time, those without one first; the same time: as they were written down (sort() alone mixes them). One that does not repeat is
// found by the words of its date: to turn all of them into days, for each of the 31 moons, was most of the work of a month
var _day = /^\d{4}-\d\d-\d\d$/
function eventsOn(events, day) {
    var key = dayKey(day)
    return events.filter(function(e) { return !e.repeat && _day.test(e.date) ? e.date === key : occursOn(e, day) })
                 .map(function(e, i) { return { e: e, i: i, at: minutes(e.time) } })
                 .sort(function(a, b) { return a.at - b.at || a.i - b.i }).map(function(x) { return x.e })
}

// "14:30 Dentist", "Dentist 14h30", "dinner at 7pm" → {time, title}
function parseEvent(text) {
    var t = String(text || "").trim(), time = ""
    var re = /(^|\s)(?:(?:at|à|@)\s*)?(?:(\d\d?)(?::(\d\d))?\s*(am|pm)|(\d\d?)(?::|h)(\d\d)|(\d\d?)\s*h)(?=\s|$)/i, m = re.exec(t)
    if (m) {
        var h = +(m[2] || m[5] || m[7]), mi = +(m[3] || m[6] || 0)
        if (m[4]) h = h % 12 + (/pm/i.test(m[4]) ? 12 : 0)
        if (h < 24 && mi < 60) { time = two(h) + ":" + two(mi); t = (t.slice(0, m.index) + " " + t.slice(m.index + m[0].length)).replace(/\s+/g, " ").trim() }
    }
    return { time: time, title: t }
}
// "25 tea", "1h30 bread", "90s", "7:30 wake up", "7 pm" → {ms, label} for a countdown or {at, label} for an alarm
function parseTimer(text, now) {
    var t = String(text || "").trim(), m
    if ((m = /^(\d\d?)(?::(\d\d))?\s*(am|pm)?(?:\s+(.*))?$/i.exec(t)) && (m[2] || m[3]) && +m[1] < 24 && +(m[2] || 0) < 60) {
        var d = new Date(now); d.setHours(m[3] ? m[1] % 12 + (/pm/i.test(m[3]) ? 12 : 0) : +m[1], +(m[2] || 0), 0, 0); if (d.getTime() <= now) d.setDate(d.getDate() + 1)
        return { at: d.getTime(), label: m[4] || "" }
    }
    if ((m = /^(\d+)\s*h(?:(?:ou)?rs?|eures?)?\s*(\d+)?\s*(?:m(?:in(?:ute)?s?|n)?)?(?:\s+(.*))?$/i.exec(t))) return ok((+m[1] * 60 + +(m[2] || 0)) * 60000, m[3])
    if ((m = /^(\d+)\s*(s(?:ec(?:onde?)?s?)?|m(?:in(?:ute)?s?|n)?)?(?:\s+(.*))?$/i.exec(t))) return ok(+m[1] * (/^s/i.test(m[2] || "") ? 1000 : 60000), m[3])
    return null
    function ok(ms, label) { return ms > 0 && ms <= 86400000 ? { ms: ms, label: label || "" } : null }
}
function clock(ms) {
    var s = Math.max(0, Math.ceil(ms / 1000)), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
    return (h ? h + ":" + two(m) : m) + ":" + two(s % 60)
}

// every reminder with its moment inside (from, to]; an event without a time counts from 9:00
function reminders(events, from, to) {
    var out = []
    if (to <= from) return out
    events.forEach(function(e) {
        var r = e.remind === undefined ? -1 : +e.remind; if (!(r >= 0)) return
        var m = minutes(e.time); if (m < 0) m = 540
        // the event may be days after its reminder
        var d = new Date(from), end = to + r * 60000 + 13 * 3600000; d.setHours(12, 0, 0, 0)       // from noon to noon
        for (var i = 0; i < 400 && d.getTime() <= end; i++) {
            if (occursOn(e, d)) {
                var at = moment(d, m), when = at - (e.late === dayKey(d) ? 0 : r) * 60000
                if (when > from && when <= to) out.push({ event: e, at: at, when: when })
            }
            d.setDate(d.getDate() + 1)
        }
    })
    return out.sort(function(a, b) { return a.when - b.when })
}
// What fell due at one look. One that repeats and has dates behind it (after sleep) gets one card: that of the next date, else of the
// last one, with the number of those missed
function gathered(due, now) {
    function gone(r) { return Math.round((r.at - now) / 60000) < 0 }
    return due.reduce(function(out, r) {
        var all = due.filter(function(x) { return x.event === r.event }), missed = all.filter(gone).length
        if (all.length < 2 || !missed) out.push(r)
        else if (r === (all.find(function(x) { return !gone(x) }) || all[all.length - 1])) out.push({ event: r.event, at: r.at, when: r.when, missed: missed })
        return out
    }, [])
}

// ── the files of the calendar and the notebook ──
// Each thing in them is known by its id. One written by hand without it, or with that of another, gets one: the same at every reading
function named(l, words) {
    var ids = {}
    l.forEach(function(x) { var i = String(x.id || String(x[words] || "").slice(0, 40)); while (!i || ids[i]) i += "'"; ids[i] = true; x.id = i })
    return l
}
// The file was changed from outside before all of ours was in it. base: as both knew it, ours: as it is here, theirs: as it lies there now. Both
// changes count: what one threw away and the other changed stays, and of a thing that got two wordings there are two, unless ours has all of theirs in it
function merge(base, ours, theirs) {
    function by(l) { var m = {}; l.forEach(function(x) { m[x.id] = x }); return m }
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
    function changed(was, x) { return !was || Object.keys(Object.assign({}, was, x)).some(function(k) { return !same(was[k], x[k]) }) }
    var b = by(base), o = by(ours), t = by(theirs), out = []
    theirs.forEach(function(x) {
        var was = b[x.id], m = o[x.id], r = Object.assign({}, x), two = false
        if (!m) { if (changed(was, x)) out.push(r); return }
        for (var k in Object.assign({}, was, m)) {
            if (was && same(was[k], m[k])) { if (!(k in x)) r[k] = undefined }
            else if (!same(m[k], x[k])) { r[k] = m[k]; if (typeof x[k] === "string" && !(was && was[k] === x[k]) && String(m[k]).indexOf(x[k]) < 0) two = true }
        }
        out.push(r); if (two) out.push(Object.assign({}, x, { id: x.id + "'" }))
    })
    ours.forEach(function(x, i) {
        if (t[x.id] || !changed(b[x.id], x)) return
        out.splice(i ? out.findIndex(function(y) { return y.id === ours[i - 1].id }) + 1 : 0, 0, x)          // where it stands here
    })
    return named(out)
}

// ── the moon ──
// Its true way from the sun, 0 new .. 0.5 full .. 1: Meeus, Astronomical Algorithms, ch. 47, the terms that count (good to a few minutes).
// Counting from new moon to new moon at an even pace is up to 14 hours wrong, so it names the wrong day. [D, M, M', F, degrees / 10000]
var _way = [[0, 0, 1, 0, 62888], [0, 1, 0, 0, -20997], [2, 0, -1, 0, 12740], [2, 0, 0, 0, 6583], [0, 0, 2, 0, 2136], [0, 0, 0, 2, -1143], [2, 0, -2, 0, 588], [2, -1, -1, 0, 571],
            [2, 0, 1, 0, 533], [2, -1, 0, 0, 458], [0, 1, -1, 0, -409], [1, 0, 0, 0, -347], [0, 1, 1, 0, -304], [0, 2, 0, 0, -200], [2, 0, 0, -2, 153], [0, 0, 1, 2, -125], [0, 0, 1, -2, 110],
            [4, 0, -1, 0, 107], [0, 0, 3, 0, 100], [4, 0, -2, 0, 85], [2, 1, -1, 0, -79], [2, 1, 0, 0, -68], [1, 0, -1, 0, -52], [1, 1, 0, 0, 50], [2, -1, 1, 0, 40], [2, 0, 2, 0, 40], [4, 0, 0, 0, 39], [2, 0, -3, 0, 37]]
function phaseAt(ms) {
    var T = (ms / 86400000 + 2440587.50081 - 2451545) / 36525, R = Math.PI / 180, e = 57
    var D = (297.8501921 + 445267.1114034 * T - 0.0018819 * T * T) * R, M = (357.5291092 + 35999.0502909 * T) * R, N = (134.9633964 + 477198.8675055 * T + 0.0087414 * T * T) * R, F = (93.272095 + 483202.0175233 * T - 0.0036539 * T * T) * R
    for (var i = 0; i < _way.length; i++) { var w = _way[i]; e += w[4] * Math.sin(w[0] * D + w[1] * M + w[2] * N + w[3] * F) }
    return (((D / R + e / 10000) / 360) % 1 + 1) % 1
}
// its n-th quarter since January 2000: 0 new, 1 first quarter, 2 full, 3 last quarter, and the moment
var _month = 29.530588861 * 86400000, _first = (2451550.09766 - 2440587.5) * 86400000
function moonFace(n) {
    var face = ((n % 4) + 4) % 4, ms = _first + _month * n / 4
    for (var i = 0; i < 6; i++) ms += (((face / 4 - phaseAt(ms)) % 1 + 1.5) % 1 - 0.5) * _month
    return { face: face, ms: ms }
}
// the number of the first one after that moment
function nextFace(ms) { var n = Math.floor((ms - _first) / _month * 4) - 1; while (moonFace(n).ms <= ms) n++; return n }
// the faces in a month (any day of it), by the day they fall on: {9: 0, 17: 1, …}
function facesIn(day) {
    var out = {}, end = new Date(day.getFullYear(), day.getMonth() + 1, 1).getTime()
    for (var n = nextFace(new Date(day.getFullYear(), day.getMonth(), 1).getTime() - 1); ; n++) { var f = moonFace(n); if (f.ms >= end) return out; out[new Date(f.ms).getDate()] = f.face }
}

// ── sky events ──
// Eclipses after Meeus, Astronomical Algorithms, ch. 54 (good to a few minutes)
function _eclipse(k) {
    var R = Math.PI / 180, T = k / 1236.85, solar = Math.abs(k - Math.round(k)) < 0.1
    var M = (2.5534 + 29.1053567 * k) * R, N = (201.5643 + 385.81693528 * k + 0.0107582 * T * T) * R
    var F = (160.7108 + 390.67050284 * k - 0.0016118 * T * T) * R, O = (124.7746 - 1.56375588 * k + 0.0020672 * T * T) * R
    if (Math.abs(Math.sin(F)) > 0.36) return null
    var s = Math.sin, c = Math.cos, E = 1 - 0.002516 * T, G = F - 0.02665 * R * s(O), A = (299.77 + 0.107408 * k) * R
    var jd = 2451550.09766 + 29.530588861 * k + 0.00015437 * T * T
        + (solar ? -0.4075 : -0.4065) * s(N) + (solar ? 0.1721 : 0.1727) * E * s(M) + 0.0161 * s(2 * N) - 0.0097 * s(2 * G) + 0.0073 * E * s(N - M)
        - 0.005 * E * s(N + M) - 0.0023 * s(N - 2 * G) + 0.0021 * E * s(2 * M) + 0.0012 * s(N + 2 * G) + 0.0006 * E * s(2 * N + M) - 0.0004 * s(3 * N)
        - 0.0003 * E * s(M + 2 * G) + 0.0003 * s(A) - 0.0002 * E * s(M - 2 * G) - 0.0002 * E * s(2 * N - M) - 0.0002 * s(O)
    var P = 0.207 * E * s(M) + 0.0024 * E * s(2 * M) - 0.0392 * s(N) + 0.0116 * s(2 * N) - 0.0073 * E * s(N + M) + 0.0067 * E * s(N - M) + 0.0118 * s(2 * G)
    var Q = 5.2207 - 0.0048 * E * c(M) + 0.002 * E * c(2 * M) - 0.3299 * c(N) - 0.006 * E * c(N + M) + 0.0041 * E * c(N - M)
    var g = Math.abs((P * c(G) + Q * s(G)) * (1 - 0.0048 * Math.abs(c(G)))), u = 0.0059 + 0.0046 * E * c(M) - 0.0182 * c(N) + 0.0004 * c(2 * N) - 0.0005 * c(M + N)
    var type = ""
    if (solar) type = g < 0.9972 ? (u < 0 ? "total" : u > 0.0047 || u > 0.00464 * Math.sqrt(1 - g * g) ? "annular" : "hybrid") : g < 1.5433 + u ? "partial" : ""
    else { var mag = (1.0128 - u - g) / 0.545; type = mag > 1 ? "total" : mag > 0 ? "partial" : "" }     // penumbral ones cannot really be seen
    return type ? { kind: solar ? "solar" : "lunar", type: type, ms: (jd - 2440587.5) * 86400000 - 70000 } : null
}
function eclipses(from, to) {
    var out = [], k = Math.floor((from / 86400000 + 2440587.5 - 2451550.1) / 29.530588861 * 2) / 2
    for (; ; k += 0.5) {
        var t = (2451550.1 + 29.530588861 * k - 2440587.5) * 86400000
        if (t > to + 86400000) return out
        var e = _eclipse(k); if (e && e.ms >= from && e.ms <= to) out.push(e)
    }
}
// yearly peaks: [key, month, day, meteors an hour under a perfect sky]
var showers = [["quadrantids", 1, 3, 110], ["lyrids", 4, 22, 18], ["eta-aquariids", 5, 6, 50], ["delta-aquariids", 7, 30, 25], ["perseids", 8, 12, 100],
               ["orionids", 10, 21, 20], ["leonids", 11, 17, 15], ["geminids", 12, 14, 150], ["ursids", 12, 22, 10]]
// showers peak at night: dated at 23:00 of the evening
function meteors(from, to) {
    var out = []
    for (var y = new Date(from).getFullYear(); y <= new Date(to).getFullYear(); y++)
        showers.forEach(function(s) { var t = new Date(y, s[1] - 1, s[2], 23).getTime(); if (t >= from && t <= to) out.push({ kind: "meteors", type: s[0], rate: s[3], ms: t }) })
    return out
}
function skyEvents(from, to) { return eclipses(from, to).concat(meteors(from, to)).sort(function(a, b) { return a.ms - b.ms }) }
