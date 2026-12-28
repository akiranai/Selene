.pragma library
// Geometry for the capture tool (tests: scripts/check-capture.sh).
// A screen is {name, x, y, w, h, k}: place and size in desktop points, k = pixels per point.

// two corners in any order → a rectangle that stays on the screen
function rect(ax, ay, bx, by, w, h) {
    function c(v, m) { return Math.max(0, Math.min(m, v)) }
    var x0 = c(Math.min(ax, bx), w), y0 = c(Math.min(ay, by), h)
    return { x: x0, y: y0, w: c(Math.max(ax, bx), w) - x0, h: c(Math.max(ay, by), h) - y0 }
}
// under 5 points it was a click, not a drag
function isDrag(r) { return r.w >= 5 && r.h >= 5 }

// the front window at a point, as a rectangle on that screen (windows: front first, desktop points)
function windowAt(px, py, screen, windows) {
    for (var i = 0; i < windows.length; i++) {
        var w = windows[i]
        if (w.screen !== screen.name) continue
        var r = rect(w.x - screen.x, w.y - screen.y, w.x - screen.x + w.w, w.y - screen.y + w.h, screen.w, screen.h)
        if (px >= r.x && px < r.x + r.w && py >= r.y && py < r.y + r.h) return r
    }
    return null
}
// what a click takes: the window under the pointer, or the whole screen
function clickTarget(mode, px, py, screen, windows) {
    var all = { x: 0, y: 0, w: screen.w, h: screen.h }
    return mode === "monitor" ? all : (windowAt(px, py, screen, windows) || all)
}

// points → pixels of that screen's frozen picture, as ImageMagick wants it
function pixels(r, k) {
    var x = Math.round(r.x * k), y = Math.round(r.y * k)
    return { x: x, y: y, w: Math.max(1, Math.round((r.x + r.w) * k) - x), h: Math.max(1, Math.round((r.y + r.h) * k) - y) }
}
function geometry(r, k) { var p = pixels(r, k); return p.w + "x" + p.h + "+" + p.x + "+" + p.y }
// points on the whole desktop, for the recorder
function desktopRegion(r, screen) {
    return Math.round(r.w) + "x" + Math.round(r.h) + "+" + Math.round(screen.x + r.x) + "+" + Math.round(screen.y + r.y)
}

// only plain web addresses may be opened from a QR code
function link(text) { var t = String(text || "").trim(); return /^https?:\/\/[^\s"'<>\\]+$/i.test(t) ? t : "" }

// the name of a file, without its folder
function leaf(path) { return String(path || "").split("/").pop() }

// the two barbs of an arrow that ends in (x2, y2)
function arrowHead(x1, y1, x2, y2, size) {
    var a = Math.atan2(y2 - y1, x2 - x1)
    function p(d) { return { x: x2 - size * Math.cos(a + d), y: y2 - size * Math.sin(a + d) } }
    return [p(0.45), p(-0.45)]
}
