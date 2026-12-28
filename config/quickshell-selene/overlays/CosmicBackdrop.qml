import QtQuick
import QtQuick.Window
import ".."   // shell-root module — Theme singleton for the palette-aware tint defaults

// CosmicBackdrop — animated nebula behind Selene surfaces (replaces the static
// SpaceBackdrop starfield). GPU-only fragment shader; pauses when driftSpeed is 0
// (the caller gates that on open-state + Config.animations, so it costs nothing
// while closed) and RESUMES from where it paused — the sky persists across menu
// switches. Tints are per-surface signature colours.
ShaderEffect {
    id: backdrop

    // ─── public knobs ───────────────────────────────────────────────
    property color tintPrimary: Theme.astral
    property color tintAccent:  Theme.magenta
    property color tintPrimaryFrom: Theme.astral  // outgoing tints during a carousel swap —
    property color tintAccentFrom:  Theme.magenta // the comet's front wipes from these to tint*
    property real  intensity:   0.85          // 0..1, fade nebula in/out
    property real  driftSpeed:  1.0           // 0 = static, 1 = normal, 2 = fast
    property real  starAmount:  1.0           // 0 = no procedural stars (Sky Chart), 1 = full
    property real  sweep:      -1.0           // carousel comet progress 0..1 (<0 = no comet)
    property real  sweepDir:    1.0           // carousel nav direction (+1 / -1)
    property real  sweepSeed:   0.0           // per-swap random seed (comet path / brightness)
    property vector2d skyOffset: Qt.vector2d(0, 0)  // workspace parallax + pointer drift (uv shift)
    property real  pulse:       0.0           // music bass amplitude 0..1 — nebula breathes
    property real  overlayMode: 0.0           // 1 = translucent over a sky.png decor image
    property real  sweepFlight: 0.85          // carousel comet flight duration (seconds)
    property real  starDensity: 1.0           // 0..2 — star-field crowding
    property real  meteorFreq:  1.0           // 0..2 — shooting-star frequency (0 = none)
    property real  nebulaDetail: 1.0          // 0.5..2 — cloud fineness (fBm scale)
    property real  heartSat:    0.55          // 0..1 — magenta spine strength
    property real  auroraAmt:   0.7           // 0..2 — aurora-ribbon strength (0 = none)
    property color auroraColor: Theme.aurora  // aurora curtain base tint (teal-green)
    property real  nebulaVibrance: 1.0        // 0..2 — master nebula colour saturation
    property real  vignetteAmt:  1.0          // 0..1 — centre-calm strength
    property real  auroraSpeed:  1.0          // 0..2 — aurora drift-speed multiplier
    property real  meteorBright: 1.0          // 0..2 — meteor brightness scale
    property real  meteorTrail:  1.0          // 0..2 — meteor tail-length scale
    property real  overlayStrength: 1.0       // 0..2 — nebula opacity over a sky image (overlay mode)
    // the hour of the night (SkyHours record fields, fed by SpaceBackdrop); hourOn 0 = today's sky
    property color hourTop: "black"
    property color hourHorizon: "black"
    property color hourGlow: "black"
    property real  hourGlowAmt: 0
    property real  hourWash: 0
    property real  hourStarAngle: 0
    property real  hourSmoke: 0
    property real  hourDip: 0
    property real  hourOn: 0

    // ─── animated time + resolution uniforms ────────────────────────
    property real iTime: 0
    property vector2d iResolution: Qt.vector2d(width, height)

    // per-session random seed — varies the shooting-star timeline between shell runs
    property real seed: 0
    Component.onCompleted: seed = Math.random() * 997.0

    // continuous PHASE clock — advances at driftSpeed so the shader never multiplies
    // accumulated time by the current speed (iTime * driftSpeed teleported the whole
    // cloud pattern whenever driftSpeed changed value — opacity gate, animSpeed,
    // gamesActive flips). Pauses while closed, RESUMES on open (never restarts).
    // Capped at Config.animFps (iTime advances by the CONSUMED real time, so the
    // drift speed is identical at any cap — lower fps only renders fewer frames).
    FrameAnimation {
        running: backdrop.visible && backdrop.driftSpeed > 0
                 && (backdrop.Window.window ? backdrop.Window.window.visible : false)   // not behind a closed panel
        property real acc: 0
        onRunningChanged: acc = 0
        onTriggered: {
            acc += frameTime
            if (acc + 0.0005 < 1 / (Motion.light ? 24 : Math.max(24, Config.animFps))) return
            backdrop.iTime += Math.min(acc, 0.1) * backdrop.driftSpeed
            acc = 0
        }
    }

    fragmentShader: Qt.resolvedUrl("../shaders/cosmic-backdrop.frag.qsb")
    blending: true

    Behavior on intensity { enabled: Motion.on; NumberAnimation { duration: Motion.pace(420); easing.type: Easing.OutCubic } }
}
