pragma Singleton
import QtQuick
import Quickshell
import "."

// Constellation Carousel (carousel-final/CAROUSEL.md). Ctrl+◂/▸ inside any open disc surface
// cycles to the sibling surface with the 600ms particle-dissolve transition. Selene's surfaces
// are independent PanelWindows, so the swap is done by IPC (opening the target auto-closes the
// current via ModalState mutual-exclusion) while CarouselTransition plays a fullscreen particle
// curtain on top — hiding the window switch. This singleton owns the order + progress clock.
QtObject {
    id: mgr

    // carousel order + per-surface signature colours (CAROUSEL.md §Color signatures)
    readonly property var surfaces: [
        { name: "launcher",  label: Config.t("carousel.launcher"),  a: Theme.gold,      b: Theme.starlight },
        { name: "calendar",  label: Config.t("carousel.calendar"),  a: Theme.moonstone, b: Theme.gold },
        { name: "console",   label: Config.t("carousel.console"),   a: Theme.crystal,   b: Theme.starlight },
        { name: "overview",  label: Config.t("carousel.overview"),  a: Theme.crystal,   b: Theme.aurora },
        { name: "power",     label: Config.t("carousel.power"),     a: Theme.rose,      b: Theme.magenta },
        { name: "astrolabe", label: Config.t("carousel.astrolabe"), a: Theme.aurora,    b: Theme.gold },
        { name: "skychart",  label: Config.t("carousel.skychart"),  a: Theme.starlight, b: Theme.nebula },
        { name: "meteore",   label: Config.t("carousel.meteore"),   a: Theme.gold,      b: Theme.crystal },
        { name: "settings",  label: Config.t("carousel.settings"),  a: Theme.gold,      b: Theme.moonstone }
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
    onProgressChanged: if (transitioning && !reduced) sweepValue = progress * flightSec

    function next() { navigate(1) }
    function prev() { navigate(-1) }
    function navigate(dir) {
        if (transitioning) return
        var cur = indexOf(ModalState.active)
        if (cur < 0) return            // not on a carousel surface → ignore (keep Ctrl+arrow free for the surface)
        fromIdx = cur
        toIdx = (cur + dir + surfaces.length) % surfaces.length
        navDir = dir
        cometSeed = Math.random() * 997.0
        transitioning = true
        settleAnim.stop()
        sweepValue = reduced ? -1 : 0
        progress = 0
        anim.restart()
        swapTimer.restart()
    }
    function doSwap() {
        // open the target — ModalState mutual-exclusion auto-closes the current surface
        Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", surfaces[toIdx].name, "toggle"])
    }

    // 3D orrery-page tilt — Y-axis degrees for a surface's disc during a swap (0 idle).
    // The outgoing page tilts away with progress; the incoming counter-tilts and settles.
    function tiltFor(name) {
        if (!transitioning || reduced) return 0
        var i = indexOf(name)
        if (i === fromIdx && i !== toIdx) return -12 * navDir * progress
        if (i === toIdx) return 12 * navDir * (1 - progress)
        return 0
    }
    function finish() {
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
        duration: mgr.reduced ? 220 : Config.carouselDuration
        easing.type: Easing.OutCubic
        onFinished: mgr.finish()
    }
    // open the target ~a third in, so the outgoing disc is still fading out as the incoming
    // fades in → the two discs cross-dissolve (particles are now just a light accent on top).
    property Timer swapTimer: Timer {
        interval: mgr.reduced ? 60 : Math.round(Config.carouselDuration * 0.32)
        onTriggered: mgr.doSwap()
    }
}
