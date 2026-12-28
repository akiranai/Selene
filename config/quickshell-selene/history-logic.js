.pragma library
// The battery's last day (tests: scripts/check-history.sh). UPower keeps the record; this reads its answer.

// `busctl --json=short call … GetHistory suu charge 86400 200` → [{ t: seconds, v: 0-100, up: charging }], oldest first
function parse(text) {
    var rows = []
    try { rows = JSON.parse(text).data[0] } catch (e) { return [] }
    if (!Array.isArray(rows)) return []
    var out = rows.filter(function(r) { return r && r[0] > 0 && r[2] !== 0 && r[1] > 0 && r[1] <= 100 })      // state 0: a gap marker
        .map(function(r) { return { t: r[0], v: r[1], up: r[2] === 1 || r[2] === 4 } })
    out.sort(function(a, b) { return a.t - b.t })
    return out
}

// lines to draw in a w x h box covering `span` seconds up to `now`; a gap longer than `gap` (PC off) starts a new one
function lines(points, now, span, w, h, gap) {
    var out = [], cur = null, last = 0
    points.forEach(function(p) {
        if (p.t < now - span || p.t > now + 60) return
        if (!cur || p.t - last > gap) { cur = []; out.push(cur) }
        cur.push({ x: Math.round((1 - (now - p.t) / span) * w * 10) / 10, y: Math.round((1 - p.v / 100) * h * 10) / 10 })
        last = p.t
    })
    return out.filter(function(l) { return l.length > 1 })
}
