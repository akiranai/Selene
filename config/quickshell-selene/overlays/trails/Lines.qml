import "."
import QtQuick
import "../.."

// The two trails made of lines (Config.cursorTrailStyle), in one or two colours of one's own, painted on a canvas no larger than the line. braid: strands that weave behind the pointer and
// run into it when it rests, with smoke rising from them. comet: a line that hangs where it was drawn and fades with age, with dust in it.
Item {
    id: root
    property var way
    property real life: 1.1
    readonly property bool busy: engine.alive
    readonly property real curX: way ? way.tx : 0      // the back of the pointer: there it begins
    readonly property real curY: way ? way.ty : 0
    function step(dt) { if (!engine.alive) { if (way.rest > 0.1) return; engine.wake() } engine.step(dt * 1000) }
    Connections { target: root.way || null; function onWoke() { if (engine.alive) engine.lift() } }

    readonly property real k: Config.cursorTrailSize
    readonly property real stay: Config.cursorTrailStay
    readonly property color trailC: Tint.first
    readonly property bool comet: Effects.trailKind === "comet"      // an aged path; else the braid, chains that chase the pointer
    // optional gradient end ("" = solid): colour A at the cursor → colour B down the tail.
    // comet NEEDS a gradient to read (gold→cyan flow) — with no second colour
    // picked it borrows Theme.cyan as the tail.
    readonly property bool gradSet: Tint.two
    readonly property bool grad: gradSet || comet
    readonly property color trailC2: gradSet ? Tint.second : (comet ? Theme.cyan : trailC)
    // the other of the two is chosen mid-flight: drop whatever the last one left on the canvas
    onCometChanged: engine.reset(curX, curY)
    // blend THROUGH the hue wheel (shortest arc) so midpoints stay vivid — the rainbow feel
    function gradC(t) {
        if (!grad) return trailC
        var a = trailC, b = trailC2
        var ha = a.hsvHue, hb = b.hsvHue
        if (ha < 0) ha = hb < 0 ? 0 : hb            // achromatic end borrows the other's hue
        if (hb < 0) hb = ha
        if (hb - ha > 0.5) hb -= 1                  // wrap to the shortest arc
        else if (ha - hb > 0.5) hb += 1
        var h = ha + (hb - ha) * t
        return Qt.hsva((h % 1 + 1) % 1,
                       a.hsvSaturation + (b.hsvSaturation - a.hsvSaturation) * t,
                       a.hsvValue + (b.hsvValue - a.hsvValue) * t, 1)
    }

    // ── braid engine ─────────────────────────────────────────────────────
    // N chase-chains of P points each, plain JS arrays (no per-point QML objects).
    // Strand k's head chases the cursor with its own factor, every point chases its
    // predecessor — fluid motion from discrete poll samples. The weave is a render-time
    // normal offset, so the base chains stay smooth. The step clock runs ONLY while
    // alive; at rest the trail collapses into the cursor, fades, and the clock stops
    // (zero idle cost).
    QtObject {
        id: engine
        readonly property int strands: Config.cursorStrands
        readonly property int pts: 22
        property var chains: []            // [strand][point] = {x, y}
        property real phase: 0             // braid weave clock
        property real spd: 0               // smoothed cursor speed (px / tick)
        property real px: 0
        property real py: 0
        property bool alive: false
        // comet — aged path: samples fade IN PLACE (Sheet.ribbon)
        property real sparkAcc: 0          // distance accumulator for dust spawning
        property real hx: 0                // chased head — smooths raw poll samples so
        property real hy: 0                // ballistic flicks don't leave corners
        readonly property real life: 1100 * root.stay      // ms a sample lives
        onStrandsChanged: reset(root.curX, root.curY)

        function reset(x, y) {
            var cs = []
            for (var k = 0; k < strands; k++) {
                var c = []
                for (var i = 0; i < pts; i++) c.push({ x: x, y: y })
                cs.push(c)
            }
            chains = cs; px = x; py = y; spd = 0
            sparkAcc = 0
            root.sheets.forEach(function(s) { s.clear() })
        }
        function wake() { reset(root.curX, root.curY); alive = true }      // it only sleeps when nothing is left to see
        // the pointer was put somewhere else. The braid hangs on it and goes along; a drawn line stays where it is and fades, and the next one begins on the sheet that has been empty the longest
        function lift() {
            var x = root.curX, y = root.curY
            if (root.comet) { if (canvas.ribbon.length > 2) canvas = root.sheets[(root.sheets.indexOf(canvas) + 1) % root.sheets.length]; canvas.clear() }
            else chains.forEach(function(c) { c.forEach(function(p) { p.x += x - px; p.y += y - py }) })
            px = x; py = y; sparkAcc = 0
        }
        // dt in ms. All rates are tuned per legacy 16.67 ms tick; `n` converts them so
        // any clock rate (Config.animFps cap, vsync-driven) gives the SAME trail
        // length/feel — higher fps only adds in-between frames.
        function step(dt) {
            if (root.comet) { stepComet(dt); return }
            var n = dt / 16.667
            var tx = root.curX, ty = root.curY
            var inst = Math.hypot(tx - px, ty - py) * (16.667 / dt)   // px per 16.67 ms
            var aS = 1 - Math.pow(0.85, n)
            spd = spd * (1 - aS) + inst * aS
            px = tx; py = ty
            phase += (0.16 + Math.min(0.22, spd * 0.012)) * n   // braid spins a touch faster on fast moves
            var collapsed = true
            var g = 1 - Math.pow(0.45, n / root.stay)           // follower chase (0.55 / legacy tick)
            for (var k = 0; k < chains.length; k++) {
                var c = chains[k]
                var f = 1 - Math.pow(1 - (0.42 - k * 0.05), n)  // per-strand lag → they genuinely separate
                c[0].x += (tx - c[0].x) * f
                c[0].y += (ty - c[0].y) * f
                for (var i = 1; i < c.length; i++) {
                    c[i].x += (c[i-1].x - c[i].x) * g
                    c[i].y += (c[i-1].y - c[i].y) * g
                }
                if (Math.hypot(c[c.length-1].x - tx, c[c.length-1].y - ty) > 2) collapsed = false
            }
            // smoking gold off the lines — cadence + strength scale with the density knob
            // (probability per TIME, not per tick — 144 Hz must not spew more puffs)
            var idle = root.way.rest > 0.25
            var p = 0.06 + Config.cursorSmoke * 0.22
            if (!idle && Config.cursorSmoke > 0 && Math.random() < 1 - Math.pow(1 - p, n))
                root.puff()
            // retract & vanish: fade once the cursor rests, sleep once collapsed + faded
            canvas.master = idle ? Math.max(0, canvas.master - 0.045 * n / root.stay) : Math.min(1, canvas.master + 0.12 * n)
            if (idle && collapsed && canvas.master <= 0) { alive = false; return }
            canvas.sync()
        }
        // comet: samples are pushed as the cursor moves and expire by AGE — the trail hangs
        // where it was drawn and dissolves (no retraction), and spawns dust per distance
        function stepComet(dt) {
            var n = dt / 16.667
            var now = Date.now(), ribbon = canvas.ribbon
            var tx = root.curX, ty = root.curY
            // chased head: the ribbon records the follower, not the raw poll — fast
            // ballistic samples curve in instead of printing corners
            if (!ribbon.length) { hx = tx; hy = ty }
            var fh = 1 - Math.pow(0.32, n)
            hx += (tx - hx) * fh
            hy += (ty - hy) * fh
            var moved = 0
            if (!ribbon.length) ribbon.unshift({ x: hx, y: hy, t: now })
            else {
                var h = ribbon[0]
                moved = Math.hypot(hx - h.x, hy - h.y)
                if (moved >= 3 * Math.max(1, root.stay)) {          // as many samples however long they live
                    // subdivide long jumps (fast flicks land sparse samples — corners):
                    // extra vertices give the relaxation pass something to round
                    var steps = Math.min(6, Math.ceil(moved / (14 * Math.max(1, root.stay))))
                    for (var si = 1; si <= steps; si++)
                        ribbon.unshift({ x: h.x + (hx - h.x) * si / steps,
                                         y: h.y + (hy - h.y) * si / steps, t: now })
                    if (ribbon.length > 120) ribbon.length = 120
                } else moved = 0
            }
            var inst = Math.hypot(tx - px, ty - py) * (16.667 / dt)
            var aS = 1 - Math.pow(0.85, n)
            spd = spd * (1 - aS) + inst * aS
            px = tx; py = ty
            phase += (0.10 + Math.min(0.18, spd * 0.01)) * n     // strand flutter / twinkle clock
            root.sheets.forEach(function(s) { s.tend(now, n) })
            if (Config.cursorSmoke > 0 && moved > 0) {
                sparkAcc += moved
                var gap = 34 - Config.cursorSmoke * 20            // 14..34 px between sparks
                if (sparkAcc >= gap) { sparkAcc = 0; root.spark(hx, hy) }
            }
            canvas.master = Math.min(1, canvas.master + 0.12 * n) // age does the fading, not master
            if (root.way.rest > 0.25 && root.sheets.every(function(s) { return s.drained })) { root.sheets.forEach(function(s) { s.clear() }); alive = false; return }
            root.sheets.forEach(function(s) { s.sync() })
        }
    }
    // ── braid canvas ─────────────────────────────────────────────────────
    // Sized/positioned to the bounding box of the strand points each tick — never a
    // full-screen repaint. Dimensions quantised to 64 px so the buffer isn't
    // reallocated every frame.
    // Several, used in turn: the one the pointer draws on now (canvas), and what it had drawn before it was put somewhere else.
    property Sheet canvas: one
    readonly property var sheets: [one, two, three, four]
    Sheet { id: one }
    Sheet { id: two }
    Sheet { id: three }
    Sheet { id: four }
    component Sheet: Canvas {
        id: sheet
        property var ribbon: []            // [{x, y, t}] newest first
        property bool drained: true
        property real master: 0            // engine-driven master fade
        opacity: master
        visible: master > 0.01
        function clear() { ribbon = []; drained = true; master = 0 }
        function tend(now, n) {
            while (ribbon.length && now - ribbon[ribbon.length - 1].t > engine.life) ribbon.pop()
            drained = ribbon.length <= 1
            // relaxation: interior points ease toward their neighbours' midpoint each
            // tick, so any remaining kinks melt as the trail ages (the ribbon "flows").
            // Two passes — one wasn't enough to keep fast direction changes from
            // reading as corners
            var s = 1 - Math.pow(0.82, n)
            for (var rp = 0; rp < 2; rp++)
                for (var ri = 1; ri < ribbon.length - 1; ri++) {
                    var pv = ribbon[ri - 1], cu = ribbon[ri], nx = ribbon[ri + 1]
                    cu.x += ((pv.x + nx.x) / 2 - cu.x) * s
                    cu.y += ((pv.y + nx.y) / 2 - cu.y) * s
                }
        }
        onPaint: {
            var ctx = getContext("2d"); ctx.reset()
            if (root.comet) { paintComet(ctx); return }
            var cs = engine.chains
            if (!cs.length) return
            // per-point colours: head→tail gradient (or a flat pair when solid);
            // "core" is the same colour pulled toward white for the inner line
            var P = engine.pts, cols = [], cores = []
            for (var ci = 0; ci < P; ci++) {
                var t = root.gradC(ci / (P - 1))
                cols.push("rgb(" + Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255) + ")")
                cores.push("rgb(" + Math.round((t.r * 0.78 + 0.22) * 255) + "," + Math.round((t.g * 0.78 + 0.22) * 255) + "," + Math.round((t.b * 0.78 + 0.22) * 255) + ")")
            }
            ctx.lineCap = "round"; ctx.lineJoin = "round"
            var amp = root.k * Math.min(10, 2 + engine.spd * 0.18)             // weave widens with speed
            var thick = root.k * Math.min(2, 0.75 + 0.25 * Effects.cursorMag)  // braid fattens while shake-magnified
            for (var k = 0; k < cs.length; k++) {
                var c = cs[k]
                var kp = engine.phase + k * 2 * Math.PI / cs.length   // phase offset → strands cross
                var bp = []
                for (var i = 0; i < c.length; i++) {
                    var a = c[Math.max(0, i - 1)], b = c[Math.min(c.length - 1, i + 1)]
                    var dx = b.x - a.x, dy = b.y - a.y
                    var len = Math.hypot(dx, dy) || 1
                    // converge at the cursor (offset ~0 at the head) then weave down the tail
                    var off = Math.sin(kp + i * 0.55) * amp * Math.min(1, i / 3.5)
                    bp.push({ x: c[i].x - dy / len * off - sheet.x, y: c[i].y + dx / len * off - sheet.y })
                }
                // midpoint-quadratic pieces: each joint becomes a Bézier control point,
                // so fast ballistic strokes render as bends, not polygon corners
                var m = []
                for (var mi = 0; mi < bp.length - 1; mi++)
                    m.push({ x: (bp[mi].x + bp[mi + 1].x) / 2, y: (bp[mi].y + bp[mi + 1].y) / 2 })
                for (var pass = 0; pass < 2; pass++) {                // 0 = wide glow, 1 = core line
                    for (var j = 0; j < bp.length; j++) {
                        var fade = 1 - j / bp.length                  // 100% at the cursor → 0 at the tail
                        ctx.strokeStyle = pass === 0 ? cols[j] : cores[j]
                        ctx.beginPath()
                        if (j === 0) {                                // head stub — stays on the anchor
                            ctx.moveTo(bp[0].x, bp[0].y); ctx.lineTo(m[0].x, m[0].y)
                        } else if (j === bp.length - 1) {             // tail end
                            ctx.moveTo(m[j - 1].x, m[j - 1].y); ctx.lineTo(bp[j].x, bp[j].y)
                        } else {                                      // curve THROUGH joint j
                            ctx.moveTo(m[j - 1].x, m[j - 1].y)
                            ctx.quadraticCurveTo(bp[j].x, bp[j].y, m[j].x, m[j].y)
                        }
                        ctx.globalAlpha = pass === 0 ? fade * 0.42 : fade
                        ctx.lineWidth = (pass === 0 ? 3.2 : 1) * (2.6 - 1.8 * j / bp.length) * thick
                        ctx.stroke()
                    }
                }
            }
        }
        // comet paint — flowing filaments over an aged path: converge at the cursor,
        // fan and flutter apart with age, colour flows head→tail (gradC over AGE),
        // all on a soft wide luminous wash. Same midpoint-quadratic stroking as the braid.
        function paintComet(ctx) {
            var rb = ribbon
            if (rb.length < 2) return
            var now = Date.now()
            ctx.lineCap = "round"; ctx.lineJoin = "round"
            // additive blending — overlapping strands/dust ACCUMULATE light and bloom
            // toward white where dense (the game look); alphas below are tuned for it
            ctx.globalCompositeOperation = "lighter"
            // local points + normals + per-point age colours (shared by all strands).
            // Colour is remapped `age*2.6` — the video is gold only in the first ~quarter,
            // then a long cyan body; brightness holds and drops late ((1-age)^1.25)
            var P = [], cols = [], cores = [], fades = []
            for (var i = 0; i < rb.length; i++) {
                var a = rb[Math.max(0, i - 1)], b = rb[Math.min(rb.length - 1, i + 1)]
                var dx = b.x - a.x, dy = b.y - a.y
                var len = Math.hypot(dx, dy) || 1
                var age = Math.min(1, (now - rb[i].t) / engine.life)
                P.push({ x: rb[i].x - sheet.x, y: rb[i].y - sheet.y, nx: -dy / len, ny: dx / len, age: age })
                var t = root.gradC(Math.min(1, age * 2.6))
                cols.push("rgb(" + Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255) + ")")
                cores.push("rgb(" + Math.round((t.r * 0.7 + 0.3) * 255) + "," + Math.round((t.g * 0.7 + 0.3) * 255) + "," + Math.round((t.b * 0.7 + 0.3) * 255) + ")")
                fades.push(Math.pow(1 - age, 1.25))
            }
            // video shows ~6 laminar filaments of mixed weight — 2 more than the braid knob,
            // with a deterministic per-strand brightness/width mix (crisp 1px lines beside
            // broad soft bands)
            var S = Math.max(2, engine.strands) + 2
            var mixT = [1, 0.55, 1.25, 0.7, 1.05, 0.6]
            // pass -1: a demoted central wash, then per-strand glow + core passes
            for (var k = -1; k < S; k++) {
                var spread = k - (S - 1) / 2
                var mix = k < 0 ? 1 : mixT[k % mixT.length]
                var bp = []
                for (i = 0; i < P.length; i++) {
                    var off = k < 0 ? 0
                            : root.k * (spread * (2 + P[i].age * 20)                                       // wide fan with age
                              + Math.sin(engine.phase * 0.45 + i * 0.22 + k * 2.1) * (0.6 + P[i].age * 3))  // calm streamline sway
                    bp.push({ x: P[i].x + P[i].nx * off, y: P[i].y + P[i].ny * off })
                }
                var m = []
                for (var mi = 0; mi < bp.length - 1; mi++)
                    m.push({ x: (bp[mi].x + bp[mi + 1].x) / 2, y: (bp[mi].y + bp[mi + 1].y) / 2 })
                for (var pass = (k < 0 ? 2 : 0); pass < (k < 0 ? 3 : 2); pass++) {   // wash draws only its own pass
                    for (var j = 0; j < bp.length; j++) {
                        ctx.strokeStyle = pass === 1 ? cores[j] : cols[j]
                        ctx.beginPath()
                        if (j === 0) { ctx.moveTo(bp[0].x, bp[0].y); ctx.lineTo(m[0].x, m[0].y) }
                        else if (j === bp.length - 1) { ctx.moveTo(m[j - 1].x, m[j - 1].y); ctx.lineTo(bp[j].x, bp[j].y) }
                        else { ctx.moveTo(m[j - 1].x, m[j - 1].y); ctx.quadraticCurveTo(bp[j].x, bp[j].y, m[j].x, m[j].y) }
                        ctx.globalAlpha = pass === 2 ? fades[j] * 0.05          // wash
                                        : pass === 0 ? fades[j] * 0.22 * mix    // per-strand soft band
                                        : fades[j] * 0.7 * mix                  // strand core
                        ctx.lineWidth = root.k * (pass === 2 ? 16 * (1 - P[j].age * 0.4)
                                      : pass === 0 ? 4.2 * mix * (1 - P[j].age * 0.5)
                                      : 1.1 * mix * (1 - P[j].age * 0.55))
                        ctx.stroke()
                    }
                }
            }
            // star bed — the video's carpet of micro-glints INSIDE the streak: 2 soft
            // dots per sample, scattered across the fan width. Positions hash off the
            // sample's timestamp (stable per point — dots ride the trail, no re-roll
            // jitter); alpha twinkles on the phase clock. Each dot is one shared white
            // radial gradient scaled per size — a soft glowpoint, not a hard pixel;
            // with additive blending they melt into the strands.
            var dotG = ctx.createRadialGradient(0, 0, 0, 0, 0, 1)
            dotG.addColorStop(0,   "rgba(255,255,255,0.9)")
            dotG.addColorStop(0.4, "rgba(255,255,255,0.35)")
            dotG.addColorStop(1,   "rgba(255,255,255,0)")
            for (i = 0; i < P.length; i++) {
                var pt = P[i]
                for (var d = 0; d < 2; d++) {
                    var h1 = Math.sin(rb[i].t * 12.9898 + d * 78.233) * 43758.5453; h1 -= Math.floor(h1)
                    var h2 = Math.sin(rb[i].t * 39.3468 + d * 11.135) * 24634.6345; h2 -= Math.floor(h2)
                    var bo = root.k * (h1 - 0.5) * 2 * (3 + pt.age * 18)           // spread across the fan
                    var tw = 0.25 + 0.75 * Math.abs(Math.sin(engine.phase * 1.3 + h2 * 6.283))
                    var dr = root.k * (1.1 + h2 * 2.1)
                    ctx.save()
                    ctx.translate(pt.x + pt.nx * bo, pt.y + pt.ny * bo)
                    ctx.scale(dr, dr)
                    ctx.globalAlpha = fades[i] * tw * 0.55
                    ctx.fillStyle = dotG
                    ctx.beginPath(); ctx.arc(0, 0, 1, 0, 2 * Math.PI); ctx.fill()
                    ctx.restore()
                }
            }
            // head bloom — the video's hot golden knot: a soft halo with a whiter core
            // sitting where the strands converge, right behind the cursor
            var hp = P[0], hc = root.gradC(0)
            var hr = Math.round((hc.r * 0.55 + 0.45) * 255) + "," + Math.round((hc.g * 0.55 + 0.45) * 255) + "," + Math.round((hc.b * 0.55 + 0.45) * 255)
            var hb = Math.round(hc.r * 255) + "," + Math.round(hc.g * 255) + "," + Math.round(hc.b * 255)
            var knot = 16 * root.k, rad = ctx.createRadialGradient(hp.x, hp.y, 0, hp.x, hp.y, knot)
            rad.addColorStop(0,    "rgba(" + hr + ",0.75)")
            rad.addColorStop(0.35, "rgba(" + hb + ",0.35)")
            rad.addColorStop(1,    "rgba(" + hb + ",0)")
            ctx.globalAlpha = fades[0] * 0.75
            ctx.fillStyle = rad
            ctx.beginPath(); ctx.arc(hp.x, hp.y, knot, 0, 2 * Math.PI); ctx.fill()
        }
        function sync() {
            var minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9
            if (root.comet) {
                var rb = ribbon
                for (var ri = 0; ri < rb.length; ri++) {
                    var q = rb[ri]
                    if (q.x < minX) minX = q.x; if (q.x > maxX) maxX = q.x
                    if (q.y < minY) minY = q.y; if (q.y > maxY) maxY = q.y
                }
            } else {
                var cs = engine.chains
                for (var k = 0; k < cs.length; k++)
                    for (var i = 0; i < cs[k].length; i++) {
                        var p = cs[k][i]
                        if (p.x < minX) minX = p.x; if (p.x > maxX) maxX = p.x
                        if (p.y < minY) minY = p.y; if (p.y > maxY) maxY = p.y
                    }
            }
            if (minX > maxX) return
            var pad = Math.ceil((root.comet ? 72 : 40) * Math.max(1, root.k))      // its fan reaches ~59px off the path at full age
            x = minX - pad; y = minY - pad
            width  = Math.ceil((maxX - minX + pad * 2) / 64) * 64
            height = Math.ceil((maxY - minY + pad * 2) / 64) * 64
            requestPaint()
        }
    }

    // ── smoking gold ─────────────────────────────────────────────────────
    // Pooled vapour puffs released from the mid/tail of a random strand: a whiter
    // core inside the trail tint, rising and billowing as they dissipate.
    function puff() {
        var cs = engine.chains
        if (!cs.length) return
        var c = cs[Math.floor(Math.random() * cs.length)]
        var i = Math.floor(c.length * (0.3 + Math.random() * 0.6))
        var p = pool.itemAt(idx)
        if (p) p.fire(c[i].x, c[i].y, i / (c.length - 1))   // t = where on the line it rises
        idx = (idx + 1) % pool.count
    }
    property int idx: 0
    Repeater {
        id: pool
        model: 24
        delegate: Item {
            id: pp
            width: 58; height: 58
            opacity: 0
            transformOrigin: Item.Center
            property real peak: 0.2
            property color tint: root.trailC      // colour of the strand spot it rose from
            Canvas {
                id: puffCanvas
                anchors.fill: parent
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var c = width / 2, t = pp.tint
                    var rgb  = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
                    var core = Math.round((t.r * 0.55 + 0.45) * 255) + "," + Math.round((t.g * 0.55 + 0.45) * 255) + "," + Math.round((t.b * 0.55 + 0.45) * 255)
                    var g = ctx.createRadialGradient(c, c, 0, c, c, c)
                    g.addColorStop(0,    "rgba(" + core + ",0.9)")
                    g.addColorStop(0.35, "rgba(" + rgb + ",0.45)")
                    g.addColorStop(1,    "rgba(" + rgb + ",0)")
                    ctx.fillStyle = g
                    ctx.beginPath(); ctx.arc(c, c, c, 0, 2 * Math.PI); ctx.fill()
                }
                Component.onCompleted: requestPaint()
                Connections { target: pp; function onTintChanged() { puffCanvas.requestPaint() } }
            }

            function fire(px, py, gt) {
                tint = root.gradC(gt)
                peak = (0.14 + Math.random() * 0.10) * (0.4 + Config.cursorSmoke * 0.6)
                anim.f = root.k * (0.5 + Math.random() * 0.5)        // random size
                anim.dx = (Math.random() * 24 - 12)                  // sideways wobble
                anim.dy = -(30 + Math.random() * 26)                 // rise
                anim.baseX = px - width / 2; anim.baseY = py - height / 2
                x = anim.baseX; y = anim.baseY
                anim.restart()
            }

            ParallelAnimation {
                id: anim
                property real f: 1
                property real dx: 0
                property real dy: -40
                property real baseX: 0
                property real baseY: 0
                // billow: expand outward as it dissipates
                NumberAnimation { target: pp; property: "scale"; from: 0.4 * anim.f; to: 1.6 * anim.f; duration: 1100; easing.type: Easing.OutQuad }
                NumberAnimation { target: pp; property: "x"; from: anim.baseX; to: anim.baseX + anim.dx; duration: 1100; easing.type: Easing.OutQuad }
                NumberAnimation { target: pp; property: "y"; from: anim.baseY; to: anim.baseY + anim.dy; duration: 1100; easing.type: Easing.OutQuad }
                SequentialAnimation {
                    NumberAnimation { target: pp; property: "opacity"; from: 0; to: pp.peak; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { target: pp; property: "opacity"; to: 0; duration: 920; easing.type: Easing.InCubic }
                }
            }
        }
    }

    // ── comet dust ───────────────────────────────────────────────────────
    // Pooled star sparkles scattered along the comet path (video: shimmering dust
    // hanging in the trail). Tinted at a random point along the gradient so the
    // dust glitters both gold and cyan; twinkles once mid-life, drifts a touch.
    function spark(px, py) {
        var s = sparkPool.itemAt(sIdx)
        if (s) s.fire(px + (Math.random() * 18 - 9), py + (Math.random() * 18 - 9))
        sIdx = (sIdx + 1) % sparkPool.count
    }
    property int sIdx: 0
    Repeater {
        id: sparkPool
        model: 32
        delegate: Item {
            id: sp
            width: 18; height: 18
            opacity: 0
            transformOrigin: Item.Center
            property color tint: root.trailC
            property bool hero: false          // big stars get the 4-spike glint; motes stay round
            Canvas {
                id: starCanvas
                anchors.fill: parent
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var c = width / 2, t = sp.tint
                    var rgb  = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
                    var core = Math.round((t.r * 0.4 + 0.6) * 255) + "," + Math.round((t.g * 0.4 + 0.6) * 255) + "," + Math.round((t.b * 0.4 + 0.6) * 255)
                    var g = ctx.createRadialGradient(c, c, 0, c, c, c * 0.55)
                    g.addColorStop(0,   "rgba(" + core + ",0.95)")
                    g.addColorStop(0.5, "rgba(" + rgb + ",0.5)")
                    g.addColorStop(1,   "rgba(" + rgb + ",0)")
                    ctx.fillStyle = g
                    ctx.beginPath(); ctx.arc(c, c, c * 0.55, 0, 2 * Math.PI); ctx.fill()
                    if (sp.hero) {             // 4 thin spikes — the star glint
                        ctx.strokeStyle = "rgba(" + core + ",0.8)"
                        ctx.lineWidth = 1
                        ctx.beginPath(); ctx.moveTo(c, 0); ctx.lineTo(c, height); ctx.stroke()
                        ctx.beginPath(); ctx.moveTo(0, c); ctx.lineTo(width, c); ctx.stroke()
                    }
                }
                Component.onCompleted: requestPaint()
                Connections { target: sp
                              function onTintChanged() { starCanvas.requestPaint() }
                              function onHeroChanged() { starCanvas.requestPaint() } }
            }
            function fire(px, py) {
                // remapped tint — dust glitters gold only near the head zone of the gradient,
                // white/cyan down the tail (like the video)
                tint = root.gradC(Math.min(1, Math.random() * 2.6))
                sAnim.baseX = px - width / 2; sAnim.baseY = py - height / 2
                sAnim.dx = Math.random() * 20 - 10
                sAnim.dy = -(4 + Math.random() * 14)
                sAnim.dur = 700 + Math.random() * 900
                sAnim.f = 0.45 + Math.random() * 1.05     // size variety: dust motes → hero stars
                hero = sAnim.f > 0.95; sAnim.f *= root.k
                sAnim.peak = (0.30 + Math.random() * 0.50) * (0.4 + Config.cursorSmoke * 0.6)
                x = sAnim.baseX; y = sAnim.baseY
                sAnim.restart()
            }
            ParallelAnimation {
                id: sAnim
                property real dx: 0
                property real dy: -8
                property real dur: 1000
                property real peak: 0.6
                property real f: 1
                property real baseX: 0
                property real baseY: 0
                NumberAnimation { target: sp; property: "scale"; from: 0.4 * sAnim.f; to: 1.1 * sAnim.f; duration: sAnim.dur; easing.type: Easing.OutQuad }
                NumberAnimation { target: sp; property: "x"; from: sAnim.baseX; to: sAnim.baseX + sAnim.dx; duration: sAnim.dur; easing.type: Easing.OutQuad }
                NumberAnimation { target: sp; property: "y"; from: sAnim.baseY; to: sAnim.baseY + sAnim.dy; duration: sAnim.dur; easing.type: Easing.OutQuad }
                // twinkle: rise, dip, re-flash, die
                SequentialAnimation {
                    NumberAnimation { target: sp; property: "opacity"; from: 0; to: sAnim.peak; duration: 120; easing.type: Easing.OutCubic }
                    NumberAnimation { target: sp; property: "opacity"; to: sAnim.peak * 0.35; duration: sAnim.dur * 0.3 }
                    NumberAnimation { target: sp; property: "opacity"; to: sAnim.peak * 0.85; duration: sAnim.dur * 0.2 }
                    NumberAnimation { target: sp; property: "opacity"; to: 0; duration: sAnim.dur * 0.5 - 120; easing.type: Easing.InCubic }
                }
            }
        }
    }
}
