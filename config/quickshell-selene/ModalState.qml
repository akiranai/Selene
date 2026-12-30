pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "."

// Tracks which single fullscreen/exclusive modal is open (launcher, switcher, console),
// so opening one closes the others — avoids two Exclusive-keyboard surfaces deadlocking
// focus (phase-2-audit, race conditions). Each modal calls requestOpen()/released() and
// closes itself when `active` becomes another modal's name.
QtObject {
    property string active: ""           // "" = none
    property string _left: ""            // called back while still closing: it turns round and tells no story
    property real _leftAt: 0
    // sounds: a menu opens, turns into another one, closes; "bar" is no menu, it only makes one go
    function requestOpen(name) {
        var was = active, late = false
        if (was === "") { Sounds.play("open"); if (Date.now() - _leftAt < Motion.shutDur + Motion.tail) { was = _left; late = true } }
        else if (was !== name && name !== "bar") Sounds.change()
        var clocks = CarouselManager.indexOf(name) >= 0, both = clocks && CarouselManager.indexOf(was) >= 0
        if (was === name) { if (late) Motion.clockStory = 0 }                     // called back while it closes
        else if (both && CarouselManager.lake) { if (late) Motion.clockStory = 0; CarouselManager.across(was, name) }      // its clock stays, or is still there: it goes on (before `active` changes: the open menu closes on that)
        else if (clocks && !CarouselManager.transitioning && name !== "settings") Motion.pickStory()
        _on = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""; if (name !== "bar") torn = false; active = name
    }
    function released(name) { if (active !== name) return; CarouselManager.halt(); active = ""; _left = name; _leftAt = Date.now(); Sounds.play("close") }
    function leave() { if (active === "") return; requestOpen("bar"); released("bar") }      // a window of the bar was called while a menu is open: the menu goes
    // its screen is unplugged or switched off: the window is gone with it and tells nobody. (Later: the wallpaper of that screen is still going)
    property string _on: ""
    property bool torn: false            // it goes at once: what is shown as long as something fades (the lake, the arrows) would come up on another screen to do so
    property Connections _plugs: Connections { target: Quickshell; function onScreensChanged() { if (!Quickshell.screens.some(function(s) { return s.name === _on })) { torn = true; Qt.callLater(leave) } } }
    signal typed(string text)            // typed after a menu was called and before its window had the keyboard (bar/EarlyKeys.qml)
    signal darkened()                    // a small window that follows another one is on the screen (overlays/Dusk.qml)
    signal call(string name)             // open this menu (the carousel; everybody else uses its own ipc handler)

    // ── shared ambience channels (written by the OPEN modal, read by the backdrop) ──
    // pointer-depth parallax: normalized -1..1 offset of the cursor from screen centre.
    // The open disc drifts its rings a touch opposite the cursor; CosmicBackdropWindow
    // drifts the nebula further for depth. Driven via `Binding { when: visible }` so
    // only one surface writes at a time.
    property real parX: 0
    property real parY: 0
    // music pulse: smoothed bass amplitude (0..1) from the Console's cava feed —
    // the shared nebula breathes with it while music plays.
    property real pulse: 0
    // dawn: bumped by LockScreen on successful unlock — the bar replays its
    // staggered awakening (see Bar.qml wake).
    property int dawn: 0
    // nightfall: the launcher's clock-dial story (0 dusk → 1 cold moon-night), written
    // through `Binding { when: visible }`; CosmicBackdropWindow turns it into the sky.
    property real nightfall: 0
    // the launcher's drawer stands where the arrow to the next menu is
    property bool rightTaken: false
    // something was chosen: a ring runs over the water from there (0..1 of the screen)
    signal touched(real x, real y, real strength)
}
