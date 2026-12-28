import "."
import QtQuick
import QtQuick.Window
import QtQuick.Effects

// Shared "deep space" backdrop — an animated cosmic nebula (CosmicBackdrop) behind
// every modal surface (Console, Launcher, Power menu, Calendar, Workspaces, Astrolabe,
// Météore, Settings, switcher, Sky Chart). Bind `opacity` to open-progress; set
// `tintPrimary`/`tintAccent` to the surface's signature colours. Set `stars:false` for
// surfaces that draw their own real stars (Sky Chart).
//
// Global look is user-controlled via Config (SeleneControl ▸ Surfaces ▸ Fond cosmique):
// enable, intensity, drift speed, procedural stars. When disabled, falls back to a flat
// deep-space gradient. Drift pauses while closed (opacity≈0) or when motion is off.
Item {
    id: bg
    anchors.fill: parent

    // per-surface signature tint (defaults: astral → magenta)
    property alias tintPrimary: nebula.tintPrimary
    property alias tintAccent:  nebula.tintAccent
    property alias tintPrimaryFrom: nebula.tintPrimaryFrom // outgoing tints — comet wipe origin
    property alias tintAccentFrom:  nebula.tintAccentFrom

    property alias sweep:       nebula.sweep      // carousel comet progress (<0 = none)
    property alias sweepDir:    nebula.sweepDir   // carousel nav direction (+1 / -1)
    property alias sweepSeed:   nebula.sweepSeed  // per-swap random seed
    property alias sweepFlight: nebula.sweepFlight // comet flight duration (s)
    property alias skyOffset:   nebula.skyOffset  // workspace parallax + pointer drift
    property alias pulse:       nebula.pulse      // music bass amplitude (nebula breathes)
    readonly property alias nebulaItem: nebula
    property bool  stars: true               // false → no procedural stars (Sky Chart)
    // the hour of the night this sky shows (a SkyHours record; null = no hour, today's sky)
    property var   hour: null
    readonly property var effHour: hour
    readonly property real hourOn: hour ? 1 : 0
    // dev/bench: "" = the configured picture, "none" = no picture, else an image path/url
    property string skyUrlOverride: ""
    // the aurora (AuroraLayer): off for the bench's without-aurora pass; the calm hole sits
    // around the surface's disc (centre in 0..1 of the sky, radius in sky heights)
    property bool  auroraOn: true
    property point calmCenter: Qt.point(0.5, 0.5)
    property real  calmRadius: 0.25
    // dev/bench: "" = the configured moon anchor, "none" = no moon, else "x,y,r" (image fractions)
    property string moonOverride: ""
    property real  driftScale: 1.0           // multiplies the nebula drift (the lock drifts at ⅓)
    property real  auroraScale: 1.0          // multiplies the hour's aurora (the screensaver: ×1.3)
    property real  intensityScale: 1.0       // multiplies the user intensity (screensaver boosts it)

    // static fallback when the nebula is disabled
    Rectangle {
        anchors.fill: parent
        visible: !Config.cosmicBackdrop
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.void_ }
            GradientStop { position: 1.0; color: Theme.midnight }
        }
    }

    // sky slot — a real image (decor sky.png or a user pick) under the procedural
    // layer; the shader switches to translucent overlay mode so its clouds, twinkle
    // and meteors live ON the image instead of covering it. `skyKind` selects which
    // configured sky this backdrop shows ("disc" default; lock/screensaver use "lock",
    // which follows the disc sky until a dedicated image is set).
    property string skyKind: "disc"
    readonly property string skyUrl: skyUrlOverride === "" ? Config.skyImage(skyKind)
                                   : skyUrlOverride === "none" ? ""
                                   : (skyUrlOverride.indexOf("://") > 0 ? skyUrlOverride : "file://" + skyUrlOverride)
    readonly property bool skyOn: skyUrl !== "" && Config.cosmicBackdrop
    Item {
        id: skyBox
        objectName: "skyBox"
        anchors.fill: parent
        anchors.margins: -24            // overscan so the living drift never exposes an edge
        visible: bg.skyOn
        // living sky — slow Ken-Burns breathe + gentle pointer parallax (toggleable).
        // Reference via `skyBox`, not `parent` — Animation/Translate objects are not Items,
        // their `parent` is not this Item and resolves undefined
        readonly property bool drifting: Config.skyDrift && !Motion.light && Motion.on && Config.animations && bg.skyOn
                                         && (Window.window ? Window.window.visible : false)   // not behind a closed panel
        // on the nebula's capped steps (Config.animFps): a free-running animation here would have the whole
        // window drawn at the screen's full rate, and the cap would save nothing
        property real t: 0
        readonly property real kb: 0.5 - 0.5 * Math.cos(Math.PI * t / 34)
        FrameAnimation {
            running: skyBox.drifting
            property real acc: 0
            onRunningChanged: acc = 0
            onTriggered: { acc += frameTime; if (acc + 0.0005 < 1 / Math.max(24, Config.animFps)) return; skyBox.t = (skyBox.t + Math.min(acc, 0.1)) % 68; acc = 0 }
        }
        scale: 1.02 + (drifting ? 0.05 * kb : 0)
        transform: Translate {
            x: skyBox.drifting ? -ModalState.parX * 6 : 0
            y: skyBox.drifting ? -ModalState.parY * 4 : 0
            Behavior on x { enabled: Motion.on; NumberAnimation { duration: 160 } }
            Behavior on y { enabled: Motion.on; NumberAnimation { duration: 160 } }
        }
        // the hour grades the picture (SkyHours: recolour, darken to `picture`, return the moon)
        layer.enabled: bg.skyOn && !!bg.effHour
        layer.smooth: true              // the layer is drawn through the breathe scale + parallax
        layer.effect: ShaderEffect {
            fragmentShader: Qt.resolvedUrl("../shaders/sky-grade.frag.qsb")
            // a fading-in hour (hourOn < 1) eases the grade from the untouched picture
            property color gradeTop:     bg.effHour ? bg.effHour.top : "black"
            property color gradeHorizon: bg.effHour ? bg.effHour.horizon : "black"
            property real  picture:      bg.effHour ? 1 - (1 - bg.effHour.picture) * bg.hourOn : 1
            property real  highlight:    bg.effHour ? bg.effHour.highlight : 1
            property real  gradeOn:      bg.effHour ? 1 : 0
            property real  dip:          bg.effHour ? (bg.effHour.dip || 0) : 0
        }
        // GIFs animate via AnimatedImage; static formats use plain Image
        Loader {
            id: skyPic
            anchors.fill: parent
            // blur (Settings ▸ Ciels) — softens busy photos so the UI reads cleanly
            layer.enabled: Config.skyBlur(bg.skyKind) > 0.005
            layer.effect: MultiEffect { blurEnabled: true; blur: Config.skyBlur(bg.skyKind); blurMax: 48 }
            sourceComponent: /\.gif(\?|$)/i.test(bg.skyUrl) ? skyGif : skyStill
        }
        Component {
            id: skyStill
            Image {
                source: bg.skyUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; smooth: true
                sourceSize.width: Math.min(3840, Math.max(2560, Math.ceil((bg.width + 48) * Screen.devicePixelRatio)))   // sharp on wide screens
            }
        }
        Component {
            id: skyGif
            AnimatedImage {
                source: bg.skyUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; smooth: true
                playing: Motion.on && !Effects.gamesActive && bg.skyOn
            }
        }
    }
    // user-adjustable tint over the sky image (Settings ▸ Surfaces ▸ Ciels) — darkens
    // or recolours a too-bright picked background. Sits under the nebula shader.
    Rectangle {
        anchors.fill: parent
        color: Config.skyTintColor(bg.skyKind)
        opacity: Config.skyTintAmount(bg.skyKind)
        visible: bg.skyOn && opacity > 0.005
    }

    // weather-reactive (Config.weatherReactive): the nebula's stars + brightness follow the live
    // sky — clear = full stars, fog/rain/storm = fewer & dimmer. WMO code from WeatherData.
    readonly property real wxStar: {
        if (!Config.weatherReactive) return 1.0
        var c = WeatherData.code
        if (c <= 3) return 1.0                                          // clear / partly cloudy
        if (c >= 95) return 0.2                                         // thunderstorm
        if (c >= 45 && c <= 48) return 0.3                              // fog
        if (c >= 71 && c <= 77) return 0.55                             // snow
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return 0.35   // rain / showers
        return 0.7                                                      // cloudy / other
    }
    readonly property real wxInt: {
        if (!Config.weatherReactive) return 1.0
        var c = WeatherData.code
        if (c <= 3) return 1.0
        if (c >= 95) return 0.7
        if (c >= 45) return 0.85
        return 0.92
    }

    CosmicBackdrop {
        id: nebula
        anchors.fill: parent
        visible: Config.cosmicBackdrop
        overlayMode: bg.skyUrl !== "" ? 1.0 : 0.0
        intensity:  Math.min(1, Config.cosmicIntensity * bg.wxInt * bg.intensityScale)
        // an hour's star level brightens the field as well as crowding it (sky chart: darkness as the feature)
        starAmount: (bg.stars && Config.cosmicStars) ? bg.wxStar * (bg.effHour ? 0.7 + 0.5 * bg.effHour.stars * bg.hourOn + 0.3 * (1 - bg.hourOn) : 1) : 0.0
        // gate the GPU animation on open-state + master motion switch; scale by both
        // the user's nebula-drift setting and the global animation-speed multiplier.
        driftSpeed: (bg.opacity > 0.02 && Config.animations && !Effects.gamesActive)
                    ? Config.cosmicDrift * Config.animSpeed * bg.driftScale : 0.0
        // hours SCALE the user's settings (meteors at 0 stay 0)
        starDensity:  Config.cosmicStarDensity * (bg.effHour ? bg.effHour.stars : 1)
        meteorFreq:   Config.cosmicMeteors * (bg.effHour ? bg.effHour.meteors : 1)
        nebulaDetail: Config.cosmicDetail
        heartSat:     Config.cosmicHeart
        auroraAmt:    Config.cosmicAurora
        auroraColor:  Config.cosmicAuroraColor
        nebulaVibrance: Config.cosmicVibrance
        vignetteAmt:  Config.cosmicVignette
        auroraSpeed:  Config.cosmicAuroraSpeed
        meteorBright: Config.cosmicMeteorBright
        meteorTrail:  Config.cosmicMeteorTrail
        // dark hours also dim the nebula over a picture, so it doesn't undo the grade
        overlayStrength: Config.cosmicOverlayStrength
                         * (bg.effHour ? 1 - bg.hourOn * 0.45 * (1 - Math.max(0, Math.min(1, (bg.effHour.picture - 0.25) / 0.15))) : 1)
        hourTop:       bg.effHour ? bg.effHour.top : "black"
        hourHorizon:   bg.effHour ? bg.effHour.horizon : "black"
        hourGlow:      bg.effHour ? bg.effHour.glow : "black"
        hourGlowAmt:   bg.effHour ? bg.effHour.glowAmt : 0
        hourWash:      bg.effHour ? (1 - bg.effHour.picture) * (bg.skyOn ? 0.35 : 0.9) : 0
        hourStarAngle: bg.effHour ? bg.effHour.starAngle : 0
        hourSmoke:     bg.effHour ? bg.effHour.smoke : 0
        hourDip:       bg.effHour ? (bg.effHour.dip || 0) : 0
        hourOn:        bg.effHour ? bg.hourOn : 0
    }

    // the picture's moon in this sky's own coordinates: the image is cropped to fill the
    // overscanned skyBox (PreserveAspectCrop) and breathes about its centre (Ken-Burns);
    // the pointer parallax (a few px) is ignored
    readonly property var moonAnchor: {
        var spec = moonOverride === "" ? Config.skyMoon(skyKind) : moonOverride === "none" ? "" : moonOverride
        var it = skyPic.item
        if (!spec || !skyOn || !it || it.implicitWidth <= 0 || it.implicitHeight <= 0 || width <= 0 || height <= 0) return null
        var v = spec.split(",").map(Number)
        if (v.length !== 3 || v.some(isNaN)) return null
        var bw = skyBox.width, bh = skyBox.height
        var k = Math.max(bw / it.implicitWidth, bh / it.implicitHeight)
        var pw = it.implicitWidth * k, ph = it.implicitHeight * k
        var sc = skyBox.scale
        var bx = (v[0] * pw - (pw - bw) / 2 - bw / 2) * sc + bw / 2 + skyBox.x
        var by = (v[1] * ph - (ph - bh) / 2 - bh / 2) * sc + bh / 2 + skyBox.y
        return { x: bx / width, y: by / height, r: v[2] * ph * sc / height }
    }

    // the hour's aurora — pure added light over the nebula (a fading-in hour eases it in)
    AuroraLayer {
        anchors.fill: parent
        visible: active && bg.auroraOn && Config.cosmicBackdrop && bg.opacity > 0.02
        opacity: bg.hourOn
        scale_: bg.auroraScale
        hour: bg.effHour
        iTime: nebula.iTime
        calmCenter: bg.calmCenter
        calmRadius: bg.calmRadius
        moonOn: !!bg.moonAnchor
        moon: bg.moonAnchor ? Qt.point(bg.moonAnchor.x, bg.moonAnchor.y) : Qt.point(0.8, 0.22)
        moonRadius: bg.moonAnchor ? bg.moonAnchor.r : 0.12
    }
}
