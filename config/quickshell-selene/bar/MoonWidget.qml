import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import QtQuick

// Lunar phase widget — painted lunar surface (assets/moon-surface.png) lit by the
// moon-phase fragment shader (shaders/moon-phase.frag) for a soft, sphere-correct
// terminator, warm lit side, cool earthshine shadow and a gentle bloom.
// Shared by the bar (size 46), the Console orrery (78), Power menu, Calendar and Sky Chart.
// Size via `size`. By default it computes the live phase; set autoPhase:false and feed
// `phase` for per-date instances (calendar day-moons, sky marker).
Item {
    id: root
    property real size: 34
    implicitWidth:  size
    implicitHeight: size

    // ── phase ───────────────────────────────────────────────────────────
    property bool   autoPhase: true         // compute live phase (bar/console); false → caller sets `phase`
    property bool   glow:      true          // breathing halo ring + shader bloom
    property bool   sparkle:   true          // orbiting sparkle dot
    property real   pulse:     0             // 0..1 external music amplitude (bar sets it) — swells halo + bloom
    Behavior on pulse { enabled: Motion.on; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    property double synodic:  29.53058867
    property double knownNew: 2451550.1      // JD of a known new moon (2000-01-06)
    property double jd:       0
    property double phase:    0              // 0 = new, 0.5 = full
    property double illum:    0              // 0..1
    property string phaseName: ""

    function recompute() {
        var now = new Date()
        jd = (now.getTime() / 86400000.0) + 2440587.5
        var age = ((jd - knownNew) % synodic + synodic) % synodic
        phase = age / synodic
        illum = (1 - Math.cos(2 * Math.PI * phase)) / 2
        var names = [Config.t("bar.moonNew"), Config.t("bar.moonWaxingCrescent"), Config.t("bar.moonFirstQuarter"), Config.t("bar.moonWaxingGibbous"),
                     Config.t("bar.moonFull"), Config.t("bar.moonWaningGibbous"), Config.t("bar.moonLastQuarter"), Config.t("bar.moonWaningCrescent")]
        phaseName = names[Math.floor((phase * 8) + 0.5) % 8]
    }
    Component.onCompleted: if (autoPhase) recompute()
    Timer { interval: 1800000; running: root.autoPhase; repeat: true; onTriggered: root.recompute() }

    // ── breathing halo ring (rune ring) — gated by `glow` ──────────────────
    Rectangle {
        id: halo
        visible: root.glow
        anchors.centerIn: parent
        width: root.size + 10; height: width; radius: width / 2
        antialiasing: true
        color: "transparent"
        border.color: Theme.tint(Theme.moonstone, 1.0)
        border.width: Math.max(1, root.size * 0.045)
        z: -1
        transformOrigin: Item.Center
        // music swell rides on top of the breathing scale (intensity via moonPulse)
        readonly property int breatheDur: Math.round(1800 / Math.max(0.25, Config.moonHaloSpeed))
        transform: Scale { origin.x: halo.width / 2; origin.y: halo.height / 2
                           xScale: 1 + 0.22 * Config.moonPulse * root.pulse; yScale: 1 + 0.22 * Config.moonPulse * root.pulse }
        SequentialAnimation on scale {
            running: root.glow; loops: Animation.Infinite
            NumberAnimation { to: 1.12; duration: halo.breatheDur; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0;  duration: halo.breatheDur; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on opacity {
            running: root.glow; loops: Animation.Infinite
            NumberAnimation { to: 0.7;  duration: halo.breatheDur; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.35; duration: halo.breatheDur; easing.type: Easing.InOutSine }
        }
    }

    // painted lunar albedo — a live texture provider for the shader (kept off-screen)
    Image {
        id: tex
        source: Qt.resolvedUrl("../assets/moon-surface.png")
        visible: false
        smooth: true; mipmap: true
        sourceSize.width: 512; sourceSize.height: 512
    }

    // ── lunar disc: painted surface + phase shader ─────────────────────────
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/moon-phase.frag.qsb")
        blending: true
        // Supersample the disc: the edge is drawn by the fragment shader (MSAA can't AA it),
        // so render this quad to a 2× layer and smooth-downscale. The disc is inscribed in the
        // item bounds, so layering here clips nothing (unlike layering the root, where the
        // halo/sparkle overflow the bounds).
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * 2), Math.round(height * 2))
        property variant source: tex
        property real phase: root.phase
        property real softness: 0.06                                   // terminator penumbra (crisper)
        property real limb: 0.32                                       // limb darkening
        property real glowStrength: (root.glow ? Config.moonGlow : 0.0) + 0.5 * Config.moonPulse * root.pulse   // outer bloom (swells with music)
        // Duotone in the Selene palette; the maria/earthshine/glow tones are user-tunable
        // (Config, warmed defaults). highlands → moonstone (tracks the active scheme).
        property color _maria: Config.moonMaria
        property color _earth: Config.moonEarthshine
        property color _glowC: Config.moonGlowColor
        property vector3d litWarm:    Qt.vector3d(Theme.moonstone.r, Theme.moonstone.g, Theme.moonstone.b)  // highlands (cool ivory)
        property vector3d litLow:     Qt.vector3d(_maria.r, _maria.g, _maria.b)   // maria (lavender/astral)
        property vector3d shadowCool: Qt.vector3d(_earth.r, _earth.g, _earth.b)   // earthshine (deep astral/navy)
        property vector3d glowColor:  Qt.vector3d(_glowC.r, _glowC.g, _glowC.b)   // lavender bloom
        Behavior on phase { NumberAnimation { duration: Theme.durSlow; easing.type: Theme.ease } }
    }

    // ── event glint — one-shot flare ring (new notification, hour chime…) ──
    function glint(tint) { glintRing.border.color = tint || Theme.gold; glintAnim.restart() }
    Rectangle {
        id: glintRing
        anchors.centerIn: parent
        width: root.size; height: width; radius: width / 2
        antialiasing: true
        color: "transparent"
        border.color: Theme.gold
        border.width: Math.max(1, root.size * 0.04)
        opacity: 0
        z: 3
    }
    ParallelAnimation {
        id: glintAnim
        // peak scale caps the ring radius at 23×1.26 ≈ 29 px — the moon centre sits 30 px
        // below the SCREEN's top edge, so a bigger flare (the old 1.9 → 43.7 px) gets
        // hard-cropped by the surface/screen boundary mid-animation
        NumberAnimation { target: glintRing; property: "scale";   from: 0.8; to: 1.26; duration: Motion.glintDur; easing.type: Easing.OutCubic }
        NumberAnimation { target: glintRing; property: "opacity"; from: 0.9; to: 0;   duration: Motion.glintDur; easing.type: Easing.InQuad }
    }

    // ── orbital sparkle — gated by `sparkle` ───────────────────────────────
    Item {
        id: sparkleOrbit
        visible: root.sparkle
        anchors.centerIn: parent
        width: root.size + 16; height: width
        z: 2
        RotationAnimator on rotation {
            from: 0; to: 360; duration: 16000
            loops: Animation.Infinite; running: root.sparkle
        }
        Rectangle {
            width: 3; height: 3; radius: 1.5
            antialiasing: true
            color: Theme.crystalEdge; opacity: 0.85
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
        }
    }
}
