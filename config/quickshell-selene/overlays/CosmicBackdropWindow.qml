import "."
import ".."   // shell-root module: resolves the Painted singleton
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// Continuous cosmic backdrop shared by every carousel surface. A single full-screen
// window on the Top layer (below the Overlay disc surfaces, above bar/desktop) that stays
// alive across surface swaps — so the nebula never resets or flickers between surfaces.
// Its tint crossfades to the active surface's signature, and it fades in/out only when the
// carousel group is entered/left. Reuses SpaceBackdrop (nebula + static fallback + Config).
// It also keeps the HOUR of the night (SkyHours): every surface lives at a fixed hour and a
// swap turns the sky to the next one (~0.5 s, eased, retargeting from whatever is on screen).
PanelWindow {
    id: win
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: -1
    // Overlay (not Top): the top bar (BarBackdrop/Bar, also Top) otherwise stacks ABOVE this nebula,
    // leaving its frosted strip showing across the top of every carousel surface. On Overlay this
    // sits above the bar; instantiated first among the Overlay surfaces (Later.qml), it stays below
    // the disc surfaces. Only visible while a carousel surface is active, so the bar is untouched
    // otherwise; mask: Region {} keeps it click-through.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:backdrop"
    mask: Region {}                       // visual only — clicks pass to the surface above

    // active surface index (prefer the carousel target mid-swap so the tint pre-shifts)
    readonly property int idxActive: CarouselManager.transitioning
        ? CarouselManager.toIdx
        : CarouselManager.indexOf(ModalState.active)
    // the others that lie on it: Win+Tab, Welcome, and the map of shortcuts, which leaves the hour as it finds it
    readonly property bool auxActive: ["switcher", "welcome", "extension", "shortcuts"].indexOf(ModalState.active) >= 0
    readonly property bool active: idxActive >= 0 || CarouselManager.transitioning || auxActive
    onAuxActiveChanged: if (auxActive && idxActive < 0) {
        tintPrimary = Theme.astral
        tintAccent  = Theme.crystal
    }

    // crossfaded tint — hold the last value while fading out (don't flash on close)
    property color tintPrimary: Theme.astral
    property color tintAccent:  Theme.magenta
    property color tintPrimaryFrom: Theme.astral
    property color tintAccentFrom:  Theme.magenta
    // the 380ms crossfade covers fresh opens (and reduced-motion swaps); during a normal
    // carousel swap the tints snap to the target and the SHADER wipes them in spatially
    // behind the comet (tint*From holds the outgoing palette) — no global recolor
    Behavior on tintPrimary { enabled: !CarouselManager.transitioning || CarouselManager.reduced; ColorAnimation { duration: Motion.pace(380); easing.type: Easing.OutCubic } }
    Behavior on tintAccent  { enabled: !CarouselManager.transitioning || CarouselManager.reduced; ColorAnimation { duration: Motion.pace(380); easing.type: Easing.OutCubic } }
    onIdxActiveChanged: if (idxActive >= 0 && (!CarouselManager.transitioning || CarouselManager.reduced)) {
        tintPrimary = Theme.hue(CarouselManager.surfaces[idxActive].a)
        tintAccent  = Theme.hue(CarouselManager.surfaces[idxActive].b)
    }
    Connections {
        target: CarouselManager
        function onTransitioningChanged() {
            if (!CarouselManager.transitioning) {
                // swap settled — glide the held ambience to the live values (the incoming
                // surface has usually re-written ≈ the same cursor position, so ≈ a no-op)
                win.heldParX = ModalState.parX; win.heldParY = ModalState.parY
                win.heldPulse = ModalState.pulse
                win.syncNightfall()
                return
            }
            if (CarouselManager.reduced) return
            var to = CarouselManager.surfaces[CarouselManager.toIdx]
            win.tintPrimaryFrom = win.tintPrimary   // snapshot what's on screen, even mid-crossfade
            win.tintAccentFrom  = win.tintAccent
            win.tintPrimary = Theme.hue(to.a)                  // shader wipes From → these with the comet
            win.tintAccent  = Theme.hue(to.b)
        }
    }

    // ── swap-proof ambience: the per-surface Binding handoff bounces parX/parY/pulse
    // through 0 at the IPC moment (unbind-restore → re-hover) even though the cursor
    // never moved — jolting the whole sky every swap. Hold the last values through the
    // carousel transition, then glide to the live ones once the incoming surface owns
    // the channels again.
    property real heldParX: 0
    property real heldParY: 0
    property real heldPulse: 0
    // nightfall (launcher clock-dial story): follows ModalState live; mid-swap it is held —
    // swapping TO the launcher pins it at night (no dusk replay), swapping AWAY keeps the
    // current value while the hour turns on to the next surface.
    readonly property int launcherIdx: CarouselManager.indexOf("launcher")
    readonly property bool launcherOwns: launcherIdx >= 0 && idxActive === launcherIdx
    property real heldNightfall: 0
    // the companion moons rise only over the launcher
    property real moonsOn: launcherOwns ? 1 : 0
    Behavior on moonsOn { enabled: Motion.on; NumberAnimation { duration: Motion.pace(380); easing.type: Easing.InOutCubic } }
    function syncNightfall() {
        if (!CarouselManager.transitioning) heldNightfall = ModalState.nightfall
        else if (launcherOwns) heldNightfall = 1
    }
    Connections { target: ModalState; function onNightfallChanged() { win.syncNightfall() } }
    onLauncherOwnsChanged: syncNightfall()
    Behavior on heldPulse { enabled: Motion.on; NumberAnimation { duration: 250 } }   // eases the release step; bass is pre-smoothed upstream
    Connections {
        target: ModalState
        function onParXChanged()  { if (!CarouselManager.transitioning) win.heldParX  = ModalState.parX }
        function onParYChanged()  { if (!CarouselManager.transitioning) win.heldParY  = ModalState.parY }
        function onPulseChanged() { if (!CarouselManager.transitioning) win.heldPulse = ModalState.pulse }
    }

    // ── the hours of the night (SkyHours) ──────────────────────────────────────
    // the hour the active surface lives at; the launcher's is its story: dusk → nightfall
    readonly property string hourName: idxActive >= 0 ? CarouselManager.surfaces[idxActive].name
                                     : auxActive && ModalState.active !== "shortcuts" ? "switcher" : ""
    readonly property var launcherHour: SkyHours.blend(SkyHours.hour("launcher-dusk"), SkyHours.hour("launcher"), heldNightfall)
    function _target(name) { return name === "launcher" ? launcherHour : SkyHours.forSurface(name) }
    property string hourToName: ""
    property var hourFrom: SkyHours.hour("calendar")   // a snapshot of what was on screen
    property real hourMix: 1
    property bool hourWrap: false
    // the target record, star angle unwrapped toward the swap direction (SkyHours.towards)
    property int hourDir: 1                            // direction of the current turn (held: navDir may change mid-turn)
    property bool hourReduced: false
    readonly property var hourTo: hourToName === "" ? hourFrom
        : SkyHours.towards(hourFrom, _target(hourToName), hourDir, hourWrap, hourReduced)
    readonly property var hourNow: {
        var h = SkyHours.blend(hourFrom, hourTo, hourMix)
        h.dip = hourWrap && !CarouselManager.reduced ? SkyHours.dipAt(hourMix) : 0
        return h
    }
    NumberAnimation {
        id: hourAnim
        target: win; property: "hourMix"; from: 0; to: 1
        duration: CarouselManager.reduced ? 220 : 500
        easing.type: Easing.InOutSine            // even: OutCubic front-loads a quarter of the change into ~50 ms (a snap on teal → rose)
    }
    function turnTo(name) {
        if (name === "" || name === hourToName) return
        // retarget from what is on screen (a record in, a record out); angles mod 360 are the same sky
        var snap = {}, cur = hourNow
        for (var k in cur) snap[k] = cur[k]
        snap.starAngle = ((snap.starAngle % 360) + 360) % 360
        snap.dip = 0
        var fresh = !visible || op < 0.02
        hourWrap = !fresh && SkyHours.isWrap(hourToName, name)
        hourDir = CarouselManager.navDir
        hourReduced = CarouselManager.reduced
        hourFrom = snap
        hourToName = name
        hourAnim.stop()
        if (fresh) { hourMix = 1; return }               // opening shows the hour at once (the sky fades in)
        hourMix = 0
        hourAnim.start()
    }
    onHourNameChanged: { turnTo(hourName); if (hourName !== "") sizeOf = hourName === "overview" ? "workspaces" : hourName === "switcher" ? "power" : hourName }      // Welcome is as large as the power menu
    Component.onCompleted: turnTo(hourName)

    // ── the heavens turn — each workspace is a region of the sky; the pointer adds
    // a deeper drift behind the disc rings (ModalState.parX/parY from the open modal)
    readonly property int wsId: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace)
        ? Hyprland.focusedMonitor.activeWorkspace.id : 1
    property real skyX: wsId * 0.06
    Behavior on skyX { enabled: Config.animations; NumberAnimation { duration: Motion.pace(500); easing.type: Easing.InOutCubic } }
    property real driftX: heldParX * 0.004
    property real driftY: heldParY * 0.004
    Behavior on driftX { enabled: Config.animations; NumberAnimation { duration: 140 } }
    Behavior on driftY { enabled: Config.animations; NumberAnimation { duration: 140 } }

    // group fade in/out (kept solid across swaps because `active` stays true)
    property real op: active ? 1.0 : 0.0
    // a fresh launcher open fades the sky in fast so the dusk beat isn't swallowed
    readonly property bool launcherFresh: ModalState.active === "launcher" && !CarouselManager.transitioning
    Behavior on op { enabled: Motion.on; NumberAnimation { duration: (win.active && win.launcherFresh) ? 120 : 320; easing.type: Easing.OutCubic } }
    // stay mapped until every surface's close animation is over: if the sky unmapped first and
    // the surface was reopened mid-close, the sky would REMAP on top of the still-mapped
    // surface (same Overlay layer, newest map wins) and hide it.
    property bool lingering: false
    onActiveChanged: if (!active) lingerTimer.restart(); else lingerTimer.stop()
    Timer { id: lingerTimer; interval: Motion.on ? Motion.shutDur + Math.max(150, Motion.tail + 20) : 1; onRunningChanged: win.lingering = running }
    visible: !ModalState.torn && (active || Motion.on && (op > 0.01 || lingering || (lake && flood > 0.005)))       // without animations it goes in the same moment as the menu

    // the painted menus: the lake from above (MenuLake); Win+Tab brings its own scene or keeps the nebula
    property string sizeOf: "launcher"            // the menu whose disc it is; kept while closing
    readonly property bool lake: Config.menuScene !== "nebula" && Config.cosmicBackdrop && sceneOf !== "switcher"
    // whose scene it is, held while that one closes
    property string lastScene: ""
    readonly property string sceneOf: idxActive >= 0 || auxActive ? ModalState.active : lastScene
    onSceneOfChanged: lastScene = sceneOf
    property real flood: active ? 1 : 0
    Behavior on flood { enabled: Motion.on; NumberAnimation { duration: Motion.pace(win.active ? 950 : 640); easing.type: win.active ? Easing.OutSine : Easing.InOutSine } }
    Binding { target: Painted; property: "overMenu"; value: win.lake && win.active && win.flood >= 1 && win.screen ? win.screen.name : "" }
    Loader {
        anchors.fill: parent
        active: win.lake && win.visible
        sourceComponent: MenuLake {
            id: water
            flood: win.flood
            running: win.flood > 0.01 && !Effects.gamesActive
            hour: win.hourNow
            leanX: win.heldParX; leanY: win.heldParY
            Behavior on leanX { enabled: Motion.on; NumberAnimation { duration: 700; easing.type: Easing.OutSine } }
            Behavior on leanY { enabled: Motion.on; NumberAnimation { duration: 700; easing.type: Easing.OutSine } }
            discRadius: win.height < 2 ? 0.27 : 0.5 * 580 * Theme.discScale(win.sizeOf, win.height) / win.height       // before the first opening the window has no height yet
            Behavior on discRadius { enabled: Motion.on && win.flood > 0.12; NumberAnimation { duration: CarouselManager.styleDur; easing.type: Easing.InOutSine } }      // the calm water under the clock grows with it
            Connections { target: ModalState; function onTouched(x, y, strength) { water.touch(x, y, strength) } }
        }
    }
    // where the lake and the painted Win+Tab bring skies of their own, the nebula and its large picture are not made at all
    Loader {
        anchors.fill: parent
        active: Config.menuScene === "nebula" || !Config.cosmicBackdrop || !Config.switcherPainted
        sourceComponent: SpaceBackdrop {
            visible: !win.lake && !(win.sceneOf === "switcher" && Config.switcherPainted)      // the painted Win+Tab has a sky of its own
            anchors.fill: parent
            opacity: win.op                   // drives SpaceBackdrop's own drift gating
            tintPrimary: win.tintPrimary
            tintAccent:  win.tintAccent
            tintPrimaryFrom: win.tintPrimaryFrom
            tintAccentFrom:  win.tintAccentFrom
            // carousel comet streaks across the nebula during a swap, then its wake
            // dissipates slowly (sweepValue carries the whole lifecycle, -1 = idle)
            sweep:    CarouselManager.sweepValue
            sweepFlight: CarouselManager.flightSec
            sweepDir: CarouselManager.navDir
            sweepSeed: CarouselManager.cometSeed
            skyOffset: Qt.vector2d(win.skyX + win.driftX, win.driftY)
            pulse: win.heldPulse
            hour: win.hourNow
        }
    }

    // two faint companion moons rise with the night (glyph art, palette-tinted; pack-overridable)
    Repeater {
        model: [ { x: 0.20, y: 0.18, s: 1.0 }, { x: 0.80, y: 0.26, s: 0.72 } ]
        Image {
            id: moonImg
            required property var modelData
            readonly property real rise: { var t = Math.max(0, Math.min(1, (win.heldNightfall - 0.2) / 0.6)); return t * t * (3 - 2 * t) }
            width: 48 * modelData.s; height: width
            x: win.width * modelData.x - width / 2
            y: win.height * (modelData.y + 0.17 * (1 - rise)) - height / 2
            opacity: win.lake ? 0 : win.op * win.moonsOn * rise * 0.5
            visible: opacity > 0.005
            // fallback is a flag (not a source overwrite) so the slot binding survives palette regens
            property bool useBundled: false
            Connections {
                target: Config
                function onAssetVersionChanged() { moonImg.useBundled = false }
                function onDecorFilesChanged()   { moonImg.useBundled = false }
            }
            source: useBundled ? "file://" + Quickshell.shellPath("assets/ui/glyph-moon-small.png")
                               : (Config.decorUrl("glyph-moon-small") || Config.assetUrl("ui/glyph-moon-small.png"))
            onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
            sourceSize: Qt.size(96, 96)
            smooth: true; mipmap: true; asynchronous: true
        }
    }
}
