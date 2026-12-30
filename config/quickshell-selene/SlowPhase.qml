import QtQuick
import "."

// SlowPhase — a phase for slow ambient loops (halos, twinkles, drifting light), stepped by
// Motion's shared ambient clock instead of the display. A `NumberAnimation … Infinite` redraws
// its whole window at the monitor's refresh rate for as long as it runs; on the always-visible
// bar that was ~20% of a core for motion nobody can see at 144 Hz. Anything that never stops
// belongs here; anything that starts and ends (opens, hovers, flares) keeps a real animation.
//
//   SlowPhase { id: breath; period: 3600; running: root.glow }
//   scale: 1 + 0.12 * breath.wave
//
// The phase accumulates, so changing `period` or `rate` never makes the motion jump.
QtObject {
    id: root
    property bool running: true
    property bool calm: false                        // true: no quicker steps while a menu is open
    property int  period: 4000                       // ms per turn
    property real rate: 1000 / Math.max(1, period)   // turns per second
    property bool wrap: true                         // false: keep counting (a shader's clock)
    property real p: 0                               // position, 0..1 when wrapped
    readonly property real wave: 0.5 - 0.5 * Math.cos(2 * Math.PI * p)   // 0 → 1 → 0, eased like InOutSine

    function _step(dt) {
        var n = root.p + dt * root.rate
        root.p = root.wrap ? n - Math.floor(n) : n
    }
    property Connections _clock: Connections {
        target: Motion
        enabled: root.running && !root.calm
        function onAmbientTick(dt) { root._step(dt) }
    }
    property Connections _slow: Connections {
        target: Motion
        enabled: root.running && root.calm
        function onCalmTick(dt) { root._step(dt) }
    }
}
