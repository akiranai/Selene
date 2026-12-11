pragma Singleton
import QtQuick
import "."

// Selene motion vocabulary — one heartbeat for the whole shell.
// Choreographed entrances/exits read their timing from here so every surface
// moves to the same rhythm and SeleneControl's speed knob governs everything.
// Naming: surfaces are SUMMONED (bloom with overshoot), they ECLIPSE on close
// (recede into the moon), and their contents RISE in staggered beats.
QtObject {
    // master switch + speed (mirrors Theme so call-sites need one symbol)
    readonly property bool on:   Config.animations
    readonly property real _spd: Config.animSpeed > 0 ? Config.animSpeed : 1.0

    // ── choreography ────────────────────────────────────────────────────────
    // beat: delay between staggered siblings (ring orbs, journal rows, clusters)
    readonly property int beat: Math.round(60 / _spd)
    // reveal(i): PauseAnimation/delay for the i-th sibling of a staggered group
    function reveal(i) { return on ? Math.round(i * beat) : 0 }

    // motionFeel: 0 = snappy (shorter), 1 = smooth (longer); 0.5 reproduces the base timings.
    readonly property real _feel: 0.6 + 0.8 * Config.motionFeel
    readonly property int summonDur:  Math.round(380 * _feel / _spd)  // disc open
    readonly property int eclipseDur: Math.round(240 * _feel / _spd)  // disc close
    readonly property int riseDur:    Math.round(420 * _feel / _spd)  // per-item staggered rise
    readonly property int glintDur:   Math.round(700 / _spd)          // sparkle flares / rim flash (feel-independent)

    readonly property int easeSummon:  Easing.OutBack
    readonly property int easeEclipse: Easing.InOutCubic
    readonly property int easeRise:    Easing.OutCubic
}
