.pragma library
// The spaces round the middle plate: where the name of each seat stands, so that it lies on no seat, on no other name,
// not on the plate and not on the band. Units of the disc, from its middle, y grows downwards. Tested by check-seats.sh.
var ring = 194, half = [23, 32], edge = 230      // the ring of the crystals, half a crystal's width and height, how far words may go
var line = 15, gap = [8, 2]                      // how high a line is, and what its dark ground adds on each side

function seat(deg) { var a = deg * Math.PI / 180, c = Math.cos(a); return { x: ring * Math.sin(a), y: -ring * c, upper: c > 0.01 } }

// where the name of the seat at `deg` (0 = top, clockwise) stands if it is w wide: under a crystal of the upper half, over one of the lower half, as near to its own as the plate allows
function spot(deg, w, plate) {
    var s = seat(deg), y = s.y + (s.upper ? 1 : -1) * (half[1] + 2 + line / 2 + gap[1]), h = line / 2 + gap[1]
    var near = Math.max(0, Math.abs(y) - h), far = Math.abs(y) + h, inner = plate + 3
    var least = (inner > near ? Math.sqrt(inner * inner - near * near) : -edge) + gap[0] + w / 2
    var most = Math.sqrt(Math.max(0, edge * edge - far * far)) - gap[0] - w / 2
    return { x: (s.x < -0.01 ? -1 : 1) * Math.max(least, Math.min(most, Math.abs(s.x))), y: y, fits: least <= most }
}
function meets(a, b) { return Math.abs(a.x - b.x) < a.w + b.w && Math.abs(a.y - b.y) < a.h + b.h }
function box(p, w) { return { x: p.x, y: p.y, w: w / 2 + gap[0], h: line / 2 + gap[1] } }

// how wide each of the n names may be (up to `most`): narrower until it is free of every crystal and of the names before it
function widths(n, plate, most) {
    var out = [], taken = []
    for (var i = 0; i < n; i++) {
        var w = most
        for (; w > 24; w -= 2) {
            var p = spot(i / n * 360, w, plate), b = box(p, w), free = p.fits
            for (var k = 0; free && k < n; k++) { var s = seat(k / n * 360); if (k !== i && meets(b, { x: s.x, y: s.y, w: half[0] + 2, h: half[1] + 1 })) free = false }
            for (k = 0; free && k < taken.length; k++) if (meets(b, taken[k])) free = false
            if (free) break
        }
        out.push(w); taken.push(box(spot(i / n * 360, w, plate), w))
    }
    return out
}
