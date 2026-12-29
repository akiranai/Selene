// Lists of figures as matrices for a shader: four vec4 each, one per column. list: rows of figures, from: which figure of a row is the first of its vec4
function four(list, k, from) { var m = []; for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) { var p = list[4 * k + c]; m.push(p ? p[from + r] : 0) } return Qt.matrix4x4(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12], m[13], m[14], m[15]) }
function lay(art, name, list, from, n) { for (var k = 0; k < n; k++) art[name + k] = four(list, k, from) }
// where the pointer was so many seconds ago
function was(way, ago) { var p = way.pts, t = way.time - ago; if (!p.length) return { x: way.x, y: way.y }
    if (p[0].t <= t) return { x: way.x, y: way.y }
    for (var i = 1; i < p.length; i++) if (p[i].t <= t) { var a = p[i], b = p[i - 1], f = (t - a.t) / Math.max(b.t - a.t, 0.0001); return { x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f } }
    return p[p.length - 1] }
// at most one step in "each" seconds, and no time lost. The ticks come a little faster than the screen draws (every 6 ms where a picture takes 6.9), so a plain "too early, wait" would
// drop every second one. o.due: what is left over
function ready(o, dt, each) { o.due += dt; if (o.due < each * 0.8) return false; o.due = Math.max(0, Math.min(o.due - each, each)); return true }
function ease(a, b, x) { x = Math.max(0, Math.min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x) }
// is there a line between these two points of the path (p the newer one)? Where the pen was lifted, "how far" runs on by 1000 px more than they lie apart
function joined(p, q) { return p.s - q.s - Math.hypot(p.x - q.x, p.y - q.y) < 500 }
// one step of the pointer from ox, oy to "now". The newest point goes along until it is that many px (least) from the one before, or until the way turns: a quick to and fro keeps its corners
function put(pts, ox, oy, now, least) {
    var h = pts[0], b = pts[1], dx = now.x - ox, dy = now.y - oy, gone = b ? h.s - b.s : 0, hx = b ? h.x - b.x : 0, hy = b ? h.y - b.y : 0
    var turns = gone > 6 && hx * dx + hy * dy < 0.5 * Math.hypot(dx, dy) * Math.hypot(hx, hy)
    if (!b || !joined(h, b) || turns || gone > least) { pts.unshift(now); if (pts.length > 64) pts.length = 64 }
    else { h.x = now.x; h.y = now.y; h.t = now.t; h.s = now.s }
}
// the drawn line at so many px along it, the same sum as curve() in shaders/trail-path.glsl: where, which way it goes there, and whether it will still move
function on(pts, s) { var n = pts.length; if (n < 2) return null; var k = 0; while (k < n - 2 && pts[k + 1].s > s) k++
    var b = pts[k], c = pts[k + 1]; if (!joined(b, c)) return null
    var a = k > 0 && joined(pts[k - 1], b) ? pts[k - 1] : b, d = k + 2 < n && joined(c, pts[k + 2]) ? pts[k + 2] : c, f = Math.max(0, Math.min(1, (b.s - s) / Math.max(b.s - c.s, 0.0001))), f2 = f * f, f3 = f2 * f
    var len = function (p, q) { return Math.max(Math.hypot(p.x - q.x, p.y - q.y), 0.01) }, lb = len(b, c), la = len(a, b), lc = len(c, d), end = Math.hypot(c.x - d.x, c.y - d.y) > 0.02, on_ = a !== b
    var one = function (v) { var bc = (c[v] - b[v]) / lb, mb = on_ ? ((b[v] - a[v]) / la * lb + bc * la) / (la + lb) : bc, mc = end ? (bc * lc + (d[v] - c[v]) / lc * lb) / (lb + lc) : bc
        return [(2 * f3 - 3 * f2 + 1) * b[v] + (f3 - 2 * f2 + f) * lb * mb + (3 * f2 - 2 * f3) * c[v] + (f3 - f2) * lb * mc, (6 * f2 - 6 * f) * b[v] + (3 * f2 - 4 * f + 1) * lb * mb + (6 * f - 6 * f2) * c[v] + (3 * f2 - 2 * f) * lb * mc] }
    var x = one("x"), y = one("y"), l = Math.max(Math.hypot(x[1], y[1]), 0.001); return { x: x[0], y: y[0], dx: -x[1] / l, dy: -y[1] / l, moves: k < 2 } }
// How the arrow stands: the plugin dynamic-cursors may turn, lean or stretch it. Four figures that take a point of the upright arrow (px from its tip) to where it is seen, the same sums
// as in the plugin (ModeRotate, ModeTilt, ModeStretch: speed over 0.1 s, both curves "negative_quadratic"). o: what it remembers of the way, {} at first; set: length, full, tilt, stretch
function pose(o, mode, set, x, y, t) {
    if (o.x === undefined) { o.x = x; o.y = y; o.ex = 0; o.ey = 1; o.past = [] }
    var dx = x - o.x, dy = y - o.y, p = o.past; o.x = x; o.y = y; p.push([t, x, y]); while (p.length > 1 && p[1][0] <= t - 0.1) p.shift()
    if (mode === "rotate") {      // a stick that the tip pulls along
        var l = Math.max(1, set.length), n = Math.min(24, Math.ceil(3 * Math.hypot(dx, dy) / l))
        for (var i = 0; i < n; i++) { var ex = o.ex * l - dx / n, ey = o.ey * l - dy / n, d = Math.hypot(ex, ey) || 1; o.ex = ex / d; o.ey = ey / d }
        return [o.ey, o.ex, -o.ex, o.ey]
    }
    var vx = (x - p[0][1]) * 10, vy = (y - p[0][2]) * 10, much = function(v, most) { v = Math.min(1, Math.abs(v) / Math.max(1, most)); return 1 - (1 - v) * (1 - v) }
    if (mode === "tilt") { var a = much(vx, set.tilt) * set.full * Math.PI / 180 * (vx < 0 ? -1 : 1), c = Math.cos(a), s = Math.sin(a); return [c, -s, s, c] }
    if (mode === "stretch") { var v = Math.hypot(vx, vy) || 1, k = much(v, set.stretch), ux = vx / v, uy = vy / v, w = 1 - k / 2, m = 1.5 * k; return [w + m * ux * ux, m * ux * uy, m * ux * uy, w + m * uy * uy] }
    return [1, 0, 0, 1]
}
// it was put somewhere else, nobody moved it: it goes on standing as it did
function carry(o, x, y) { if (o.x === undefined) return; var dx = x - o.x, dy = y - o.y; o.x = x; o.y = y; o.past.forEach(function(p) { p[1] += dx; p[2] += dy }) }
