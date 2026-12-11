import "."
import Quickshell
import Quickshell.Wayland
import QtQuick

// Cursor effects (§5.3) — two styles (Config.cursorTrailStyle): "braid", a woven
// braid of gold strands that retracts into the pointer at rest, with "smoking gold"
// rising off the lines; and "comet" (Genshin video look), aged-path ribbons that fan
// apart and fade in place, colour flowing head→tail, with twinkling dust sparkles.
// Both share the pose model, the shake-to-grow spark burst, and the paint plumbing.
// Per-monitor, click-through (empty input mask). Position comes from Effects'
// shared cursor poll (rate follows Config.animFps), smoothed by chase-followers
// so the braid stays fluid. Strand/smoke tint is Config.cursorTrailColor. Disabled in games.
// `screen` is set by shell.qml (like the Bar); offsets come from screen.x/y.
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "selene:cursortrail"
    exclusiveZone: -1                      // cover the full screen (ignore the bar's zone)
    mask: Region {}                        // empty → fully click-through
    // Two modes. Normal (per-screen, always mapped): draws the trail over the desktop,
    // but Hyprland stacks these startup-mapped surfaces at the BOTTOM of the Overlay
    // layer forever — remaps/`order` rules don't move them, so a menu covers the trail.
    // Modal (single window, NO screen binding, maps 70ms after a modal opens): like
    // CarouselNav, a fresh nil-output surface lands on the focused monitor ABOVE the
    // just-opened menu — the trail rides on top while the user tunes it in Settings.
    property bool modalMode: false
    visible: modalMode ? modalShow
                       : (!Effects.gamesActive && Config.animations && (Config.cursorTrail || Config.cursorShake))
    property bool modalShow: false
    property Timer modalMapTimer: Timer { interval: 70; onTriggered: root.modalShow = true }
    Connections {
        target: ModalState
        enabled: root.modalMode
        function onActiveChanged() {
            root.modalShow = false                     // unmap (or stay hidden) …
            if (ModalState.active !== "") root.modalMapTimer.restart()   // … then map on top
            else root.modalMapTimer.stop()
        }
    }
    Component.onCompleted: Effects.trailWanted = true


    readonly property real sx: screen ? screen.x : 0
    readonly property real sy: screen ? screen.y : 0
    // guarded parse — the settings hex field could hold garbage mid-edit
    readonly property color trailC: /^#[0-9a-fA-F]{6}$/.test(Config.cursorTrailColor || "") ? Config.cursorTrailColor : Theme.gold
    // styles: braid (chase-chains) · comet/stars/ink/bolt (aged-path ribbon) · petals (pure particles)
    readonly property string style: Config.cursorTrailStyle || "braid"
    readonly property bool comet: style === "comet"
    readonly property bool ribbonStyle: style === "comet" || style === "stars" || style === "ink" || style === "bolt"
    // optional gradient end ("" = solid): colour A at the cursor → colour B down the tail.
    // comet/stars/bolt NEED a gradient to read (gold→cyan flow) — with no second colour
    // picked they borrow Theme.cyan as the tail.
    readonly property bool gradSet: /^#[0-9a-fA-F]{6}$/.test(Config.cursorTrailColor2 || "")
    readonly property bool wantsGrad: comet || style === "stars" || style === "bolt"
    readonly property bool grad: gradSet || wantsGrad
    readonly property color trailC2: gradSet ? Config.cursorTrailColor2 : (wantsGrad ? Theme.cyan : trailC)
    // style switch mid-flight: drop whatever the old style left on the canvas
    onStyleChanged: { engine.reset(curX, curY); canvas.master = 0; canvas.requestPaint() }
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

    // raw cursor in local coords, fed by the shared poll
    property real curX: -1
    property real curY: -1
    property bool onScreen: false
    property double lastMoveMs: 0
    Connections {
        target: Effects
        function onCxChanged() { root.track() }
        function onCyChanged() { root.track() }
        function onCursorShakeBurst() {
            if (root.onScreen && root.visible) { dust.x = root.curX; dust.y = root.curY; dust.burst() }
        }
    }
    // pose model — mirrors the dynamic-cursors plugin so the braid hangs off the
    // arrow's BACK wherever it points. rotate: the sprite trails the motion like a
    // dragged stick, so the back is opposite the motion direction (angle persists
    // at rest, like the plugin's). tilt: the rest offset rotated by the approximate
    // tilt angle. stretch/none: the static rest offset. Everything scales with the
    // plugin's shake magnification (Effects.cursorMag).
    property real mAng: Math.atan2(16, 5)   // hotspot→back direction; rest pose = down-right
    property real vxS: 0                     // smoothed horizontal speed (px/s)
    property real rawX: -1
    property real rawY: -1
    property double _lastSampleMs: 0
    function track() {
        var lx = Effects.cx - sx, ly = Effects.cy - sy
        if (lx < 0 || ly < 0 || lx > width || ly > height) { onScreen = false; return }   // cursor on another monitor
        // sample dt: the poll rate follows Config.animFps now, so measure it
        // (rates below are tuned per legacy 50 ms sample; ns converts them)
        var nowMs = Date.now()
        var sdt = Math.min(100, Math.max(5, _lastSampleMs > 0 ? nowMs - _lastSampleMs : 50))
        _lastSampleMs = nowMs
        var ns = sdt / 50.0
        if (rawX >= 0 && onScreen) {                      // raw deltas drive the pose model
            var dx = lx - rawX, dy = ly - rawY
            var d2 = dx*dx + dy*dy
            if (d2 >= 1) {
                if (Config.cursorDynMode === "rotate") {
                    var diff = Math.atan2(-dy, -dx) - mAng
                    while (diff >  Math.PI) diff -= 2 * Math.PI
                    while (diff < -Math.PI) diff += 2 * Math.PI
                    var f50 = Math.min(1, 0.22 + Math.sqrt(d2) * (50 / sdt) * 0.004)   // faster move = quicker swing
                    mAng += diff * (1 - Math.pow(1 - f50, ns))
                }
                var aV = 1 - Math.pow(0.7, ns)
                vxS = vxS * (1 - aV) + (dx * 1000 / sdt) * aV   // px/s
            } else vxS *= Math.pow(0.7, ns)
        }
        rawX = lx; rawY = ly
        var mag = Math.max(1, Effects.cursorMag)
        if (Config.cursorDynMode === "rotate") {
            // anchor distance follows the plugin's stick length so the trail hangs
            // off the same point the rotated sprite pivots around
            var stick = Math.max(10, Config.cursorRotateLength || 20) * 0.8
            lx += Math.cos(mAng) * stick * mag; ly += Math.sin(mAng) * stick * mag
        } else if (Config.cursorDynMode === "tilt") {
            var th = (Config.cursorTiltFull * Math.PI / 180)
                   * Math.max(-1, Math.min(1, vxS / Math.max(1, Config.cursorTiltLimit)))
            lx += (5 * Math.cos(th) - 16 * Math.sin(th)) * mag
            ly += (5 * Math.sin(th) + 16 * Math.cos(th)) * mag
        } else {
            lx += 5 * mag; ly += 16 * mag
        }
        if (!onScreen) {                                  // re-entry: no cross-screen streak
            onScreen = true
            if (engine.alive) engine.reset(lx, ly)
        }
        if (curX >= 0) {
            var ddx = lx - curX, ddy = ly - curY
            if ((ddx*ddx + ddy*ddy) >= 1) {              // ≥1 px — high-rate samples have small deltas
                lastMoveMs = Date.now()
                if (Config.cursorTrail) engine.wake()
            }
        } else lastMoveMs = Date.now()
        curX = lx; curY = ly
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
        // ribbon styles (comet/stars/ink/bolt) — aged path: samples fade IN PLACE
        property var ribbon: []            // [{x, y, t, w}] newest first (w = ink stroke width)
        property real sparkAcc: 0          // distance accumulator for dust spawning
        property real hx: 0                // chased head — smooths raw poll samples so
        property real hy: 0                // ballistic flicks don't leave corners
        readonly property int life: 1100   // ms a sample lives — trail length/persistence knob
        // constellation anchors — longer-lived than the ribbon, positions frozen at spawn
        property var stars: []             // [{x, y, t, h}] newest first (h = personality hash)
        property real starAcc: 0
        readonly property int starLife: 1600
        // petals: distance accumulator · bolt: rejitter clock + seed
        property real petalAcc: 0
        property real boltAcc: 0
        property real boltSeed: 1
        onStrandsChanged: reset(root.curX, root.curY)

        function reset(x, y) {
            var cs = []
            for (var k = 0; k < strands; k++) {
                var c = []
                for (var i = 0; i < pts; i++) c.push({ x: x, y: y })
                cs.push(c)
            }
            chains = cs; px = x; py = y; spd = 0
            ribbon = []; sparkAcc = 0
            stars = []; starAcc = 0; petalAcc = 0; boltAcc = 0
        }
        function wake() {
            if (alive) return
            reset(root.curX, root.curY)    // engine only sleeps fully collapsed — reset is invisible
            alive = true
            canvas.master = 0
        }
        // dt in ms. All rates are tuned per legacy 16.67 ms tick; `n` converts them so
        // any clock rate (Config.animFps cap, vsync-driven) gives the SAME trail
        // length/feel — higher fps only adds in-between frames.
        function step(dt) {
            if (root.style === "petals") { stepPetals(dt); return }
            if (root.ribbonStyle) { stepRibbon(dt); return }
            var n = dt / 16.667
            var tx = root.curX, ty = root.curY
            var inst = Math.hypot(tx - px, ty - py) * (16.667 / dt)   // px per 16.67 ms
            var aS = 1 - Math.pow(0.85, n)
            spd = spd * (1 - aS) + inst * aS
            px = tx; py = ty
            phase += (0.16 + Math.min(0.22, spd * 0.012)) * n   // braid spins a touch faster on fast moves
            var collapsed = true
            var g = 1 - Math.pow(0.45, n)                       // follower chase (0.55 / legacy tick)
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
            var idle = Date.now() - root.lastMoveMs > 250
            var p = 0.06 + Config.cursorSmoke * 0.22
            if (!idle && Config.cursorSmoke > 0 && Math.random() < 1 - Math.pow(1 - p, n))
                root.puff()
            // retract & vanish: fade once the cursor rests, sleep once collapsed + faded
            canvas.master = idle ? Math.max(0, canvas.master - 0.045 * n) : Math.min(1, canvas.master + 0.12 * n)
            if (idle && collapsed && canvas.master <= 0) { alive = false; return }
            canvas.sync()
        }
        // ribbon styles: samples are pushed as the cursor moves and expire by AGE — the
        // trail hangs where it was drawn and dissolves (no retraction). Style hooks:
        // comet spawns dust per distance, stars drops constellation anchors, bolt
        // rerolls its jitter seed, ink records stroke width from speed.
        function stepRibbon(dt) {
            var n = dt / 16.667
            var now = Date.now()
            var tx = root.curX, ty = root.curY
            // chased head: the ribbon records the follower, not the raw poll — fast
            // ballistic samples curve in instead of printing corners
            if (!ribbon.length) { hx = tx; hy = ty }
            var fh = 1 - Math.pow(0.32, n)
            hx += (tx - hx) * fh
            hy += (ty - hy) * fh
            // ink: slow strokes lay down thick pigment, fast strokes a hairline
            var inkW = Math.max(1.3, Math.min(9, 9 - spd * 0.07))
            var moved = 0
            if (!ribbon.length) ribbon.unshift({ x: hx, y: hy, t: now, w: inkW })
            else {
                var h = ribbon[0]
                moved = Math.hypot(hx - h.x, hy - h.y)
                if (moved >= 3) {
                    // subdivide long jumps (fast flicks land sparse samples — corners):
                    // extra vertices give the relaxation pass something to round
                    var steps = Math.min(6, Math.ceil(moved / 14))
                    for (var si = 1; si <= steps; si++)
                        ribbon.unshift({ x: h.x + (hx - h.x) * si / steps,
                                         y: h.y + (hy - h.y) * si / steps, t: now, w: inkW })
                    if (ribbon.length > 120) ribbon.length = 120
                } else moved = 0
            }
            var inst = Math.hypot(tx - px, ty - py) * (16.667 / dt)
            var aS = 1 - Math.pow(0.85, n)
            spd = spd * (1 - aS) + inst * aS
            px = tx; py = ty
            phase += (0.10 + Math.min(0.18, spd * 0.01)) * n     // strand flutter / twinkle clock
            while (ribbon.length && now - ribbon[ribbon.length - 1].t > life) ribbon.pop()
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
            if (root.comet && Config.cursorSmoke > 0 && moved > 0) {
                sparkAcc += moved
                var gap = 34 - Config.cursorSmoke * 20            // 14..34 px between sparks
                if (sparkAcc >= gap) { sparkAcc = 0; root.spark(hx, hy) }
            }
            if (root.style === "stars") {
                if (moved > 0) {
                    starAcc += moved
                    if (starAcc >= 26 + Math.random() * 14) {     // a new anchor every 26-40px
                        starAcc = 0
                        stars.unshift({ x: hx, y: hy, t: now, h: Math.random() })
                        if (stars.length > 28) stars.length = 28
                    }
                }
                while (stars.length && now - stars[stars.length - 1].t > starLife) stars.pop()
            }
            if (root.style === "bolt") {
                boltAcc += dt
                if (boltAcc >= 55) {                              // reroll the jag every ~55ms
                    boltAcc = 0
                    boltSeed = Math.random() * 1000
                    if (Math.random() < 0.45 && ribbon.length > 4) {
                        var bi = ribbon[Math.floor(Math.random() * ribbon.length)]
                        root.spark(bi.x, bi.y)                    // stray discharge flash
                    }
                }
            }
            canvas.master = Math.min(1, canvas.master + 0.12 * n) // age does the fading, not master
            var idle = now - root.lastMoveMs > 250
            var drained = ribbon.length <= 1 && !(root.style === "stars" && stars.length)
            if (idle && drained) { ribbon = []; stars = []; canvas.master = 0; alive = false; canvas.requestPaint(); return }
            canvas.sync()
        }
        // petals: no canvas trail at all — just shed pooled petal sprites per distance
        // travelled, then sleep (each petal animates itself to completion)
        function stepPetals(dt) {
            var tx = root.curX, ty = root.curY
            var moved = Math.hypot(tx - px, ty - py)
            px = tx; py = ty
            if (moved > 0.5 && Config.cursorSmoke > 0) {
                petalAcc += moved
                var gap = 46 - Config.cursorSmoke * 26            // 20..46 px between petals
                if (petalAcc >= gap) { petalAcc = 0; root.petal(tx, ty) }
            }
            if (Date.now() - root.lastMoveMs > 300) alive = false
        }
    }
    // vsync-driven clock, capped at Config.animFps (144 = native on these monitors).
    // Runs ONLY while the trail is alive — zero idle cost, like the old Timer.
    FrameAnimation {
        running: root.visible && Config.cursorTrail && engine.alive
        property real acc: 0
        onRunningChanged: acc = 0
        onTriggered: {
            acc += frameTime * 1000
            if (acc + 0.5 < 1000 / Math.max(24, Config.animFps)) return   // skip frames above the cap
            engine.step(Math.min(acc, 100))                                // clamp resume hiccups
            acc = 0
        }
    }

    // ── braid canvas ─────────────────────────────────────────────────────
    // Sized/positioned to the bounding box of the strand points each tick — never a
    // full-screen repaint. Dimensions quantised to 64 px so the buffer isn't
    // reallocated every frame.
    Canvas {
        id: canvas
        property real master: 0            // engine-driven master fade
        opacity: master
        visible: master > 0.01 && Config.cursorTrail
        onPaint: {
            var ctx = getContext("2d"); ctx.reset()
            if (root.style === "comet") { paintComet(ctx); return }
            if (root.style === "stars") { paintStars(ctx); return }
            if (root.style === "ink")   { paintInk(ctx); return }
            if (root.style === "bolt")  { paintBolt(ctx); return }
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
            var amp = Math.min(10, 2 + engine.spd * 0.18)             // weave widens with speed
            var thick = Math.min(2, 0.75 + 0.25 * Effects.cursorMag)  // braid fattens while shake-magnified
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
                    bp.push({ x: c[i].x - dy / len * off - canvas.x, y: c[i].y + dx / len * off - canvas.y })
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
            var rb = engine.ribbon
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
                P.push({ x: rb[i].x - canvas.x, y: rb[i].y - canvas.y, nx: -dy / len, ny: dx / len, age: age })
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
                            : spread * (2 + P[i].age * 20)                                       // wide fan with age
                              + Math.sin(engine.phase * 0.45 + i * 0.22 + k * 2.1) * (0.6 + P[i].age * 3)  // calm streamline sway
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
                        ctx.lineWidth = pass === 2 ? 16 * (1 - P[j].age * 0.4)
                                      : pass === 0 ? 4.2 * mix * (1 - P[j].age * 0.5)
                                      : 1.1 * mix * (1 - P[j].age * 0.55)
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
                    var bo = (h1 - 0.5) * 2 * (3 + pt.age * 18)                    // spread across the fan
                    var tw = 0.25 + 0.75 * Math.abs(Math.sin(engine.phase * 1.3 + h2 * 6.283))
                    var dr = 1.1 + h2 * 2.1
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
            var rad = ctx.createRadialGradient(hp.x, hp.y, 0, hp.x, hp.y, 16)
            rad.addColorStop(0,    "rgba(" + hr + ",0.75)")
            rad.addColorStop(0.35, "rgba(" + hb + ",0.35)")
            rad.addColorStop(1,    "rgba(" + hb + ",0)")
            ctx.globalAlpha = fades[0] * 0.75
            ctx.fillStyle = rad
            ctx.beginPath(); ctx.arc(hp.x, hp.y, 16, 0, 2 * Math.PI); ctx.fill()
        }
        // constellation — anchors linked by hairlines into a fading star chart
        function paintStars(ctx) {
            var st = engine.stars
            if (!st.length) return
            var now = Date.now()
            ctx.globalCompositeOperation = "lighter"
            ctx.lineCap = "round"
            for (var i = 0; i < st.length; i++) {
                var s = st[i]
                var age = Math.min(1, (now - s.t) / engine.starLife)
                var fade = Math.pow(1 - age, 1.2)
                if (fade <= 0.01) continue
                var t = root.gradC(Math.min(1, age * 1.8))
                var rgb  = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
                var core = Math.round((t.r * 0.35 + 0.65) * 255) + "," + Math.round((t.g * 0.35 + 0.65) * 255) + "," + Math.round((t.b * 0.35 + 0.65) * 255)
                var x = s.x - canvas.x, y = s.y - canvas.y
                // hairline to the previous (newer) star — the chart's edges
                if (i > 0) {
                    var p = st[i - 1]
                    var pf = Math.pow(1 - Math.min(1, (now - p.t) / engine.starLife), 1.2)
                    ctx.strokeStyle = "rgb(" + rgb + ")"
                    ctx.globalAlpha = Math.min(fade, pf) * 0.4
                    ctx.lineWidth = 1
                    ctx.beginPath(); ctx.moveTo(p.x - canvas.x, p.y - canvas.y); ctx.lineTo(x, y); ctx.stroke()
                }
                // the star: core dot + 4-spike glint; heroes (h > .8) shine bigger
                var hero = s.h > 0.8
                var tw = 0.45 + 0.55 * Math.abs(Math.sin(engine.phase * 1.1 + s.h * 6.283))
                var r = hero ? 2.6 : 1.2 + s.h * 1.2
                var sl = (hero ? 8 : 3 + s.h * 3.5) * fade
                var g = ctx.createRadialGradient(x, y, 0, x, y, r * 2.4)
                g.addColorStop(0,   "rgba(" + core + ",0.95)")
                g.addColorStop(0.45,"rgba(" + rgb + ",0.4)")
                g.addColorStop(1,   "rgba(" + rgb + ",0)")
                ctx.globalAlpha = fade * tw
                ctx.fillStyle = g
                ctx.beginPath(); ctx.arc(x, y, r * 2.4, 0, 2 * Math.PI); ctx.fill()
                ctx.strokeStyle = "rgba(" + core + ",0.85)"
                ctx.lineWidth = hero ? 1.2 : 0.8
                ctx.beginPath(); ctx.moveTo(x, y - sl); ctx.lineTo(x, y + sl); ctx.stroke()
                ctx.beginPath(); ctx.moveTo(x - sl, y); ctx.lineTo(x + sl, y); ctx.stroke()
            }
        }
        // encre lunaire — one calligraphy stroke: pigment (normal compositing), width
        // laid down by speed at draw time, drying edge-first with a wet shimmer.
        // Drawn as an ENVELOPE (filled quads between the left/right stroke edges), not
        // per-segment round-cap strokes — overlapping caps at varying widths stamped
        // visible discs ("bubbles") along the line
        function paintInk(ctx) {
            var rb = engine.ribbon
            if (rb.length < 2) return
            var now = Date.now()
            // smoothed widths — abrupt speed changes must not step the outline
            var wS = []
            for (var wi = 0; wi < rb.length; wi++) {
                var wp = rb[Math.max(0, wi - 1)].w || 3
                var wc = rb[wi].w || 3
                var wn = rb[Math.min(rb.length - 1, wi + 1)].w || 3
                wS.push((wp + 2 * wc + wn) / 4)
            }
            var P = [], ages = [], L = [], R = []
            for (var i = 0; i < rb.length; i++) {
                var a = rb[Math.max(0, i - 1)], b = rb[Math.min(rb.length - 1, i + 1)]
                var dx = b.x - a.x, dy = b.y - a.y
                var len = Math.hypot(dx, dy) || 1
                var x = rb[i].x - canvas.x, y = rb[i].y - canvas.y
                var hw = wS[i] / 2
                P.push({ x: x, y: y })
                ages.push(Math.min(1, (now - rb[i].t) / engine.life))
                L.push({ x: x - dy / len * hw, y: y + dx / len * hw })
                R.push({ x: x + dy / len * hw, y: y - dx / len * hw })
            }
            var t = root.trailC
            var inkRgb  = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
            var wetRgb  = Math.round((t.r * 0.45 + 0.55) * 255) + "," + Math.round((t.g * 0.45 + 0.55) * 255) + "," + Math.round((t.b * 0.45 + 0.55) * 255)
            ctx.fillStyle = "rgb(" + inkRgb + ")"
            for (var j = 0; j + 1 < P.length; j++) {
                ctx.globalAlpha = (1 - (ages[j] + ages[j + 1]) / 2) * 0.9
                ctx.beginPath()
                ctx.moveTo(L[j].x, L[j].y)
                ctx.lineTo(L[j + 1].x, L[j + 1].y)
                ctx.lineTo(R[j + 1].x, R[j + 1].y)
                ctx.lineTo(R[j].x, R[j].y)
                ctx.closePath()
                ctx.fill()
            }
            // one round cap at the head — the brush tip resting on the page
            ctx.globalAlpha = (1 - ages[0]) * 0.9
            ctx.beginPath(); ctx.arc(P[0].x, P[0].y, wS[0] / 2, 0, 2 * Math.PI); ctx.fill()
            // wet shimmer down the young centre line (butt caps — no discs)
            ctx.lineCap = "butt"; ctx.lineJoin = "round"
            ctx.strokeStyle = "rgb(" + wetRgb + ")"
            for (j = 0; j + 1 < P.length; j++) {
                var ag = (ages[j] + ages[j + 1]) / 2
                if (ag >= 0.4) break
                ctx.globalAlpha = (0.4 - ag) * 1.2
                ctx.lineWidth = wS[j] * 0.32
                ctx.beginPath(); ctx.moveTo(P[j].x, P[j].y); ctx.lineTo(P[j + 1].x, P[j + 1].y); ctx.stroke()
            }
        }
        // foudre — the ribbon is only a guide: a seeded jag rerolls every ~90ms and is
        // drawn as a raw POLYLINE (corners wanted), white-hot core in a coloured glow,
        // whole bolt flickering, with 1-2 dimmer branch forks
        function paintBolt(ctx) {
            var rb = engine.ribbon
            if (rb.length < 2) return
            var now = Date.now()
            ctx.globalCompositeOperation = "lighter"
            ctx.lineCap = "round"; ctx.lineJoin = "round"
            function sr(i, salt) { var v = Math.sin(engine.boltSeed * 7.13 + i * 12.9898 + salt * 3.7) * 43758.5453; return v - Math.floor(v) }
            var glowC = root.gradC(0.85), coreC = root.gradC(0.12)
            var glow = Math.round(glowC.r * 255) + "," + Math.round(glowC.g * 255) + "," + Math.round(glowC.b * 255)
            var core = Math.round((coreC.r * 0.25 + 0.75) * 255) + "," + Math.round((coreC.g * 0.25 + 0.75) * 255) + "," + Math.round((coreC.b * 0.25 + 0.75) * 255)
            // frantic flicker, with occasional overdrive frames (the double-flash of a strike)
            var flick = 0.45 + sr(0, 9) * 0.55
            if (sr(1, 31) > 0.8) flick *= 1.6
            // channels: the main bolt + a dimmer ghost with its own jag (multi-channel strike)
            for (var ch = 0; ch < 2; ch++) {
                var chSalt = ch * 47
                var chA = ch === 0 ? 1 : 0.35
                var P = [], fades = []
                for (var i = 0; i < rb.length; i++) {
                    var a = rb[Math.max(0, i - 1)], b = rb[Math.min(rb.length - 1, i + 1)]
                    var dx = b.x - a.x, dy = b.y - a.y
                    var len = Math.hypot(dx, dy) || 1
                    var age = Math.min(1, (now - rb[i].t) / engine.life)
                    // two-scale jag: coarse wander + fine per-point crackle
                    var off = (sr(i, 1 + chSalt) - 0.5) * 2 * (5 + age * 12)
                            + (sr(i, 29 + chSalt) - 0.5) * 2 * 3.5
                    P.push({ x: rb[i].x - canvas.x - dy / len * off, y: rb[i].y - canvas.y + dx / len * off })
                    fades.push(Math.pow(1 - age, 1.3))
                }
                for (var pass = 0; pass < 2; pass++) {
                    ctx.strokeStyle = pass === 0 ? "rgb(" + glow + ")" : "rgb(" + core + ")"
                    for (var j = 0; j + 1 < P.length; j++) {
                        ctx.globalAlpha = Math.min(1, Math.min(fades[j], fades[j + 1]) * flick * (pass === 0 ? 0.30 : 0.85) * chA)
                        ctx.lineWidth = pass === 0 ? 4.6 : 1.3
                        ctx.beginPath(); ctx.moveTo(P[j].x, P[j].y); ctx.lineTo(P[j + 1].x, P[j + 1].y); ctx.stroke()
                    }
                }
                // branch forks off the MAIN channel only — 2-4 offshoots, each may sub-fork
                if (ch > 0 || P.length < 8) continue
                var nb = 2 + Math.floor(sr(3, 5) * 3)
                ctx.strokeStyle = "rgb(" + core + ")"
                for (var bi = 0; bi < nb; bi++) {
                    var s0 = Math.floor(sr(bi, 11) * (P.length - 5))
                    var ang = Math.atan2(P[s0 + 1].y - P[s0].y, P[s0 + 1].x - P[s0].x)
                            + (sr(bi, 13) > 0.5 ? 1 : -1) * (0.6 + sr(bi, 17) * 0.7)
                    var bx = P[s0].x, by = P[s0].y
                    for (var seg = 0; seg < 4; seg++) {
                        var sl2 = 6 + sr(bi * 7 + seg, 19) * 10
                        ang += (sr(bi * 7 + seg, 23) - 0.5) * 1.4
                        var nx2 = bx + Math.cos(ang) * sl2, ny2 = by + Math.sin(ang) * sl2
                        ctx.globalAlpha = fades[s0] * flick * 0.45 * (1 - seg / 4)
                        ctx.lineWidth = 1
                        ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(nx2, ny2); ctx.stroke()
                        // sub-fork: the branch itself splits once, dimmer still
                        if (seg === 1 && sr(bi, 37) > 0.6) {
                            var fa = ang + (sr(bi, 41) > 0.5 ? 1 : -1) * (0.7 + sr(bi, 43) * 0.6)
                            var fx = bx, fy = by
                            for (var fs = 0; fs < 2; fs++) {
                                var fl = 5 + sr(bi * 3 + fs, 47) * 7
                                fa += (sr(bi * 3 + fs, 53) - 0.5) * 1.2
                                var gx = fx + Math.cos(fa) * fl, gy = fy + Math.sin(fa) * fl
                                ctx.globalAlpha = fades[s0] * flick * 0.25 * (1 - fs / 2)
                                ctx.beginPath(); ctx.moveTo(fx, fy); ctx.lineTo(gx, gy); ctx.stroke()
                                fx = gx; fy = gy
                            }
                        }
                        bx = nx2; by = ny2
                    }
                }
            }
        }
        function sync() {
            var minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9
            if (root.ribbonStyle) {
                var rb = engine.ribbon
                for (var ri = 0; ri < rb.length; ri++) {
                    var q = rb[ri]
                    if (q.x < minX) minX = q.x; if (q.x > maxX) maxX = q.x
                    if (q.y < minY) minY = q.y; if (q.y > maxY) maxY = q.y
                }
                var st = engine.stars                     // anchors outlive the ribbon
                for (var sti = 0; sti < st.length; sti++) {
                    var sq = st[sti]
                    if (sq.x < minX) minX = sq.x; if (sq.x > maxX) maxX = sq.x
                    if (sq.y < minY) minY = sq.y; if (sq.y > maxY) maxY = sq.y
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
            // comet fan reaches ~59px off-path at full age; bolt jitter + branches ~50px
            var pad = root.comet ? 72 : root.style === "bolt" ? 56 : 40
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
                anim.f = 0.5 + Math.random() * 0.5                   // random size, current = max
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

    // ── petals ───────────────────────────────────────────────────────────
    // Pooled petal sprites shed along the path: each tumbles, sways sideways twice
    // and drifts down as it fades — the sakura-fall feel. Tint slides along the
    // configured gradient with per-petal lightness.
    // never steal a mid-flight petal: scan for a FREE slot; if the pool is saturated,
    // drop the spawn (fast sweeps thin out gracefully instead of snapping petals away)
    function petal(px, py) {
        for (var tries = 0; tries < petalPool.count; tries++) {
            var p = petalPool.itemAt(pIdx)
            pIdx = (pIdx + 1) % petalPool.count
            if (p && !p.busy) {
                p.fire(px + (Math.random() * 14 - 7), py + (Math.random() * 10 - 5))
                return
            }
        }
    }
    property int pIdx: 0
    Repeater {
        id: petalPool
        model: 36
        delegate: Item {
            id: pe
            width: 20; height: 20
            opacity: 0
            transformOrigin: Item.Center
            readonly property bool busy: peAnim.running
            property color tint: root.trailC
            Canvas {
                id: petalCanvas
                anchors.fill: parent
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var t = pe.tint
                    var rgb  = Math.round(t.r * 255) + "," + Math.round(t.g * 255) + "," + Math.round(t.b * 255)
                    var lite = Math.round((t.r * 0.5 + 0.5) * 255) + "," + Math.round((t.g * 0.5 + 0.5) * 255) + "," + Math.round((t.b * 0.5 + 0.5) * 255)
                    // petal: two quadratic arcs, tip at top, base at bottom-centre
                    var g = ctx.createLinearGradient(10, 2, 10, 18)
                    g.addColorStop(0, "rgba(" + lite + ",0.95)")
                    g.addColorStop(1, "rgba(" + rgb + ",0.8)")
                    ctx.fillStyle = g
                    ctx.beginPath()
                    ctx.moveTo(10, 2)
                    ctx.quadraticCurveTo(17, 7, 10, 18)
                    ctx.quadraticCurveTo(3, 7, 10, 2)
                    ctx.fill()
                    // centre vein
                    ctx.strokeStyle = "rgba(" + lite + ",0.5)"
                    ctx.lineWidth = 0.7
                    ctx.beginPath(); ctx.moveTo(10, 4); ctx.quadraticCurveTo(10.8, 10, 10, 16); ctx.stroke()
                }
                Component.onCompleted: requestPaint()
                Connections { target: pe; function onTintChanged() { petalCanvas.requestPaint() } }
            }
            function fire(px, py) {
                tint = root.gradC(Math.random())
                peAnim.baseX = px - width / 2; peAnim.baseY = py - height / 2
                peAnim.sway = (10 + Math.random() * 16) * (Math.random() < 0.5 ? -1 : 1)
                peAnim.fall = 60 + Math.random() * 80
                peAnim.dur = 1600 + Math.random() * 1000
                peAnim.peak = 0.55 + Math.random() * 0.35
                rotation = Math.random() * 360
                peAnim.spin = (120 + Math.random() * 200) * (Math.random() < 0.5 ? -1 : 1)
                scale = 0.55 + Math.random() * 0.5
                x = peAnim.baseX; y = peAnim.baseY
                peAnim.restart()
            }
            ParallelAnimation {
                id: peAnim
                property real sway: 14
                property real fall: 90
                property real dur: 2000
                property real peak: 0.7
                property real spin: 200
                property real baseX: 0
                property real baseY: 0
                NumberAnimation { target: pe; property: "y"; from: peAnim.baseY; to: peAnim.baseY + peAnim.fall; duration: peAnim.dur; easing.type: Easing.InQuad }
                NumberAnimation { target: pe; property: "rotation"; from: pe.rotation; to: pe.rotation + peAnim.spin; duration: peAnim.dur }
                // two sideways swings — the rocking descent
                SequentialAnimation {
                    NumberAnimation { target: pe; property: "x"; from: peAnim.baseX; to: peAnim.baseX + peAnim.sway; duration: peAnim.dur * 0.45; easing.type: Easing.InOutSine }
                    NumberAnimation { target: pe; property: "x"; to: peAnim.baseX - peAnim.sway * 0.6; duration: peAnim.dur * 0.35; easing.type: Easing.InOutSine }
                    NumberAnimation { target: pe; property: "x"; to: peAnim.baseX + peAnim.sway * 0.3; duration: peAnim.dur * 0.2; easing.type: Easing.InOutSine }
                }
                SequentialAnimation {
                    NumberAnimation { target: pe; property: "opacity"; from: 0; to: peAnim.peak; duration: 140; easing.type: Easing.OutCubic }
                    NumberAnimation { target: pe; property: "opacity"; to: peAnim.peak * 0.85; duration: peAnim.dur * 0.55 }
                    NumberAnimation { target: pe; property: "opacity"; to: 0; duration: peAnim.dur * 0.45 - 140; easing.type: Easing.InCubic }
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
                hero = sAnim.f > 0.95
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

    // shake-to-grow flourish — gold sparks erupt as the pointer doubles
    Stardust { id: dust; count: 10; travel: 46; sparkSize: 12; tint: root.trailC }
}
