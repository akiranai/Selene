import QtQuick

// Per-item entrance stagger — the Astrolabe cardP pattern, shareable.
// Drop one inside a Repeater delegate, feed it the host's summon clock and the
// item index; bind the item's opacity/scale/translate to `p` (0..1, cubic-out).
//
//   Cascade { id: cas; index: model.index; progress: root.prog }
//   opacity: cas.p
//   transform: Translate { x: (1 - cas.p) * -8 }
//
// With reduced motion the hosts snap prog to 1 → p is 1 instantly, so items
// never get stuck dim. `lead`/`beat`/`span` are fractions of the host clock.
QtObject {
    id: root
    property int  index: 0
    property real progress: 0      // host's 0..1 summon clock (prog)
    property real lead: 0.10       // clock fraction before the first item starts
    property real beat: 0.05       // per-index stagger
    property real span: 0.45       // each item's reveal window
    readonly property real p: {
        var t = Math.max(0, Math.min(1, (progress - lead - index * beat) / span))
        return 1 - Math.pow(1 - t, 3)
    }
}
