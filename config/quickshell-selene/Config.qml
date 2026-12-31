pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "paint-logic.js" as Paint

// Selene user preferences. Single source of truth backed by
// ~/.config/selene/selene.json, watched live via FileView so external edits
// hot-reload into the shell. SeleneControl mutates these and calls save().
// Theme and the effect overlays bind to the aliases below.
QtObject {
    id: root

    // ── exposed values (read across the shell) ──────────────────────────
    property alias accent:        data.accent          // active accent (default gold)
    property alias fontSerif:     data.fontSerif       // serif family (titles) — Theme reads this
    property alias fontSans:      data.fontSans        // sans family (body) — Theme reads this
    property alias fontMono:      data.fontMono        // mono family (clock/numbers) — Theme reads this
    property alias wallpaper:     data.wallpaper       // last-applied wallpaper filename (global default — lockscreen, fallback)
    property alias wallpapersByScreen: data.wallpapersByScreen  // { "<output>": "<abs path>" } per-monitor overrides; "we:<id>" = Wallpaper Engine live wallpaper
    property alias liveWallpaperFps:   data.liveWallpaperFps    // fps cap for linux-wallpaperengine live wallpapers
    property alias liveWallpaperEnabled: data.liveWallpaperEnabled // master switch for Wallpaper Engine live wallpapers
    property alias liveWallpaperAudio: data.liveWallpaperAudio   // let scene wallpapers play sound (drops --silent)
    property alias liveWallpaperScale: data.liveWallpaperScale   // scaling mode: default | fill | fit | stretch
    property alias liveWallpaperVolume: data.liveWallpaperVolume // scene sound volume 0-100 (when audio is on)
    property alias liveWallpaperMouse: data.liveWallpaperMouse   // scene reacts to the pointer (--disable-mouse when off)
    property alias liveWallpaperParallax: data.liveWallpaperParallax // scene parallax (--disable-parallax when off)
    property alias liveWallpaperParticles: data.liveWallpaperParticles // scene particles (--disable-particles when off)
    property alias liveWallpaperPause: data.liveWallpaperPause   // fullscreen pause: always | active | never
    property alias liveWallpaperProps: data.liveWallpaperProps   // per-wallpaper --set-property values { "<id>": { name: value } }
    property alias liveWallpaperByScreen: data.liveWallpaperByScreen // what one screen has of its own { "<out>": { fps, audio, … } }
    property alias palettes:      data.palettes        // saved named palettes [{name,mode,accent,swatches,tokens}]
    property alias activePalette:  data.activePalette  // name of the applied palette ("" = built-in defaults)
    property alias paletteTokens:  data.paletteTokens  // applied theme-token overrides { "<token>": "#hex" } (empty = defaults)
    property alias barClock24:    data.barClock24      // 24-hour clock (else 12-hour with AM/PM)
    property alias paletteWebDefault: data.paletteWebDefault  // command-palette `?` default engine key
    property alias paletteFileRoot:   data.paletteFileRoot    // command-palette `/` file-search root
    property alias carouselDuration:  data.carouselDuration   // carousel transition duration (ms)
    property alias fontScale:     data.fontScale       // console/text scale (the settings-driven size)
    property alias uiLocale:      data.uiLocale        // UI language — picks ~/.config/selene/lexicon.<uiLocale>.json (see t())
    property alias uiScrollSpeed: data.uiScrollSpeed   // wheel-scroll multiplier in Settings (contentY moves angleDelta×this)
    property alias assetVersion:  data.assetVersion    // cache-bust counter for palette-themed assets (see assetUrl)
    property alias themedAssetsReady: data.themedAssetsReady  // true once a palette regen has produced ~/.config/selene/themed-assets
    property alias animations:    data.animations      // master motion switch
    property alias effectsExclusions: data.effectsExclusions // appIds that keep effects alive while fullscreen (substring match)
    property alias animSpeed:     data.animSpeed       // animation speed multiplier (0.5–2×)
    property alias animFps:       data.animFps         // hand-rolled animation clock rate (24–144)
    property alias uiSounds:      data.uiSounds        // sounds (Sounds.qml)
    property alias uiSoundVolume: data.uiSoundVolume   // chime volume 0..1
    property alias cursorSize:         data.cursorSize         // pointer size in px (setcursor live; env at login)
    property alias cursorLook:         data.cursorLook         // the pointer: "aurora" | "golden" (scripts/pointer-theme.py)
    property alias cursorLightColor:   data.cursorLightColor   // aurora: the light along its edge ("" = the northern light of the palette)
    property alias cursorLightColor2:  data.cursorLightColor2  // and its other end
    property alias cursorBodyColor:    data.cursorBodyColor    // golden: its colour ("" = the palette's gold)
    property alias cursorOutlineColor: data.cursorOutlineColor // golden: its outline ("" = the palette's midnight)
    property alias cursorTrail:   data.cursorTrail     // braided cursor trail overlay
    property alias cursorTrailStyle: data.cursorTrailStyle // "season", or one of kinds.cursorTrailStyle (overlays/trails)
    property alias cursorTrailYear: data.cursorTrailYear // which trail a season has, where it is not the usual one { spring|summer|autumn|winter: kind }
    property alias cursorTrailTint: data.cursorTrailTint // its colours: "palette", "own" (the two below), "sky" (northern light: as the real one). Braid and comet always have the two below
    property alias cursorTrailColor: data.cursorTrailColor // the first of one's own (hex)
    property alias cursorTrailColor2: data.cursorTrailColor2 // and the second ("" = only one)
    property alias cursorTrailSize: data.cursorTrailSize   // 1 = as it was drawn
    property alias cursorTrailStay: data.cursorTrailStay   // how long it stays, 1 = as it was made
    property alias cursorTrailLight: data.cursorTrailLight // how strong it is 0..1
    property alias cursorTrailQuick: data.cursorTrailQuick // only behind quick movements
    property alias trailPetalsMany:  data.trailPetalsMany  // petals: how many, 1 = as they were made
    property alias trailPetalsWind:  data.trailPetalsWind  // "none" | "light" | "real" (the wind outside)
    property alias trailPetalsShape: data.trailPetalsShape // "petal" | "flower" | "leaf"
    property alias trailFliesMany:   data.trailFliesMany   // fireflies: 3..8
    property alias trailFliesFar:    data.trailFliesFar    // how far from the pointer they fly, 1 = as they were made
    property alias trailFliesStay:   data.trailFliesStay   // how long the last one stays when it rests (s)
    property alias trailMistThick:   data.trailMistThick   // mist: from a thin veil to thick smoke, 1 = as it was made
    property alias trailMistCurls:   data.trailMistCurls   // 0 calm .. 1 full of curls
    property alias trailMistRise:    data.trailMistRise    // "still" | "breath" | "rises"
    property alias trailNorthHigh:   data.trailNorthHigh   // northern light: how high it stands, 1 = as it was made
    property alias trailNorthLively: data.trailNorthLively // how lively it is
    property alias trailNorthStars:  data.trailNorthStars  // stars in it
    property alias trailTwigFlowers: data.trailTwigFlowers // twig: how many blossoms (leaves), 1 = as it was made
    property alias trailTwigSide:    data.trailTwigSide    // how many side twigs
    property alias trailTwigYear:    data.trailTwigYear    // blossom, green leaves, red leaves, bare with frost: by the calendar
    property alias cursorClick:      data.cursorClick      // what a click leaves: "none" | "petals" | "sparks" | "ring"
    property alias cursorDustMany:   data.cursorDustMany   // shaken: how much falls from it, 1 = as it was made
    property alias cursorDustKind:   data.cursorDustKind   // "stars" | "season"
    property alias cursorSmoke:   data.cursorSmoke     // braid: how much smoke, comet: how much dust 0..1
    property alias cursorShake:   data.cursorShake     // plugin shake-to-magnify
    property alias cursorStrands: data.cursorStrands   // braid strand count (3 | 4)
    property alias cursorDynMode:      data.cursorDynMode      // dynamic-cursors mode: rotate|tilt|stretch|none
    property alias cursorRotateLength: data.cursorRotateLength // rotate: simulated stick length (px)
    property alias cursorTiltFull:     data.cursorTiltFull     // tilt: full tilt angle per side (°)
    property alias cursorTiltLimit:    data.cursorTiltLimit    // tilt: speed for full tilt (px/s)
    property alias cursorStretchLimit: data.cursorStretchLimit // stretch: speed for full stretch (px/s)
    property alias fxWay:         data.fxWay           // window effects (hyprimate): season (petals, fireflies, leaves, northern light) | each (another one every time) | one (the two below) | none
    property alias fxVisits:      data.fxVisits        // fxWay "season": about one window in ten plays an effect that has no season (Effects.fxGuests)
    property alias fxOpenEffect:  data.fxOpenEffect    // fxWay "one", opening: one of Effects.fxAll | none
    property alias fxCloseEffect: data.fxCloseEffect   // the same for closing
    property alias fxOpenMs:      data.fxOpenMs        // window-open effect duration (ms)
    property alias fxCloseMs:     data.fxCloseMs       // window-close effect duration (ms)
    property alias fxThemeColors: data.fxThemeColors   // tint window effects with the live palette
    property alias blurStyle:     data.blurStyle       // Hyprland 0.57 decoration.blur.variant (kawase = classic)
    property alias windowGlow:    data.windowGlow      // native 0.57 glow instead of the shadow-faked halo
    property alias windowWobble:  data.windowWobble    // native 0.57 jelly windows while dragging
    property alias barTray:       data.barTray         // system tray cluster
    property alias barEthernet:   data.barEthernet     // ethernet status icon
    property alias barWeather:    data.barWeather      // temperature readout
    property alias weatherPlace:  data.weatherPlace    // display name of the weather location
    property alias weatherLat:    data.weatherLat      // latitude  (Open-Meteo)
    property alias weatherLon:    data.weatherLon      // longitude (Open-Meteo)
    property alias weatherUnit:   data.weatherUnit     // celsius | fahrenheit
    property alias barClockSeconds: data.barClockSeconds  // show seconds in the clock
    property alias dnd:           data.dnd             // do-not-disturb (suppress toasts)
    property alias notifScale:    data.notifScale      // toast lifetime multiplier
    property alias brightTrim:    data.brightTrim      // per screen: { "DP-2": -15 } around the common level
    property alias brightAuto:    data.brightAuto      // brightDay after sunrise, brightNight after sunset
    property alias brightDay:     data.brightDay
    property alias brightNight:   data.brightNight
    property alias brightPart:    data.brightPart      // which of the two was applied last
    property alias idleSuspendMin: data.idleSuspendMin // suspend after this long idle (0 = never) — apply-idle.sh
    property alias focusMin:      data.focusMin        // focus sessions: work, break (a long one is three breaks)
    property alias focusBreakMin: data.focusBreakMin
    property alias focusQuiet:    data.focusQuiet      // no toasts while focusing
    property alias wallFavs:      data.wallFavs        // [{path, palette}] — see WallpaperState
    property alias wallAuto:      data.wallAuto        // off | hours (dawn, day, dusk, night) | turn (the favourites)
    property alias wallHours:     data.wallHours       // { dawn, day, dusk, night } → wallpaper
    property alias wallEvery:     data.wallEvery       // minutes between two favourites
    property alias wallLast:      data.wallLast
    property alias wallPart:      data.wallPart
    property alias wallTransition: data.wallTransition // moonrise | aurora | stardust | comet | surprise | fade
    property alias screenFilter:  data.screenFilter    // "" or a filter of ScreenFilter.qml
    property alias panelAlpha:    data.panelAlpha      // how solid panels and the bar are
    property alias barAlpha:      data.barAlpha
    property alias welcomed:      data.welcomed        // the welcome disc has been shown
    property alias notifRules:    data.notifRules      // per-app: { "discord": { mode, secs, keep } } — notif-logic.js
    property alias notifHistoryDays: data.notifHistoryDays // history kept on disk this long (0 = memory only)
    property alias notifGroup:    data.notifGroup      // collapse concurrent toasts from the same app
    property alias dndUntil:      data.dndUntil        // DND auto-expiry epoch ms (0 = none)
    property alias dndSchedule:   data.dndSchedule     // nightly auto-DND window enabled
    property alias dndStart:      data.dndStart        // nightly DND window start "HH:MM"
    property alias dndEnd:        data.dndEnd          // nightly DND window end "HH:MM"
    property alias nightMode:     data.nightMode       // night-light mode: off | manual | auto | custom
    property alias nightTemp:     data.nightTemp       // night-light colour temperature (K)
    property alias nightStart:    data.nightStart      // custom night-light window start "HH:MM"
    property alias nightEnd:      data.nightEnd        // custom night-light window end "HH:MM"
    property alias recordFps:     data.recordFps       // screen-recording frame rate
    property alias recordAudio:   data.recordAudio     // capture system audio while recording
    property alias recordMic:     data.recordMic       // … and the microphone (recordings and replays)
    property alias audioFollowBt: data.audioFollowBt   // Bluetooth headphones take the sound when they connect
    property alias recordTarget:  data.recordTarget    // recording target: focused | all | region
    property alias menuScales:    data.menuScales      // per-menu UI scale { "<menu key>": <real> } — 1.0 = native (see Theme.menuScale)
    property alias cosmicBackdrop:  data.cosmicBackdrop   // a scene behind the menus (else a plain dark ground)
    property alias cosmicAuroraColor: data.cosmicAuroraColor // colour of the northern light (hex)
    property alias moonGlow:        data.moonGlow          // moon outer-bloom strength 0..1
    property alias moonHaloSpeed:   data.moonHaloSpeed     // moon halo breathing speed 0.5..2
    property alias moonPulse:       data.moonPulse         // moon music-reactivity intensity 0..2
    property alias moonMaria:       data.moonMaria         // moon dark-maria tone (hex)
    property alias moonEarthshine:  data.moonEarthshine    // moon earthshine/shadow tone (hex)
    property alias moonGlowColor:   data.moonGlowColor     // moon glow-bloom tone (hex)
    property alias barSheenSpeed:   data.barSheenSpeed     // bar sheen drift speed 0..2
    property alias motionFeel:      data.motionFeel        // motion character 0 (snappy) .. 1 (smooth)
    property alias barPulse:        data.barPulse          // bar moon pulses with music (persistent low-rate cava)
    property alias barSheen:        data.barSheen          // drifting aurora sheen over the bar frost 0..1
    property alias consoleCava:   data.consoleCava     // sound-reactive waveform in the Console
    property alias consoleAlbumArt: data.consoleAlbumArt // tint the Console aura by the current track's cover art
    property alias consoleParticles: data.consoleParticles // beat-flare + particle trails in the Console
    property alias lunaison:        data.lunaison        // moon-phase auto-accent (off by default; manual palette wins)
    // ── SkyChart / SkyData astronomy ──
    property alias skychartPrecession:    data.skychartPrecession    // precess the J2000 star catalogue to the epoch of date
    property alias skychartStereographic: data.skychartStereographic // true stereographic dome projection (else zenith-equidistant)
    property alias skychartBortle:        data.skychartBortle        // local light-pollution Bortle class 1–9 (drives the horizon glow)
    property alias skychartFaintStars:    data.skychartFaintStars    // anonymous BSC5 fill-in stars (Canvas layer)
    // ── Astrolabe system-monitor surface ──
    property alias astrolabeModules:     data.astrolabeModules     // { cpu/ram/swap/net/disk/temp/gpu/bat : bool } card enable map
    property alias astrolabeRefresh:     data.astrolabeRefresh     // telemetry poll interval, seconds (0.5 | 1 | 2 | 5)
    property alias astrolabeTopCount:    data.astrolabeTopCount    // # processes in the activity panel (3 | 5 | 8 | 10)
    property alias astrolabeTopSort:     data.astrolabeTopSort     // activity panel sort: cpu | mem
    property alias astrolabeTempUnit:    data.astrolabeTempUnit    // celsius | fahrenheit
    property alias astrolabeColorLoad:   data.astrolabeColorLoad   // colour GPU/network by utilisation (else flat)
    property alias astrolabeActivity:    data.astrolabeActivity    // central activity (top-process) panel
    property alias astrolabeHideBattery: data.astrolabeHideBattery // hide the BAT card when no battery present
    property alias screensaver:   data.screensaver     // idle screensaver enabled
    property alias idleGameHold:  data.idleGameHold    // no screensaver, lock or screen off while a game is in front
    property alias saverScene:    data.saverScene      // what it shows: "windows" (the open ones orbit the moon) | "night" (the painted night of the lock screen)
    property alias idleScreensaverMin: data.idleScreensaverMin
    property alias idleLockMin:        data.idleLockMin
    property alias idleDpmsMin:        data.idleDpmsMin
    property alias appUsage:      data.appUsage        // launcher recents: id → { n: launches, t: lastEpochMs }
    property alias appFavorites:  data.appFavorites    // launcher pinned app ids (ordered)
    property alias clipboardPins: data.clipboardPins   // clipboard pinned entries (text, newest first)
    property alias clipboardPics: data.clipboardPics   // pinned pictures: [{ file, id, text }] (scripts/clip.sh keeps the files)
    property alias pasteDirect:   data.pasteDirect     // Enter in the clipboard and glyph pickers also pastes (Shift+Enter: the other way)
    property alias fileHidden:    data.fileHidden      // the launcher's file search looks at hidden files too
    property alias glyphRecents:  data.glyphRecents    // glyphs and emoji used last
    property alias glyphTone:     data.glyphTone       // emoji skin tone, 0 (none) to 5
    property alias calcHistory:   data.calcHistory     // launcher sums kept: [{ q, r }]
    property alias colourHistory: data.colourHistory   // colours picked last, "#RRGGBB"
    property alias lockFingerprint:  data.lockFingerprint  // an enrolled finger also unlocks
    property alias deviceBattery:    data.deviceBattery    // wireless mouse, keyboard…: level in the bar, low warnings
    property alias batteryLight:     data.batteryLight     // on battery: slower bar motion, live wallpaper paused
    property alias lightScenes:      data.lightScenes      // painted scenes drawn smaller and in calmer steps, for a small graphics chip (Lighter.qml)
    property alias menuIcons:        data.menuIcons        // apps in the launcher: "colour" | "silver" (colour only when chosen)
    property alias clockOpening:     data.clockOpening     // how the clock opens: "both" (starlight, now and then an eclipse) | "starlight" | "eclipse"
    property alias menuScene:        data.menuScene        // behind the menus: "lake" (painted, seen from above) | "picture" (own)
    property alias menuPicture:      data.menuPicture      // the own picture: absolute path
    property alias menuPictureBright: data.menuPictureBright // its brightness 0.4–1.6
    property alias lockScene:        data.lockScene        // lock-screen background: "tree" (painted night) | "picture" (own)
    property alias lockSeason:       data.lockSeason       // the painted tree: "turn" (through the year while you watch) | "year" (the calendar) | "blossom"
    property alias lockWeather:      data.lockWeather      // the real weather in the painted scene
    property alias lockFireflies:    data.lockFireflies    // fireflies that follow the music
    property alias lockSurprises:    data.lockSurprises    // now and then a shooting star, a heron
    property alias lockPicture:      data.lockPicture      // the own picture: absolute path
    property alias lockChibi:        data.lockChibi        // lock-screen centerpiece: absolute path to a chibi GIF/PNG ("" = none)
    property alias switcherShow:     data.switcherShow     // Alt-Tab: long opening at the first use after login
    property alias lockBackdropBright: data.lockBackdropBright  // lock-screen background brightness 0.4–1.6
    property alias barShape:         data.barShape         // "line" (default) | "panes": the bar on three panes of glass
    property alias barNet:           data.barNet           // bar net-rate pill (↓/↑ + IP on hover)
    property alias barClaude:        data.barClaude        // bar marks for the Claude sessions on this PC
    property alias barHidden:        data.barHidden        // bar mark while windows are tucked away
    property alias barDrives:        data.barDrives        // USB drives: a notice, and a bar mark while one is in
    property alias replayOn:         data.replayOn         // keep the last seconds of a game in memory
    property alias replaySeconds:    data.replaySeconds
    property alias barSync:          data.barSync          // bar SeleneSync RGB pill (effect + play/brightness)
    property alias meteoreAurora:    data.meteoreAurora    // Météore: aurora Kp pane beside the disc
    property alias astrolabeHistory: data.astrolabeHistory // 24h background sampler (1 échantillon/min)
    property alias ddcBuses:      data.ddcBuses         // /dev/i2c-* buses for external-monitor brightness (per-machine)

    // ── every key of selene.json with the value of a fresh install ─────────
    component Store: JsonAdapter {
        property string accent: "#e2b96a"
        property string fontSerif: "DM Serif Display"
        property string fontSans:  "DM Sans"
        property string fontMono:  "Space Grotesk"
        property string wallpaper: ""
        property var    wallpapersByScreen: ({})   // output name → absolute image path (or "we:<id>" for a live wallpaper)
        property int    liveWallpaperFps: 30        // fps cap for Wallpaper Engine live wallpapers (linux-wallpaperengine)
        property bool   liveWallpaperEnabled: true  // master switch for Wallpaper Engine live wallpapers
        property bool   liveWallpaperAudio: false   // let scene wallpapers play sound (drops --silent)
        property string liveWallpaperScale: "default" // lwe --scaling: default | fill | fit | stretch
        property int    liveWallpaperVolume: 15     // lwe --volume (0-100), only when audio is on
        property bool   liveWallpaperMouse: true    // pointer interaction (--disable-mouse when false)
        property bool   liveWallpaperParallax: true // parallax (--disable-parallax when false)
        property bool   liveWallpaperParticles: true // particles (--disable-particles when false)
        property string liveWallpaperPause: "always" // fullscreen pause: always | active (only active window) | never
        property var    liveWallpaperProps: ({})    // { "<workshopId>": { "<prop>": "<value>" } } → --set-property
        property var    liveWallpaperByScreen: ({}) // per-output overrides { "<out>": { fps, scale, audio, volume, mouse, parallax, particles, pause } } (else the globals above)
        property var    palettes: Paint.starters() // saved named palettes
        property string activePalette: ""          // applied palette name
        property var    paletteTokens: ({})        // applied theme-token overrides
        property bool   barClock24: true
        property string paletteWebDefault: "duckduckgo"
        property string paletteFileRoot: Quickshell.env("HOME")
        property int    carouselDuration: 600
        property real   fontScale: 1.18
        property string uiLocale: "en"             // UI language (English default; French base lexicon underneath)
        property real   uiScrollSpeed: 1.5         // Settings wheel-scroll multiplier (1.0 ≈ 120 px/notch)
        property int    assetVersion: 1            // bumped on palette regen to bust Image cache
        property bool   themedAssetsReady: false   // themed-assets dir populated by a palette regen
        property var    effectsExclusions: []      // fullscreen apps that are NOT games (effects stay on)
        property bool   animations: true
        property real   animSpeed: 1.0
        property int    animFps: 144               // hand-rolled clock rate (cursor trail, …)
        property bool   uiSounds: false           // sounds (opt-in; see Sounds.qml)
        property real   uiSoundVolume: 0.4        // 0..1, passed to pw-play --volume
        property int    cursorSize: 24               // pointer size in px
        property string cursorLook: "aurora"         // the pointer: "aurora" | "golden"
        property string cursorLightColor: ""         // aurora: light along its edge ("" = as the palette; the pointer is drawn again)
        property string cursorLightColor2: ""        // its other end
        property string cursorBodyColor: ""          // golden: its colour ("" = the palette's gold)
        property string cursorOutlineColor: ""       // golden: its outline ("" = the palette's midnight)
        property bool   cursorTrail: true
        property string cursorTrailStyle: "season"   // which trail (kinds.cursorTrailStyle)
        property var    cursorTrailYear: ({})        // seasons with another trail than the usual one
        property string cursorTrailTint: "palette"   // palette | own | sky
        property string cursorTrailColor: "#e2b96a"  // the first of one's own
        property string cursorTrailColor2: ""        // and the second
        property real   cursorTrailSize: 1
        property real   cursorTrailStay: 1
        property real   cursorTrailLight: 1
        property bool   cursorTrailQuick: false      // only behind quick movements
        property real   trailPetalsMany: 1
        property string trailPetalsWind: "light"     // none | light | real
        property string trailPetalsShape: "petal"    // petal | flower | leaf
        property int    trailFliesMany: 8
        property real   trailFliesFar: 1
        property real   trailFliesStay: 5.5          // s
        property real   trailMistThick: 1
        property real   trailMistCurls: 0.5
        property string trailMistRise: "breath"      // still | breath | rises
        property real   trailNorthHigh: 1
        property real   trailNorthLively: 1
        property bool   trailNorthStars: true
        property real   trailTwigFlowers: 1
        property real   trailTwigSide: 1
        property bool   trailTwigYear: false         // it follows the calendar
        property string cursorClick: "none"          // none | petals | sparks | ring
        property real   cursorDustMany: 1
        property string cursorDustKind: "stars"      // stars | season
        property real   cursorSmoke: 0.6             // how much smoke or dust 0..1
        property bool   cursorShake: true            // plugin shake-to-magnify
        property int    cursorStrands: 4             // braid strands (3 | 4)
        property string cursorDynMode: "rotate"      // dynamic-cursors mode
        property int    cursorRotateLength: 20       // rotate stick length (px)
        property int    cursorTiltFull: 60           // tilt full angle (°)
        property int    cursorTiltLimit: 5000        // tilt speed limit (px/s)
        property int    cursorStretchLimit: 3000     // stretch speed limit (px/s)
        property string fxWay: "season"              // season | each | one | none (native animations)
        property bool   fxVisits: true
        property string fxOpenEffect: "void"
        property string fxCloseEffect: "void"
        property int    fxOpenMs: 1000               // window-open effect duration (ms)
        property int    fxCloseMs: 1250              // window-close effect duration (ms)
        property bool   fxThemeColors: true          // retint effects with the live palette
        property string blurStyle: "kawase"          // compositor blur style (applied via hyprctl reload)
        property bool   windowGlow: false            // native comet glow around windows
        property bool   windowWobble: false          // wobbly windows while dragging
        property bool   barTray: true
        property bool   barEthernet: true
        property bool   barWeather: true
        property string weatherPlace: "Greenwich"
        property real   weatherLat: 51.48
        property real   weatherLon: 0
        property string weatherUnit: "celsius"
        property bool   barClockSeconds: false
        property bool   dnd: false
        property real   notifScale: 1.0
        property var    brightTrim: ({})
        property bool   brightAuto: false
        property int    brightDay: 80
        property int    brightNight: 45
        property string brightPart: ""
        property int    idleSuspendMin: 0
        property int    focusMin: 25
        property int    focusBreakMin: 5
        property bool   focusQuiet: true
        property var    wallFavs: []
        property string wallAuto: "off"
        property var    wallHours: ({})
        property int    wallEvery: 60
        property double wallLast: 0
        property string wallPart: ""
        property string wallTransition: "moonrise"
        property string screenFilter: ""
        property real   panelAlpha: 0.94
        property real   barAlpha: 0.62
        property bool   welcomed: false
        property var    notifRules: ({})
        property int    notifHistoryDays: 7
        property bool   notifGroup: true            // group concurrent toasts by app
        property double dndUntil: 0                  // DND auto-expiry epoch ms (0 = none)
        property bool   dndSchedule: false           // nightly auto-DND window
        property string dndStart: "22:00"            // nightly DND window start
        property string dndEnd: "07:00"              // nightly DND window end
        property string nightMode: "off"             // off | manual | auto | custom
        property int    nightTemp: 4000              // night-light colour temperature (K)
        property string nightStart: "20:00"          // custom night-light window start
        property string nightEnd: "06:30"            // custom night-light window end
        property int    recordFps: 60                // screen-recording frame rate
        property bool   recordAudio: false           // capture system audio while recording
        property bool   recordMic: false
        property bool   audioFollowBt: true
        property string recordTarget: "focused"      // focused | all | region
        property var    menuScales: ({})           // per-menu UI scale overrides (empty key = native 1.0)
        property var    appUsage: ({})              // launcher recents: id → { n, t }
        property var    appFavorites: []            // launcher pinned app ids
        property var    clipboardPins: []           // clipboard pinned entries (text)
        property var    clipboardPics: []           // pinned pictures
        property bool   pasteDirect: false
        property bool   fileHidden: false
        property var    glyphRecents: []
        property int    glyphTone: 0
        property var    calcHistory: []
        property var    colourHistory: []
        property bool   cosmicBackdrop: true        // a scene behind the menus
        property string cosmicAuroraColor: "#7fdcb0" // colour of the northern light (default = aurora token)
        property real   moonGlow: 0.22               // moon outer-bloom strength 0..1
        property real   moonHaloSpeed: 1.0           // moon halo breathing speed 0.5..2
        property real   moonPulse: 1.0               // moon music-reactivity intensity 0..2
        property string moonMaria: "#9985bd"         // dark-maria tone (warmed lavender)
        property string moonEarthshine: "#382b5c"    // earthshine/shadow tone (warmed navy)
        property string moonGlowColor: "#b0adff"     // glow-bloom tone (lavender)
        property real   barSheenSpeed: 1.0           // bar sheen drift speed 0..2
        property real   motionFeel: 0.5              // motion character 0 snappy .. 1 smooth
        property bool   barPulse: true              // bar moon reacts to music (persistent low-rate cava)
        property real   barSheen: 0.32              // drifting aurora sheen over the bar frost 0..1 (0 = off)
        property bool   consoleCava: true
        property bool   consoleAlbumArt: true
        property bool   consoleParticles: true
        property bool   lunaison: false
        property bool   skychartPrecession: true
        property bool   skychartStereographic: true
        property int    skychartBortle: 6
        property bool   skychartFaintStars: true
        property var    astrolabeModules: ({ cpu: true, ram: true, swap: true, net: true, disk: true, temp: true, gpu: true, bat: true })
        property real   astrolabeRefresh: 1
        property int    astrolabeTopCount: 5
        property string astrolabeTopSort: "cpu"
        property string astrolabeTempUnit: "celsius"
        property bool   astrolabeColorLoad: false
        property bool   astrolabeActivity: true
        property bool   astrolabeHideBattery: true
        property bool   screensaver: true
        property bool   idleGameHold: true
        property string saverScene: "windows"       // windows | night
        property int    idleScreensaverMin: 3
        property int    idleLockMin: 7
        property int    idleDpmsMin: 12
        property bool   lockFingerprint: true
        property bool   batteryLight: true
        property bool   lightScenes: false
        property bool   deviceBattery: true
        property string menuIcons: "colour"
        property string clockOpening: "both"        // both | starlight | eclipse
        property string menuScene: "lake"           // lake | picture
        property string menuPicture: ""             // own picture behind the menus ("" = the lake)
        property real   menuPictureBright: 1.0      // 0.4–1.6
        property string lockScene: "tree"           // tree | picture
        property string lockSeason: "turn"          // turn | year | blossom
        property bool lockWeather: true
        property bool lockFireflies: true
        property bool lockSurprises: true
        property string lockPicture: ""             // own lock picture path ("" = the tree)
        property string lockChibi: ""               // lock centerpiece image/GIF path ("" = none)
        property bool   switcherShow: true
        property real   lockBackdropBright: 1.0      // lock background brightness 0.4–1.6
        property string barShape: "line"            // the bar: "line" | "panes"
        property bool   barNet: false               // bar net-rate pill
        property bool   barClaude: true             // marks for Claude sessions (nothing shows without any)
        property bool   barHidden: true             // mark while windows are tucked away
        property bool   barDrives: true             // USB drives in the bar
        property bool   replayOn: false             // replay buffer during games (uses the graphics card)
        property int    replaySeconds: 30
        property bool   barSync: false              // bar SeleneSync RGB pill
        property bool   meteoreAurora: true         // Météore aurora pane
        property bool   astrolabeHistory: true      // Astrolabe 24h history sampler
        property var    ddcBuses: []                 // which /dev/i2c-* buses to dim; empty = find the monitors ourselves (scripts/brightness.sh)
    }

    // Once after all the changes of a moment, and one write at a time. At the end of a write the library puts what it wrote
    // back into the settings, which undid a change made meanwhile: so they are taken off the file until it is done.
    // When nothing was different it writes nothing and says nothing: so it is asked to read as well. That it only does when
    // no write is going on, and one word comes in any case, however slow the disk is.
    property bool _busy: false
    property bool _more: false
    function save() { Qt.callLater(_write) }
    function _write() {
        if (file.lost) return
        if (_busy) { _more = true; return }
        _busy = true; file.writeAdapter(); file.adapter = null; file.reload()
    }
    function _saved() { rest.stop(); file.adapter = data; _busy = false; if (_more) { _more = false; save() } }
    property Timer _rest: Timer { id: rest; interval: 100; onTriggered: root._saved() }      // after a write: a slider that is drawn would write a hundred times a second
    // one setting by its name, as the rows of the Settings window use it
    property Store plain: Store {}            // a fresh install
    function put(key, v) { if (data[key] === v) return; data[key] = v; save() }
    function changed(key) { return JSON.stringify(data[key]) !== JSON.stringify(plain[key]) }
    function putBack(keys) { keys.forEach(function(k) { data[k] = plain[k] }); save() }
    // written by hand, these could leave a shell one cannot use (words of size 0, menus as big as a house)
    readonly property var safe: ({ fontScale: [0.5, 3], animSpeed: [0.1, 5], animFps: [12, 360], carouselDuration: [100, 5000], motionFeel: [0, 1],
                                   panelAlpha: [0.2, 1], barAlpha: [0, 1], cursorSize: [8, 128], notifScale: [0.1, 20], uiScrollSpeed: [0.1, 20], cursorStrands: [1, 12], astrolabeTopCount: [1, 20],
                                   cursorTrailSize: [0.5, 2], cursorTrailStay: [0.4, 2.5], cursorTrailLight: [0.1, 1], trailPetalsMany: [0.2, 2], trailFliesMany: [3, 8], trailFliesFar: [0.3, 2.5], trailFliesStay: [1, 30],
                                   trailMistThick: [0.2, 2], trailMistCurls: [0, 1], trailNorthHigh: [0.3, 2], trailNorthLively: [0, 2], trailTwigFlowers: [0, 2], trailTwigSide: [0, 2], cursorDustMany: [0.2, 2] })
    readonly property var kinds: ({ cursorLook: ["aurora", "golden"], cursorTrailStyle: ["season", "blossom", "fireflies", "mist", "aurora", "twig", "braid", "comet"],
                                    cursorTrailTint: ["palette", "own", "sky"], trailPetalsWind: ["none", "light", "real"], trailPetalsShape: ["petal", "flower", "leaf"], trailMistRise: ["still", "breath", "rises"],
                                    cursorClick: ["none", "petals", "sparks", "ring"], cursorDustKind: ["stars", "season"], barShape: ["line", "panes"], menuScene: ["lake", "picture"], lockScene: ["tree", "picture"],
                                    blurStyle: ["kawase", "frost", "acrylic", "prism", "water", "aurora", "haze", "drops", "ripple", "heat_shimmer", "fluid_jar"], cursorDynMode: ["rotate", "tilt", "stretch", "none"] })      // these two go on to Hyprland, which lays its complaint over the bar
    readonly property var colours: ["accent", "cursorLightColor", "cursorLightColor2", "cursorBodyColor", "cursorOutlineColor", "cursorTrailColor", "cursorTrailColor2", "cosmicAuroraColor", "moonMaria", "moonEarthshine", "moonGlowColor"]
    function guard() {
        var off = false      // put right in the file too: hyprland.lua and the scripts read it by themselves
        function set(k, v) { data[k] = v; off = true }
        for (var k in safe) { var v = data[k], r = safe[k]; if (!(v >= r[0] && v <= r[1])) set(k, v > r[1] ? r[1] : v < r[0] ? r[0] : plain[k]) }
        for (k in kinds) if (kinds[k].indexOf(data[k]) < 0) set(k, plain[k])
        for (k in plain) { var a = plain[k], b = data[k]; if (a && typeof a === "object" && (!b || typeof b !== "object" || !a.slice !== !b.slice)) set(k, a) }      // a list where a list belongs
        colours.forEach(function(k) { if (!/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(data[k]) && (data[k] !== "" || plain[k] !== "")) set(k, plain[k]) })
        var m = data.menuScales || ({}), n = Object.keys(m).filter(function(k) { return !(m[k] >= 0.3 && m[k] <= 3) })
        if (n.length) { m = Object.assign({}, m); n.forEach(function(k) { delete m[k] }); set("menuScales", m) }
        if (off) save()
    }
    // Settings of an earlier version (`all`: the file as it is written). The wallpaper it came with is gone: the painted moon gate takes its
    // place, or the screen stays empty. So is its look "nebula": who had a picture of their own as that sky has it as "Your picture" now, on
    // the screen only where it was to be seen; for all else guard() puts in the lake and the tree.
    function carry(all) {
        ["wallpapersByScreen", "wallHours", "wallFavs"].forEach(function(k) {
            var now = JSON.stringify(all[k] || null), put = now.replace(/"[^"]*\/assets\/wallpaper-deep-void\.png"/g, '"selene:moon-gate"')
            if (put !== now) { data[k] = JSON.parse(put); if (data.wallpaper === "wallpaper-deep-void.png") data.wallpaper = ""; save() }
        })
        if (all.menuPicture !== undefined) return      // this version has written it
        var menus = all.discSky || "", lock = all.lockSky || menus
        if (menus) { data.menuPicture = menus; if (all.menuScene === "nebula") data.menuScene = "picture" }
        if (lock && all.lockScene === "nebula") { data.lockPicture = lock; data.lockScene = "picture" }
        if (menus || lock) save()
    }

    // ── launcher favorites / recents ────────────────────────────────────────
    function recordAppUse(id) {
        if (!id) return
        var m = Object.assign({}, data.appUsage || ({}))
        var e = m[id] || ({ n: 0, t: 0 })
        m[id] = { n: (e.n || 0) + 1, t: Date.now() }
        data.appUsage = m; save()
    }
    function isFavorite(id) { return id && (data.appFavorites || []).indexOf(id) >= 0 }
    function toggleFavorite(id) {
        if (!id) return
        var l = (data.appFavorites || []).slice()
        var i = l.indexOf(id)
        if (i >= 0) l.splice(i, 1); else l.push(id)
        data.appFavorites = l; save()
    }

    // ── clipboard pins ──────────────────────────────────────────────────────
    function isPinned(text) { return text && (data.clipboardPins || []).indexOf(text) >= 0 }
    function togglePin(text) {
        if (!text) return
        var l = (data.clipboardPins || []).slice()
        var i = l.indexOf(text)
        if (i >= 0) l.splice(i, 1); else l.unshift(text)
        data.clipboardPins = l; save()
    }

    // ── palettes — shared apply/save/delete path (Vision + SeleneControl) ──
    function applyPalette(p) {
        if (!p) return
        data.lunaison = false                 // manual pick wins over moon-phase auto-accent
        if (p.accent) data.accent = p.accent
        data.paletteTokens = (p.mode === "theme" && p.tokens) ? p.tokens : ({})
        data.activePalette = p.name || ""
        save()
        spreadColours()
        regenThemedAssets()                    // recolour the baked PNGs to the new palette
    }
    // the colours go on to the other programs, once after the last of several changes
    property Timer _spread: Timer { interval: 300; onTriggered: Quickshell.execDetached([Quickshell.shellPath("scripts/apply-palette.sh")]) }
    function spreadColours() { _spread.restart() }
    // the accent that belongs to the palette in use, else Selene's own
    readonly property string paletteAccent: { var n = data.activePalette, p = (data.palettes || []).find(function(x) { return x && x.name === n }); return p && p.accent ? p.accent : plain.accent }
    function resetPalette() {                 // back to Selene's own colours, the accent too unless the moon chooses it
        data.paletteTokens = ({}); data.activePalette = ""; if (!data.lunaison) data.accent = plain.accent; save()
        spreadColours()
        regenThemedAssets()                    // empty tokens → falls back to bundled defaults
    }
    function deletePaletteEntry(name) {
        data.palettes = (data.palettes || []).filter(function(p){ return p && p.name !== name })
        if (data.activePalette === name) resetPalette(); else save()
    }
    function savePaletteEntry(p, old) {       // in the place of the one called `old`, or of its own name; else at the end; then apply
        if (p.drawn) { p.name = t("control.palDrawnName").replace("%1", p.name); delete p.drawn }      // from the wallpaper: never in the place of a palette that happens to be called like the picture
        data.palettes = Paint.place(data.palettes, p, old)
        applyPalette(p)                       // applyPalette saves
    }

    // Regenerate the palette-themed PNGs (assets/ui + assets/switcher) into
    // ~/.config/selene/themed-assets, then bump assetVersion so Images reload in
    // place. Runs ONLY on a palette commit (apply/reset), never on live preview.
    // A default (empty-tokens) palette needs no themed build → fall back to bundled.
    function regenThemedAssets() {
        var hasTokens = data.paletteTokens && Object.keys(data.paletteTokens).length > 0
        if (!hasTokens) {
            data.themedAssetsReady = false
            data.assetVersion = (data.assetVersion || 1) + 1
            save()
            return
        }
        if (themedRegenProc.running) themedRegenProc.anew = true; else themedRegenProc.running = true
    }
    // a theme whose pictures were never finished (the shell was stopped while they were made)
    function finishThemed() { if (!data.themedAssetsReady && Object.keys(data.paletteTokens || {}).length > 0) regenThemedAssets() }
    property Process themedRegenProc: Process {
        property bool anew: false        // another palette was chosen meanwhile
        command: ["nice", "-n", "15", "sh", "-c",
            "O=\"$HOME/.config/selene/themed-assets\"; mkdir -p \"$O\"; S='" + Quickshell.shellPath("scripts") + "'; " +
            "SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-ui-assets.py\" && SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-switcher-assets.py\" && SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-dial-assets.py\""]
        onExited: function(code, status) {
            if (anew) { anew = false; running = true; return }
            // the palette may have been reset while this ran: then the bundled pictures are the right ones
            if (code === 0) data.themedAssetsReady = Object.keys(data.paletteTokens || {}).length > 0
            data.assetVersion = (data.assetVersion || 1) + 1
            root.save()
        }
    }

    // ── UI lexicon (i18n) ──────────────────────────────────────────────────
    // Central translatable string table for the whole shell. Call Config.t("namespace.key").
    // Resolution: user/translation override → built-in French base (strings/fr.json) → the key.
    //   TRANSLATION : copy strings/fr.json to ~/.config/selene/lexicon.en.json, translate the
    //                 values, set uiLocale = "en". Missing keys fall back to French.
    //   CUSTOMISATION: drop ~/.config/selene/lexicon.fr.json with just the keys you want renamed.
    // (Lives on Config rather than its own singleton because Quickshell only loads singletons
    //  present at first launch; folding it here keeps it hot-reloadable.)
    // Nobody gets a plain value or a word of the wrong language because a file was not there yet (a message right
    // after the start): the settings are waited for here, once every property has its plain value, not earlier -
    // that would come after the file and wipe it. The language stands in them, so the words come second.
    property bool _begun: false
    property bool wordsReady: false       // a message that goes out right after the start waits for it, or it is in the wrong language
    Component.onCompleted: { file.waitForJob(); _begun = true }
    readonly property var lexBase: _lexParse(lexBaseFile.text())                              // built-in French base (strings/fr.json)
    readonly property var lexOverride: _begun ? _lexParse(lexOverrideFile.text()) : ({})      // active locale override / customisation
    function t(key) {
        if (key in lexOverride) return lexOverride[key]
        if (key in lexBase)     return lexBase[key]
        return key
    }
    function _lexParse(s) { try { return JSON.parse(s) || ({}) } catch (e) { return ({}) } }

    // Times of the day are written the same way everywhere, as the 24-hour switch says: 14:05 or 2:05 PM.
    // t: a Date, milliseconds, or "14:05" as it is saved
    function hm(t) { return Qt.formatTime(typeof t === "string" ? new Date(2000, 0, 1, +t.slice(0, 2), +t.slice(3, 5)) : new Date(t), barClock24 ? "HH:mm" : "h:mm AP") }
    function hour(h) { return barClock24 ? ("0" + h).slice(-2) + "\u00a0h" : (h % 12 || 12) + (h % 24 < 12 ? "\u00a0AM" : "\u00a0PM") }      // a full hour: 14 h or 2 PM

    property FileView _lexBaseFile: FileView {
        id: lexBaseFile
        path: Quickshell.shellPath("strings/fr.json")
        blockLoading: true; watchChanges: true
        onFileChanged: reload()
    }
    property FileView _lexOverrideFile: FileView {
        id: lexOverrideFile
        path: Quickshell.env("HOME") + "/.config/selene/lexicon." + (root.uiLocale || "en") + ".json"
        blockLoading: true; watchChanges: true; printErrors: root.uiLocale !== "fr"        // French needs none
        onFileChanged: reload()
        onLoaded: root.wordsReady = true
        onLoadFailed: root.wordsReady = true
    }

    // ── themed asset resolver ──────────────────────────────────────────────
    // Generated PNGs (assets/ui, assets/switcher) follow the active palette: a
    // palette apply regenerates them into ~/.config/selene/themed-assets and bumps
    // assetVersion. assetUrl() prefers the themed copy once ready, else the bundled
    // default; the ?v=<assetVersion> query busts Qt's by-URL Image cache so the
    // recoloured PNG reloads in place (no shell restart).
    readonly property string _themedBase: Quickshell.env("HOME") + "/.config/selene/themed-assets/"
    function assetUrl(rel) {
        var base = themedAssetsReady ? ("file://" + _themedBase + rel)
                                     : ("file://" + Quickshell.shellPath("assets/" + rel))
        return base + "?v=" + assetVersion
    }

    // ── settings profiles — named snapshots of selene.json ──────────────────
    // Save the whole current config under ~/.config/selene/profiles/<name>.json;
    // load = copy a snapshot over selene.json (the FileView hot-reloads it, the
    // guard script protects it). Export/import shuttle json to/from ~/Downloads.
    property var profileList: []
    readonly property string _profilesDir: Quickshell.env("HOME") + "/.config/selene/profiles"
    function profileName(n) { return ("" + (n || "")).normalize("NFD").replace(/[^A-Za-z0-9 _-]/g, "").trim().replace(/ +/g, "-") }      // as the file is called
    signal profileSaid(string words)          // what became of the last button
    property Process profileScanProc: Process {
        property string buf: ""
        command: ["sh", "-c", "ls -1 '" + root._profilesDir + "'/*.json 2>/dev/null | while read f; do basename \"$f\" .json; done"]
        stdout: SplitParser { onRead: function(l){ if (l) profileScanProc.buf += l + "\n" } }
        onExited: {
            var m = [], lines = profileScanProc.buf.split("\n")
            for (var i = 0; i < lines.length; i++) if (lines[i]) m.push(lines[i])
            root.profileList = m; profileScanProc.buf = ""
        }
    }
    function rescanProfiles() { profileScanProc.buf = ""; profileScanProc.running = true }
    property Timer _profileInit: Timer { interval: 250; running: true; onTriggered: root.rescanProfiles() }
    property bool _profileLoadPending: false
    property Timer _profileCascade: Timer { interval: 700; onTriggered: root.regenThemedAssets() }
    property string _profileWords: ""
    property Process profileOpProc: Process {
        stdout: StdioCollector { id: profileOut }
        onExited: function(code) {
            root.rescanProfiles()
            var got = profileOut.text.split("\n").filter(function(l) { return / settings taken/.test(l) }).length
            root.profileSaid(code !== 0 ? root.t("control.toastWriteFailed") : root._profileWords ? root._profileWords : got ? root.t("control.toastProfileImported").replace("%1", got) : root.t("control.toastProfileNone"))
            if (root._profileLoadPending) {   // a profile was just copied over selene.json
                root._profileLoadPending = false
                root.spreadColours()                                 // re-theme external apps
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/apply-wallpapers.sh"])
                root._profileCascade.restart()                       // then regen themed assets
            }
        }
    }
    function _profile(cmd, words) { if (profileOpProc.running) return; _profileWords = words; profileOpProc.command = cmd; profileOpProc.running = true }
    function saveProfile(name) {
        var n = profileName(name); if (!n) return
        save()   // flush current state to selene.json first
        // a moment later: a change made just now has to be in the file first
        _profile(["sh", "-c", "sleep 0.3; mkdir -p '" + _profilesDir + "' && cp -f \"$HOME/.config/selene/selene.json\" '" + _profilesDir + "/" + n + ".json'"], root.t("control.toastProfileSaved").replace("%1", n))
    }
    function _inList(name) { return profileList.indexOf(name) >= 0 ? name : profileName(name) }      // a file somebody put there by hand keeps its name: "my own" is not "my-own"
    function loadProfile(name) {
        var n = _inList(name); if (!n || profileOpProc.running) return
        _profileLoadPending = true
        _profile(["python3", Quickshell.shellPath("scripts/profile-share.py"), "load", n], root.t("control.toastProfileLoaded").replace("%1", n))
    }
    function deleteProfile(name) { var n = _inList(name); if (n) _profile(["rm", "-f", _profilesDir + "/" + n + ".json"], root.t("control.toastProfileGone").replace("%1", n)) }
    function exportProfile(name) { var n = _inList(name); if (n) _profile(["python3", Quickshell.shellPath("scripts/profile-share.py"), "export", n], root.t("control.toastProfileExported").replace("%1", "selene-" + n + ".json")) }
    // pulls every ~/Downloads/selene-*.json into the profiles dir, checked
    function importProfiles() { _profile(["python3", Quickshell.shellPath("scripts/profile-share.py"), "import"], "") }

    // ── system tool detection ──────────────────────────────────────────────
    // One batched `command -v` sweep at startup fills toolScan; features whose
    // external tool is missing gate themselves on Config.has("<tool>") instead of
    // error-spamming (nmcli polling, curl fetches, cliphist, playerctl, …).
    // has() is pessimistic until the scan lands (<100 ms after start) — pollers
    // simply start on the first scan tick. Shown in Settings ▸ Profiles and about.
    property var toolList: []     // commands and fonts named in deps.list, in its order
    property var toolScan: ({})
    function has(t) { return toolScan[t] === true }
    property Process toolScanProc: Process {
        property string buf: ""
        command: ["sh", "-c", 'grep -v "^#" "$1" | cut -d"|" -f2 | grep . | while read -r t; do case "$t" in ' +
            'font:*) fc-list "${t#font:}" | grep -q . ;; *) command -v "$t" >/dev/null 2>&1 ;; esac && echo "$t|1" || echo "$t|0"; done',
            "_", Quickshell.shellPath("deps.list")]
        stdout: SplitParser { onRead: function(l) { toolScanProc.buf += l + "\n" } }
        onExited: {
            var m = ({}), names = []
            var lines = toolScanProc.buf.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var sp = lines[i].split("|")
                if (sp.length === 2) { m[sp[0]] = (sp[1] === "1"); names.push(sp[0]) }
            }
            root.toolScan = m; root.toolList = names
            toolScanProc.buf = ""
        }
    }
    property Timer _toolInit: Timer { interval: 50; running: true; onTriggered: root.toolScanProc.running = true }

    // ── icon resolver ──────────────────────────────────────────────────────
    // Resolve an XDG icon NAME → file:// URL via scripts/icon-resolve.py (GTK icon-theme lookup
    // with hicolor fallback). Quickshell's image://icon provider doesn't fall back to hicolor in
    // this setup, so names missing from the active theme render a magenta placeholder; loading a
    // real file fixes that. Call Config.iconUrl(name) in a binding — returns "" until the
    // (debounced, batched) lookup returns the cached file URL. (Lives on Config because Quickshell
    // only registers singletons present at first launch; a new one wouldn't load.)
    property var iconCache: ({})    // name → "file://…"  ("" = resolved but not found)
    property var _iconSeen: ({})
    property var _iconQueue: []
    function iconUrl(name) {
        if (!name) return ""
        var key = "" + name
        if (key in root.iconCache) return root.iconCache[key]
        if (!(key in root._iconSeen)) { root._iconSeen[key] = true; root._iconQueue.push(key); iconDebounce.restart() }
        return ""
    }
    // a path as the address of a picture: a name can hold # ? %, and one written by hand may begin with ~/
    function fileUrl(path) { return path ? "file://" + String(path).replace(/^~(?=\/)/, Quickshell.env("HOME")).split("/").map(encodeURIComponent).join("/") : "" }
    // a notification's picture; an icon by name goes through the finder above, since Qt draws a
    // pink square for one it lacks ("" while looking, or when there is none)
    function pictureUrl(img) {
        var s = "" + (img || ""), m = /^image:\/\/icon\/([^\/?]+)$/.exec(s)
        return m ? iconUrl(m[1]) : s
    }
    property Timer iconDebounce: Timer {
        interval: 40
        onTriggered: {
            if (iconProc.running || root._iconQueue.length === 0) return        // its end asks again
            var batch = root._iconQueue.slice(); root._iconQueue = []
            iconProc.buf = ""
            iconProc.command = ["python3", Quickshell.shellPath("scripts/icon-resolve.py")].concat(batch)
            iconProc.running = true
        }
    }
    property Process iconProc: Process {
        property string buf: ""
        stdout: SplitParser { onRead: function(l){ iconProc.buf += l + "\n" } }
        onExited: {
            var c = Object.assign({}, root.iconCache)
            iconProc.command.slice(2).forEach(function(n) { c[n] = "" })      // no answer: there is none
            var lines = iconProc.buf.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var tab = lines[i].indexOf("\t"); if (tab < 0) continue
                c[lines[i].substring(0, tab)] = fileUrl(lines[i].substring(tab + 1))
            }
            root.iconCache = c
            iconProc.buf = ""; iconDebounce.restart()
        }
    }

    property Process _rescue: Process {
        id: rescue
        command: ["sh", "-c", 'python3 -c "import json, sys; sys.exit(type(json.load(open(sys.argv[1]))) is not dict)" "$1.bak" 2>/dev/null && cp -f "$1" "$1.broken" && cp -f "$1.bak" "$1"', "_", file.path]
        onExited: function(code) { if (code !== 0) file.lost = false; else file.reload() }      // no good copy: start with the plain values
    }
    property Timer _again: Timer { id: again; property bool asked: false; interval: 250; onTriggered: { asked = true; file.reload() } }
    property FileView _copy: FileView { id: copy; path: file.path + ".bak"; preload: false; printErrors: false }
    property Timer _keep: Timer { id: keep; property string good: ""; interval: 1000; onTriggered: copy.setText(good) }      // once after the last of several changes
    property FileView _there: FileView { id: there; path: file.path; preload: false; blockAllReads: true; printErrors: false }
    property Timer _full: Timer { id: full; interval: 10000; onTriggered: { if (root._busy) { restart(); return } root._busy = root._more = true; file.adapter = null; file.reload() } }      // until there is room: read it again, then save
    property FileView _file: FileView {
        id: file
        property bool read: false          // a whole file has been read
        property bool lost: false          // broken at the start: no saving until the good copy is back
        path: Quickshell.env("HOME") + "/.config/selene/selene.json"
        watchChanges: true
        onFileChanged: reload()
        // keep a last-known-good backup: a second after the initial load, a save or an external edit.
        // selene-config-guard.sh restores from this if the live file
        // is ever corrupt at startup (before qs runs), instead of losing settings to defaults.
        onLoaded: seen()
        // also for a broken file: that one must never replace the good copy, and when it is the first
        // one read (nothing known yet), the good copy takes its place
        function seen() {
            again.asked = false; again.stop()      // there is a file, whatever is in it
            var off = !adapter && !(rest.running && text() === keep.good); if (off) root._saved()      // not our own write
            try {
                var all = JSON.parse(text()); if (!all || typeof all !== "object" || all.slice) throw "no settings in it"
                if (off && text() !== keep.good) {      // another program wrote it just now, for example a profile: this puts its values into the settings; what was changed here since the last write stays
                    var was = JSON.parse(keep.good || "{}"), mine = Object.keys(was).filter(function(k) { return data[k] !== undefined && JSON.stringify(data[k]) !== JSON.stringify(was[k]) }).map(function(k) { return [k, data[k]] })
                    preload = false; preload = true; mine.forEach(function(m) { data[m[0]] = m[1] })
                }
                if (!read) Qt.callLater(root.finishThemed); read = true; lost = false; keep.good = text(); keep.restart()
                root.carry(all)
            } catch (e) { console.warn("selene.json is not valid JSON, backup left alone:", e); if (!read && !lost) { lost = true; rescue.running = true } }
            if (read) root.guard()      // at once: the menus are built right after this
        }
        // no file: on the first run it is made. Later an editor may only be putting a new one in its place (vim does): look again before writing over that
        onLoadFailed: { if (!adapter) root._saved(); if (read && !again.asked) again.restart(); else { again.asked = false; root.save() } }
        // on a full disk it says "saved" as well: then something else is still there
        onSaved: { there.reload(); if (there.text() === text()) { full.stop(); keep.good = text(); keep.restart() } else full.restart(); rest.restart() }
        onSaveFailed: function(e) { if (e !== FileViewError.PermissionDenied) full.restart(); root._saved() }

        Store { id: data }
    }
}
