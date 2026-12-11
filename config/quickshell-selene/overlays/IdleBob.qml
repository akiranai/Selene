import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import QtQuick

// Gentle idle float — nothing on a living disc should be frozen. A Translate
// transform that bobs ±amp px on a slow sine, phase-offset by index so siblings
// breathe out of step. Costs nothing when `active` is false (host binds it to
// the surface being visible).
//
//   transform: IdleBob { phase: index; active: root.visible }
Translate {
    id: root
    property int  phase: 0         // item index — de-syncs siblings
    property real amp: 2
    property int  period: 5200
    property bool active: true
    property real t: 0
    y: active && Motion.on ? Math.sin(t + phase * 1.7) * amp : 0
    NumberAnimation on t {
        from: 0; to: 6.2831853
        duration: root.period
        loops: Animation.Infinite
        running: root.active && Motion.on
    }
}
