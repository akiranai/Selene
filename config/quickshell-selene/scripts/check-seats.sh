#!/usr/bin/env bash
# check-seats.sh - seats-logic.js: the names of 1 to 10 spaces lie on no seat, on no other name, not on the plate, not on the band.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh seats-logic.js <<'J'
var plate = 130
for (var n = 1; n <= 10; n++) {
    var w = widths(n, plate, 124), hits = []
    for (var i = 0; i < n; i++) [w[i], 60, 30].forEach(function(wi) {
        if (wi > w[i]) return
        var b = box(spot(i / n * 360, wi, plate), wi), x = Math.abs(b.x), y = Math.abs(b.y), nx = Math.max(0, x - b.w), ny = Math.max(0, y - b.h)
        if (Math.sqrt(nx * nx + ny * ny) < plate) hits.push("name " + i + " (" + wi + ") on the plate")
        if (Math.sqrt((x + b.w) * (x + b.w) + (y + b.h) * (y + b.h)) > edge + 1) hits.push("name " + i + " (" + wi + ") on the band")
        for (var k = 0; k < n; k++) {
            var s = seat(k / n * 360)
            if (meets(b, { x: s.x, y: s.y, w: half[0], h: half[1] })) hits.push("name " + i + " (" + wi + ") on seat " + k)
            if (k !== i) [w[k], 60, 30].forEach(function(wk) { if (wk <= w[k] && meets(b, box(spot(k / n * 360, wk, plate), wk))) hits.push("names " + i + " (" + wi + ") and " + k + " (" + wk + ")") })
        }
    })
    is(n + (n > 1 ? " spaces" : " space"), hits, [])
    is("  and room for a word", Math.min.apply(null, w) >= 70, true)
}
J
