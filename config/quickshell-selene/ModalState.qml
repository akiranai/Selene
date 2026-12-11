pragma Singleton
import QtQuick
import "."

// Tracks which single fullscreen/exclusive modal is open (launcher, switcher, console),
// so opening one closes the others — avoids two Exclusive-keyboard surfaces deadlocking
// focus (phase-2-audit, race conditions). Each modal calls requestOpen()/released() and
// closes itself when `active` becomes another modal's name.
QtObject {
    property string active: ""           // "" = none
    // chimes fire only on a FRESH open ("" → name) and a FULL close (name → "") —
    // carousel swaps (name → other name) stay silent by construction
    function requestOpen(name) { if (active === "") Sounds.play("summon"); active = name }
    function released(name)    { if (active === name) { active = ""; Sounds.play("eclipse") } }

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
}
