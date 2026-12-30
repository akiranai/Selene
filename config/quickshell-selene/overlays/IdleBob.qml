import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import QtQuick

// Gentle idle float — nothing on a living disc should be frozen. A Translate
// transform that bobs ±amp px on a slow sine, phase-offset by index so siblings
// breathe out of step. `turn` is one SlowPhase of the host for all of them: an endless
// animation here drew the whole window at the monitor's rate, for 3 px in 5 seconds.
//
//   SlowPhase { id: bob; period: 4500; running: root.visible && Motion.on }
//   transform: IdleBob { phase: index; turn: bob.p }
Translate {
    property int  phase: 0         // item index — de-syncs siblings
    property real amp: 2
    property real turn: 0
    y: Motion.on ? Math.sin(2 * Math.PI * turn + phase * 1.7) * amp : 0
}
