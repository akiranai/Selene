.pragma library
// The arithmetic of Settings, Screens. A screen: {name, on, mode "WxH@R", x, y, scale, turn, mirror, modes}.

function res(mode) { return mode.split("@")[0] }
function rate(mode) { return mode.split("@")[1] || "" }
function modeOf(s) { return s.mode === "preferred" ? s.modes[0] || "1920x1080@60.00" : s.mode }
// the room it takes on the desktop
function size(s) {
    var p = res(modeOf(s)).split("x"), w = p[0] / s.scale, h = p[1] / s.scale
    return s.turn % 2 ? { w: h, h: w } : { w: w, h: h }
}
function placed(l) { return l.filter(function(s) { return s.on && !s.mirror }) }
function resolutions(s) {
    var out = []
    s.modes.forEach(function(m) { if (out.indexOf(res(m)) < 0) out.push(res(m)) })
    var area = function(r) { var p = r.split("x"); return p[0] * p[1] }
    out.sort(function(a, b) { return area(b) - area(a) })
    return out
}
function rates(s, r) {
    return s.modes.filter(function(m) { return res(m) === r }).map(rate).filter(function(x, i, a) { return a.indexOf(x) === i }).sort(function(a, b) { return b - a })
}
function best(s, r) { return r + "@" + rates(s, r)[0] }
// Hyprland only takes a scale that gives whole pixels
function scales(s) {
    var p = res(modeOf(s)).split("x")
    var fits = [1, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 1.75, 2, 2.5, 3].filter(function(k) {
        var w = p[0] / k, h = p[1] / k
        return h >= 700 && Math.abs(w - Math.round(w)) < 0.01 && Math.abs(h - Math.round(h)) < 0.01 })
    if (fits.indexOf(1) < 0) fits.unshift(1)
    if (!fits.some(function(k) { return Math.abs(k - s.scale) < 0.005 })) fits.push(s.scale)
    return fits.sort(function(a, b) { return a - b })
}
function overlap(a, b) { return a.x < b.x + b.w - 1 && b.x < a.x + a.w - 1 && a.y < b.y + b.h - 1 && b.y < a.y + a.h - 1 }
function box(s) { var z = size(s); return { x: s.x, y: s.y, w: z.w, h: z.h } }

// where a screen dropped at x, y comes to rest: against the nearest edge of another one, never over
// one, lined up with its corner or middle when close
function snap(l, name, x, y) {
    var me = l.find(function(s) { return s.name === name }), z = size(me)
    var others = placed(l).filter(function(s) { return s.name !== name }).map(box)
    if (!others.length) return { x: 0, y: 0 }
    var near = 120, bestD = Infinity, at = { x: Math.round(x), y: Math.round(y) }
    function line(v, spots) { spots.forEach(function(s) { if (Math.abs(s - v) < near) v = s }); return v }
    others.forEach(function(o) {
        var clampX = Math.max(o.x - z.w + 100, Math.min(o.x + o.w - 100, x)), clampY = Math.max(o.y - z.h + 100, Math.min(o.y + o.h - 100, y))
        var alongX = line(clampX, [o.x, o.x + o.w - z.w, o.x + (o.w - z.w) / 2]), alongY = line(clampY, [o.y, o.y + o.h - z.h, o.y + (o.h - z.h) / 2]);
        [{ x: o.x - z.w, y: alongY }, { x: o.x + o.w, y: alongY }, { x: alongX, y: o.y - z.h }, { x: alongX, y: o.y + o.h }].forEach(function(c) {
            var b = { x: c.x, y: c.y, w: z.w, h: z.h }, d = Math.abs(c.x - x) + Math.abs(c.y - y)
            if (d < bestD && !others.some(function(q) { return overlap(b, q) })) { bestD = d; at = { x: Math.round(c.x), y: Math.round(c.y) } }
        })
    })
    return at
}
// after a change of size: every screen put back against the others, the first one stays
function settle(l) {
    var out = l.map(function(s) { return Object.assign({}, s) }), done = []
    placed(out).forEach(function(s) {
        var clash = done.some(function(d) { return overlap(box(s), box(d)) })
        var touch = done.some(function(d) { var a = box(s), b = box(d); return overlap({ x: a.x - 3, y: a.y - 3, w: a.w + 6, h: a.h + 6 }, b) })
        if (done.length && (clash || !touch)) { var p = snap(done.concat([s]), s.name, s.x, s.y); s.x = p.x; s.y = p.y }
        done.push(s)
    })
    return out
}
function change(l, name, what) {
    var out = l.map(function(s) { return s.name === name ? Object.assign({}, s, what) : Object.assign({}, s) })
    // a copy needs its original
    out.forEach(function(s) { if (s.mirror && !placed(out).some(function(o) { return o.name === s.mirror })) s.mirror = "" })
    return settle(out)
}
// the drawing: how to fit the desktop into w x h
function fit(l, w, h) {
    var b = placed(l).map(box); if (!b.length) return { k: 0.05, x: 0, y: 0 }
    var x0 = Math.min.apply(null, b.map(function(r) { return r.x })), y0 = Math.min.apply(null, b.map(function(r) { return r.y }))
    var x1 = Math.max.apply(null, b.map(function(r) { return r.x + r.w })), y1 = Math.max.apply(null, b.map(function(r) { return r.y + r.h }))
    var k = Math.min(w / (x1 - x0), h / (y1 - y0)) * 0.86
    return { k: k, x: (w - (x1 - x0) * k) / 2 - x0 * k, y: (h - (y1 - y0) * k) / 2 - y0 * k }
}
function same(a, b) {
    var f = function(l) { return JSON.stringify(l.map(function(s) { return [s.name, s.on, s.on ? [s.mode, s.scale, s.turn, s.mirror, s.mirror ? 0 : [s.x, s.y]] : 0] })) }
    return f(a) === f(b)
}
