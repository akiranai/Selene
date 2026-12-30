import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import QtQuick
import Quickshell

// Tonight's moon, the one that stands over the painted lake (shaders/lake-moon.frag): hanging free in the bar, in its brass ring in the
// middle of a clock, on a small dial of its own on the line round it. Also the workspaces, timers, day-moons of the calendar.
// Size via `size`. By default it shows tonight's phase; set autoPhase: false and feed `phase` for another day's.
Item {
    id: root
    property real size: 34                   // across the moon itself, or the hole it lies in (`bezel`)
    implicitWidth:  size
    implicitHeight: size

    property int    bezel: 0                // 0 free, 1 in its ring, 2 a small dial round it too
    property bool   autoPhase: true         // tonight's; false: the caller sets `phase`
    property bool   glow:      true          // the light round a free moon, breathing
    property bool   live:      true          // false → everything holds still (bar behind the lock)
    property real   pulse:     0             // 0..1 external music amplitude (bar sets it) — it shines brighter
    // from level to level it glides in the steps of the shared clock: music never rests, and an animation kept both bars at the full rate of the screen.
    // 112 ms: the animation said 130, but with several windows at 144 Hz Qt counts 6.94 ms for every 6
    property real   _lamp:     0
    property real   _from:     0
    property real   _to:       0
    property double _since:    0
    function _now() { var way = (Date.now() - _since) / 112, left = way >= 0 && way < 1 ? 1 - way : 0; return _to + (_from - _to) * left * left * left }
    onPulseChanged: { _from = _now(); _to = pulse; _since = Date.now() }
    Connections { target: Motion; enabled: root.live && root._lamp !== root.pulse; function onCalmTick() { root._lamp = root._now() } }
    property real   rise:      1             // 0..1 from the new moon to tonight's while a menu opens
    property double phase: autoPhase ? Painted.moon : 0      // 0 = new, 0.5 = full

    Image { id: ground; source: Quickshell.shellPath("assets/painted/moon-relief.png"); visible: false; smooth: true; mipmap: true }
    SlowPhase { id: breath; calm: true; period: Math.round(3600 / Math.max(0.25, Config.moonHaloSpeed)); running: root.glow && root.live && root.visible && root.bezel === 0 }

    // news: a gleam runs over it once, in the colour of what happened
    function glint(tint) { orb.news = tint || Theme.gold; gleam.restart() }
    NumberAnimation { id: gleam; target: orb; property: "flash"; from: 0; to: 1; duration: Motion.glintDur * 1.6; easing.type: Easing.InOutSine; onStopped: orb.flash = 0 }

    ShaderEffect {
        id: orb
        property real side: root.bezel > 1 ? 1.72 : root.bezel > 0 ? 1.06 : root.glow ? 1.7 : 1.06
        anchors.centerIn: parent; width: root.size * side; height: width
        fragmentShader: Quickshell.shellPath("shaders/lake-moon.frag.qsb")
        property var relief: ground
        property real phase: root.phase * root.rise
        Behavior on phase { enabled: Motion.on && root.rise >= 1; NumberAnimation { duration: Theme.durSlow; easing.type: Theme.ease } }
        property real bezel: root.bezel
        property real lamp: Config.moonPulse * (Motion.on ? root._lamp : root.pulse)
        property real glow: root.glow && root.bezel === 0 ? (0.72 + 0.28 * breath.wave) * Config.moonGlow / 0.22 * 0.60 : 0
        property real flash: 0
        property color news: Theme.gold
        property color aura: Config.changed("moonGlowColor") ? Config.moonGlowColor : Painted.sky[2]
        property color mid: Painted.tones[1]
        property color light: Painted.tones[2]
        property color glass: Painted.sky[0]
        property color haze: Painted.sky[2]
        property color low: Painted.sky[3]
        property color high: Painted.sky[4]
        property color gold: Theme.gold
        property color ink: Painted.ink
        property color sea: Painted.moonSea
        property color earth: Painted.moonEarth
    }
}
