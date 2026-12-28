pragma Singleton
import QtQuick
import Quickshell
import "."

// Constellation Carousel (carousel-final/CAROUSEL.md). Ctrl+◂/▸ inside any open disc surface
// cycles to the sibling surface. Selene's surfaces are independent PanelWindows: ModalState.call opens
// the target, which closes the current one (mutual exclusion). This singleton owns the order + progress clock.
QtObject {
    id: mgr

    // carousel order + per-surface signature colours (CAROUSEL.md §Color signatures)
    readonly property var surfaces: [
        { name: "launcher",  label: Config.t("carousel.launcher"),  a: "gold",      b: "starlight" },
        { name: "calendar",  label: Config.t("carousel.calendar"),  a: "moonstone", b: "gold" },
        { name: "console",   label: Config.t("carousel.console"),   a: "crystal",   b: "starlight" },
        { name: "overview",  label: Config.t("carousel.overview"),  a: "crystal",   b: "aurora" },
        { name: "power",     label: Config.t("carousel.power"),     a: "rose",      b: "magenta" },
        { name: "astrolabe", label: Config.t("carousel.astrolabe"), a: "aurora",    b: "gold" },
        { name: "skychart",  label: Config.t("carousel.skychart"),  a: "starlight", b: "nebula" },
        { name: "meteore",   label: Config.t("carousel.meteore"),   a: "gold",      b: "crystal" },
        { name: "settings",  label: Config.t("carousel.settings"),  a: "gold",      b: "moonstone" }
    ]
    function indexOf(name) { for (var i = 0; i < surfaces.length; i++) if (surfaces[i].name === name) return i; return -1 }

    property int  fromIdx: 0
    property int  toIdx: 0
    property int  navDir: 1            // +1 = next (left→right comet), -1 = prev
    property real cometSeed: 0         // re-rolled each swap → random comet path/brightness
    property real progress: 0          // 0..1, drives both shaders
    property bool transitioning: false
    readonly property bool reduced: !Config.animations    // reduced-motion → cross-fade, no particles

    // comet lifecycle for the backdrop shader, in SECONDS since the swap began.
    // The streak ends with the flight; the backdrop's tint wipe trails it at ~half
    // speed, so the clock keeps counting past the flight until the wipe lands. -1 = idle.
    readonly property real flightSec: Math.max(0.25, Config.carouselDuration / 1000)
    property real sweepValue: -1
    onProgressChanged: {
        if (transitioning && !reduced) sweepValue = progress * flightSec
        if (queued !== 0 && progress >= ready) { var q = queued; queued = 0; call(indexOf(ModalState.active), q) }
    }

    // The painted menus are one clock. It stays while the things on it turn one hour, its wheels run on and its little moon walks to the next
    // menu's hour. It can be called on to another menu at any moment: everything goes on from where it is (Dial.qml, overlays/DiscVeil.qml).
    readonly property bool lake: Config.menuScene !== "nebula" && !reduced
    readonly property bool styled: transitioning && lake
    readonly property int styleDur: Math.round(Config.carouselDuration * 1.12)
    readonly property real eased: progress * progress * (3 - 2 * progress)
    signal hold()                      // `progress` is about to start again: keep what follows from it
    signal began()                     // a change starts, or is called on to another menu
    signal halted()                    // a menu closed in the middle of one
    property real lamp: 0              // where the little moon stands, degrees (counts on past 360)
    property real lampTo: 0
    property real wind: 0              // what the changes have added to the turn of the wheels, radians
    Behavior on lamp { id: lampGlide; enabled: Motion.on; SmoothedAnimation { velocity: -1; duration: mgr.styleDur } }
    Behavior on wind { enabled: Motion.on; SmoothedAnimation { velocity: -1; duration: mgr.styleDur } }
    function walk(h) { if (h === 0) return; lampTo += h * 40; lamp = lampTo; wind += (h < 0 ? -1 : 1) * (Math.abs(h) > 1 ? 1.25 : 0.9) }
    // ModalState: another menu was called by its own key while one is open (or still closing): the same change, the short way round
    function across(from, to) {
        var a = indexOf(from), b = indexOf(to), n = surfaces.length
        if (!lake || a < 0 || b < 0 || a === b || transitioning && b === toIdx) return
        var d = ((b - a) % n + n) % n
        begin(a, b, d * 2 > n ? d - n : d)
    }
    function begin(a, b, steps) {
        hold()
        fromIdx = a; toIdx = b; navDir = steps < 0 ? -1 : 1
        cometSeed = Math.random() * 997.0
        transitioning = true
        settleAnim.stop()
        sweepValue = reduced ? -1 : 0
        progress = 0
        anim.restart()
        if (!lake) return
        if (!Dial.on) { lampGlide.enabled = false; lampTo = a * 40; lamp = lampTo; lampGlide.enabled = Qt.binding(function() { return Motion.on }); ahead = 0 }      // from rest: the moon stands at the hour of the menu that leaves
        queued = 0; walk(steps - ahead); ahead = 0
        Dial.change(surfaces[a].name, surfaces[b].name)
        began()
    }

    function next() { navigate(1) }
    function prev() { navigate(-1) }
    // pressed again before the next menu's things are there: the presses add up and only the moon walks on at once
    property int queued: 0
    property int ahead: 0              // hours the moon has been sent on that no change has taken yet
    readonly property real ready: 0.34
    function navigate(dir) {
        var cur = indexOf(ModalState.active)
        if (cur < 0) return            // not on a carousel surface → ignore (keep Ctrl+arrow free for the surface)
        if (!transitioning) { call(cur, dir); return }
        if (reduced) { call(swapTimer.running ? toIdx : cur, dir); return }     // nothing moves: every press counts at once
        if (!lake || Math.abs(queued + dir) >= surfaces.length) return
        if (progress >= ready) { call(cur, dir); return }
        queued += dir; ahead += dir; walk(dir)
    }
    function call(cur, h) {
        var n = surfaces.length, to = ((cur + h) % n + n) % n
        if (to === cur) { ahead = 0; return }
        begin(cur, to, h)
        if (lake) ModalState.call(surfaces[to].name); else swapTimer.restart()
    }
    // to one menu by name, from a key inside another
    function go(name) {
        var a = indexOf(ModalState.active), b = indexOf(name), n = surfaces.length, d = (b - a + n) % n
        if (transitioning || a < 0 || b < 0 || a === b) return
        call(a, d * 2 > n ? d - n : d)
    }
    // a menu closes in the middle of a change (ModalState.released, before anybody hears of it): nothing more arrives
    function halt() {
        if (!transitioning) return
        swapTimer.stop(); anim.stop(); queued = 0; ahead = 0
        halted()
        finish()
    }

    // 3D orrery-page tilt — Y-axis degrees for a surface's disc during a swap (0 idle), without the lake.
    // The outgoing page tilts away with progress; the incoming counter-tilts and settles.
    function tiltFor(name) {
        if (!transitioning || reduced || lake) return 0
        var i = indexOf(name)
        if (i === fromIdx && i !== toIdx) return -12 * navDir * progress
        if (i === toIdx) return 12 * navDir * (1 - progress)
        return 0
    }
    function finish() {
        hold()
        transitioning = false; progress = 0
        if (reduced) { sweepValue = -1; return }
        // keep the seconds clock counting (same 1 s/s rate) until the trailing tint
        // wipe completes — the shader's wipe ends at sweep = 2.2 × flight (+ margin)
        settleAnim.from = flightSec
        settleAnim.to = flightSec * 2.4
        settleAnim.duration = Math.round(flightSec * 1.4 * 1000)
        settleAnim.restart()
    }
    property NumberAnimation settleAnim: NumberAnimation {
        target: mgr; property: "sweepValue"
        easing.type: Easing.Linear
        // gc once the choreography is fully settled — swaps generate ~1MB of JS
        // garbage each and the engine won't collect on its own until pressured
        onFinished: { mgr.sweepValue = -1; gc() }
    }

    // progress clock — duration from Config (reduced motion uses a quick cross-fade)
    property NumberAnimation anim: NumberAnimation {
        target: mgr; property: "progress"; from: 0; to: 1
        duration: mgr.reduced ? 220 : mgr.lake ? mgr.styleDur : Config.carouselDuration
        easing.type: mgr.lake ? Easing.Linear : Easing.OutCubic
        onFinished: mgr.finish()
    }
    // without the lake: open the target ~a third in, so the outgoing disc is still fading out as the incoming
    // fades in → the two discs cross-dissolve (particles are now just a light accent on top).
    property Timer swapTimer: Timer {
        interval: mgr.reduced ? 60 : Math.round(Config.carouselDuration * 0.32)
        onTriggered: ModalState.call(mgr.surfaces[mgr.toIdx].name)
    }
}
