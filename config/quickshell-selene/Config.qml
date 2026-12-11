pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Selene user preferences (§4.15 / §5.5). Single source of truth backed by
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
    property alias assetVersion:  data.assetVersion    // cache-bust counter for palette-themed assets (see assetUrl/decorUrl)
    property alias themedAssetsReady: data.themedAssetsReady  // true once a palette regen has produced ~/.config/selene/themed-assets
    property alias animations:    data.animations      // master motion switch
    property alias effectsExclusions: data.effectsExclusions // appIds that keep effects alive while fullscreen (substring match)
    property alias animSpeed:     data.animSpeed       // animation speed multiplier (0.5–2×)
    property alias animFps:       data.animFps         // hand-rolled animation clock rate (24–144)
    property alias uiSounds:      data.uiSounds        // UI chimes (summon/eclipse/toast/unlock)
    property alias uiSoundVolume: data.uiSoundVolume   // chime volume 0..1
    property alias cursorSize:         data.cursorSize         // pointer size in px (setcursor live; env at login)
    property alias cursorBodyColor:    data.cursorBodyColor    // pointer sprite body override ("" = palette gold)
    property alias cursorOutlineColor: data.cursorOutlineColor // pointer sprite outline override ("" = palette midnight)
    property alias cursorTrail:   data.cursorTrail     // braided cursor trail overlay
    property alias cursorTrailStyle: data.cursorTrailStyle // "braid" (weave, retracts) | "comet" (fans out, fades in place)
    property alias cursorTrailColor: data.cursorTrailColor // trail/smoke tint (hex, default gold)
    property alias cursorTrailColor2: data.cursorTrailColor2 // gradient end colour ("" = solid)
    property alias cursorSmoke:   data.cursorSmoke     // smoking-gold density 0..1 (0 = off)
    property alias cursorShake:   data.cursorShake     // plugin shake-to-magnify
    property alias cursorStrands: data.cursorStrands   // braid strand count (3 | 4)
    property alias cursorDynMode:      data.cursorDynMode      // dynamic-cursors mode: rotate|tilt|stretch|none
    property alias cursorRotateLength: data.cursorRotateLength // rotate: simulated stick length (px)
    property alias cursorTiltFull:     data.cursorTiltFull     // tilt: full tilt angle per side (°)
    property alias cursorTiltLimit:    data.cursorTiltLimit    // tilt: speed for full tilt (px/s)
    property alias cursorStretchLimit: data.cursorStretchLimit // stretch: speed for full stretch (px/s)
    property alias fxOpenEffect:  data.fxOpenEffect    // window-open effect (hyprimate): Selene: stardust|comet|aurora|moonrise|dawn|constellation|void; hyprimate built-ins: liquid|paper|cloth|swarm|bubble|smoke|burn|construction; none
    property alias fxCloseEffect: data.fxCloseEffect   // window-close effect (hyprimate): Selene: stardust|comet|aurora|moonrise|dawn|constellation|void; hyprimate built-ins: liquid|paper|cloth|swarm|bubble|smoke|burn|construction; none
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
    property alias recordTarget:  data.recordTarget    // recording target: focused | all | region
    property alias menuScales:    data.menuScales      // per-menu UI scale { "<menu key>": <real> } — 1.0 = native (see Theme.menuScale)
    property alias cosmicBackdrop:  data.cosmicBackdrop   // animated nebula behind menu surfaces (else static dark)
    property alias cosmicIntensity: data.cosmicIntensity  // nebula brightness 0..1
    property alias cosmicDrift:     data.cosmicDrift       // nebula drift-speed multiplier 0..2 (0 = still)
    property alias cosmicStars:     data.cosmicStars       // twinkling procedural stars in the nebula
    property alias cosmicStarDensity: data.cosmicStarDensity // star-field crowding 0..2
    property alias cosmicMeteors:   data.cosmicMeteors     // shooting-star frequency 0..2 (0 = none)
    property alias cosmicDetail:    data.cosmicDetail      // nebula cloud fineness 0.5..2
    property alias cosmicHeart:     data.cosmicHeart       // magenta spine strength 0..1
    property alias cosmicAurora:    data.cosmicAurora      // aurora-ribbon strength 0..2
    property alias cosmicAuroraColor: data.cosmicAuroraColor // aurora curtain hue (hex)
    property alias cosmicAuroraSpeed: data.cosmicAuroraSpeed // aurora drift speed 0..2
    property alias cosmicVibrance:  data.cosmicVibrance    // master nebula saturation 0..2
    property alias cosmicVignette:  data.cosmicVignette    // centre-calm vignette strength 0..1
    property alias cosmicMeteorBright: data.cosmicMeteorBright // meteor brightness scale 0..2
    property alias cosmicMeteorTrail:  data.cosmicMeteorTrail  // meteor tail-length scale 0..2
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
    property alias weatherReactive: data.weatherReactive // nebula backdrop reacts to live weather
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
    property alias astrolabeTickRing:    data.astrolabeTickRing    // rotating graduated tick ring
    property alias astrolabeActivity:    data.astrolabeActivity    // central activity (top-process) panel
    property alias astrolabeLinks:       data.astrolabeLinks       // constellation connector lines
    property alias astrolabeHideBattery: data.astrolabeHideBattery // hide the BAT card when no battery present
    property alias screensaver:   data.screensaver     // idle screensaver enabled
    property alias idleScreensaverMin: data.idleScreensaverMin
    property alias idleLockMin:        data.idleLockMin
    property alias idleDpmsMin:        data.idleDpmsMin
    property alias appUsage:      data.appUsage        // launcher recents: id → { n: launches, t: lastEpochMs }
    property alias appFavorites:  data.appFavorites    // launcher pinned app ids (ordered)
    property alias clipboardPins: data.clipboardPins   // clipboard pinned entries (text, newest first)
    property alias lockChibi:        data.lockChibi        // lock-screen centerpiece: absolute path to a chibi GIF/PNG ("" = breathing-moon fallback)
    property alias discSky:          data.discSky          // surfaces backdrop sky image: absolute path ("" = generated default)
    property alias switcherSky:      data.switcherSky      // Alt-Tab switcher sky image: absolute path ("" = generated default)
    property alias discSkyTint:      data.discSkyTint      // tint layer over the surfaces sky (hex)
    property alias discSkyTintAmount: data.discSkyTintAmount   // tint opacity 0..1 (0 = off)
    property alias switcherSkyTint:  data.switcherSkyTint  // tint layer over the switcher sky (hex)
    property alias switcherSkyTintAmount: data.switcherSkyTintAmount // tint opacity 0..1 (0 = off)
    property alias lockSky:          data.lockSky          // lock/screensaver sky ("" = follow the surfaces sky)
    property alias lockSkyTint:      data.lockSkyTint      // tint layer over the lock sky (hex)
    property alias lockSkyTintAmount: data.lockSkyTintAmount // tint opacity 0..1
    property alias discSkyBlur:      data.discSkyBlur      // sky blur 0..1 (0 = sharp)
    property alias switcherSkyBlur:  data.switcherSkyBlur  // sky blur 0..1
    property alias lockSkyBlur:      data.lockSkyBlur      // sky blur 0..1
    property alias discSkyMoon:      data.discSkyMoon      // the sky picture's moon "x,y,r" (image fractions; "" = none) — the aurora crown rises from it
    property alias switcherSkyMoon:  data.switcherSkyMoon
    property alias lockSkyMoon:      data.lockSkyMoon
    property alias skyDrift:         data.skyDrift         // living sky: slow Ken-Burns + pointer parallax
    property alias cosmicOverlayStrength: data.cosmicOverlayStrength // nebula strength over a custom sky 0..2
    property alias lockBackdropBright: data.lockBackdropBright  // lock-screen nebula/backdrop brightness 0.4–1.6 (Direction-E "darker/default/lighter")
    property alias decorPack:        data.decorPack        // active decor pack name ("" = procedural drawing only)
    property alias ornaments:        data.ornaments        // "engraved" (default) | "classic" — panel/bar/toast ornament set
    property alias barNet:           data.barNet           // bar net-rate pill (↓/↑ + IP on hover)
    property alias barSync:          data.barSync          // bar SeleneSync RGB pill (effect + play/brightness)
    property alias meteoreAurora:    data.meteoreAurora    // Météore: aurora Kp pane beside the disc
    property alias astrolabeHistory: data.astrolabeHistory // 24h background sampler (1 échantillon/min)
    property alias ddcBuses:      data.ddcBuses         // /dev/i2c-* buses for external-monitor brightness (per-machine)

    function save() { file.writeAdapter() }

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
        Quickshell.execDetached([Quickshell.shellPath("scripts/apply-palette.sh")])   // cascade to external apps
        regenThemedAssets()                    // recolour the baked PNGs to the new palette
    }
    function resetPalette() {                 // back to Selene's built-in tokens
        data.paletteTokens = ({}); data.activePalette = ""; save()
        Quickshell.execDetached([Quickshell.shellPath("scripts/apply-palette.sh")])
        regenThemedAssets()                    // empty tokens → falls back to bundled defaults
    }
    function deletePaletteEntry(name) {
        data.palettes = (data.palettes || []).filter(function(p){ return p && p.name !== name })
        if (data.activePalette === name) resetPalette(); else save()
    }
    function savePaletteEntry(p) {            // add/replace by name, then apply
        var list = (data.palettes || []).filter(function(e){ return e && e.name !== p.name })
        list.push(p)
        data.palettes = list
        applyPalette(p)                       // applyPalette saves
    }

    // Regenerate the palette-themed PNGs (assets/ui + assets/decor + assets/switcher) into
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
        themedRegenProc.running = true
    }
    property Process themedRegenProc: Process {
        command: ["sh", "-c",
            "O=\"$HOME/.config/selene/themed-assets\"; mkdir -p \"$O\"; S='" + Quickshell.shellPath("scripts") + "'; " +
            "SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-ui-assets.py\" && SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-decor-assets.py\" && SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-switcher-assets.py\" && SELENE_ASSET_OUT=\"$O\" python3 \"$S/build-dial-assets.py\""]
        onExited: function(code, status) {
            if (code === 0) root.data.themedAssetsReady = true
            root.data.assetVersion = (root.data.assetVersion || 1) + 1
            root.save()
            root.rescanDecor()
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
    property var lexBase: ({})       // built-in French base (strings/fr.json)
    property var lexOverride: ({})   // active locale override / customisation
    function t(key) {
        if (key in lexOverride) return lexOverride[key]
        if (key in lexBase)     return lexBase[key]
        return key
    }
    function _lexParse(s) { try { return JSON.parse(s) || ({}) } catch (e) { return ({}) } }

    property FileView _lexBaseFile: FileView {
        id: lexBaseFile
        path: Quickshell.shellPath("strings/fr.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded:     root.lexBase = root._lexParse(lexBaseFile.text())
        onLoadFailed: root.lexBase = ({})
    }
    property FileView _lexOverrideFile: FileView {
        id: lexOverrideFile
        path: Quickshell.env("HOME") + "/.config/selene/lexicon." + (root.uiLocale || "en") + ".json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded:     root.lexOverride = root._lexParse(lexOverrideFile.text())
        onLoadFailed: root.lexOverride = ({})
    }

    // ── decor pack resolver ────────────────────────────────────────────────
    // Resolve an ornament NAME ("rune-ring", "corner-filigree", "divider",
    // "disc-frame"…) to a file:// URL from the active pack (decorPack), or ""
    // when the pack is off / that file is absent — hosts then fall back to
    // their procedural drawing. Packs are folders of optional PNGs: the
    // bundled assets/decor/<name>/ is scanned first, the user's
    // ~/.config/selene/decor/<name>/ second (user file wins per name).
    // ── themed asset resolver ──────────────────────────────────────────────
    // Generated PNGs (assets/ui, assets/decor) follow the active palette: a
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

    property var decorFiles: ({})
    function decorUrl(name) {
        var u = (decorFiles && decorFiles[name]) ? decorFiles[name] : ""
        return u ? (u + "?v=" + assetVersion) : ""
    }
    // sky backdrop resolvers — a user-picked image (Settings ▸ Surfaces) wins over the
    // generated/themed/bundled sky; "" falls back per kind. Kinds: "disc" (SpaceBackdrop
    // behind every surface), "switcher" (Alt-Tab panorama), "lock" (lock + screensaver;
    // when no lock sky is set it FOLLOWS the disc sky, incl. its tint & blur).
    function skyEffKind(kind) { return (kind === "lock" && !data.lockSky) ? "disc" : kind }
    function skyImage(kind) {
        var k = skyEffKind(kind)
        var p = data[k + "Sky"] || ""
        if (p) return "file://" + p + "?v=" + assetVersion
        return k === "switcher" ? assetUrl("switcher/switcher-sky.png") : decorUrl("sky")
    }
    function skyTintColor(kind)  { return data[skyEffKind(kind) + "SkyTint"] }
    function skyTintAmount(kind) { return data[skyEffKind(kind) + "SkyTintAmount"] }
    function skyBlur(kind)       { return data[skyEffKind(kind) + "SkyBlur"] }
    // the moon in a sky picture, "x,y,r" (x, y: fractions of the image; r: of its height) or
    // "" — found by scripts/find-sky-moon.py whenever a sky is picked
    function skyMoon(kind)       { return data[skyEffKind(kind) + "SkyMoon"] || "" }
    // set/clear a sky override; bump assetVersion unconditionally so Qt reloads the Image
    // even when the same path is re-picked or the file was edited in place.
    function setSky(kind, path) {
        if (kind === "lock") data.lockSky = path
        else if (kind === "switcher") data.switcherSky = path
        else data.discSky = path
        var mk = (kind === "lock" || kind === "switcher" ? kind : "disc") + "SkyMoon"
        data[mk] = ""                                  // a stale moon is worse than none
        data[mk + "For"] = ""
        data.assetVersion = (data.assetVersion || 1) + 1
        save()
        if (path) findSkyMoon(kind === "lock" || kind === "switcher" ? kind : "disc", path)
    }
    // locate the moon of a picked sky (async); the aurora's crown rises from it
    function findSkyMoon(kind, path) {
        skyMoonProc.running = false
        skyMoonProc.kind = kind; skyMoonProc.path = path; skyMoonProc.buf = ""
        skyMoonProc.command = ["python3", Quickshell.shellPath("scripts/find-sky-moon.py"), path]
        skyMoonProc.running = true
    }
    property Process skyMoonProc: Process {
        property string kind: ""
        property string path: ""
        property string buf: ""
        stdout: SplitParser { onRead: function(l) { skyMoonProc.buf += l } }
        onExited: function(code) {
            var k = skyMoonProc.kind
            // only if the sky wasn't changed again meanwhile
            if ((data[k + "Sky"] || "") === skyMoonProc.path) {
                var v = skyMoonProc.buf.trim()
                if (code === 0 && (/^-?[0-9.]+,-?[0-9.]+,[0-9.]+$/.test(v) || v === "")) data[k + "SkyMoon"] = v
                data[k + "SkyMoonFor"] = skyMoonProc.path   // scanned (found or not): never again for this sky
                root.save()
            }
            skyMoonQueue.restart()
        }
    }
    // a sky that has never been scanned for its moon (picked before the anchor existed, or set by
    // hand in selene.json) — scanned once, one picture at a time, shortly after the settings load
    function _needsMoon(sky, moonFor) { return !!sky && sky !== moonFor }
    property Timer skyMoonQueue: Timer {
        interval: 1500
        onTriggered: {
            if (skyMoonProc.running) return
            var ks = ["disc", "switcher", "lock"]
            for (var i = 0; i < ks.length; i++) {
                var k = ks[i]
                if (root._needsMoon(data[k + "Sky"] || "", data[k + "SkyMoonFor"] || "")) { root.findSkyMoon(k, data[k + "Sky"]); return }
            }
        }
    }
    function rescanDecor() {
        var p = ("" + (data.decorPack || "")).replace(/[^A-Za-z0-9_-]/g, "")   // sanitized for sh
        if (!p) { root.decorFiles = ({}); return }
        decorScanProc.buf = ""
        // scan order (later wins): bundled assets/decor → user pack → palette-themed dir
        decorScanProc.command = ["sh", "-c",
            "for d in '" + Quickshell.shellPath("assets/decor") + "/" + p + "' \"$HOME/.config/selene/decor/" + p + "\" \"$HOME/.config/selene/themed-assets/decor/" + p + "\"; do " +
            "[ -d \"$d\" ] || continue; for f in \"$d\"/*.png; do [ -e \"$f\" ] || continue; b=$(basename \"$f\"); printf '%s\\t%s\\n' \"${b%.png}\" \"$f\"; done; done"]
        decorScanProc.running = true
    }
    property Process decorScanProc: Process {
        property string buf: ""
        stdout: SplitParser { onRead: function(l) { decorScanProc.buf += l + "\n" } }
        onExited: {
            var m = ({})
            var lines = decorScanProc.buf.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var tab = lines[i].indexOf("\t"); if (tab < 0) continue
                m[lines[i].substring(0, tab)] = "file://" + lines[i].substring(tab + 1)
            }
            root.decorFiles = m
            decorScanProc.buf = ""
        }
    }
    property Connections _decorWatch: Connections {
        target: data
        function onDecorPackChanged() { root.rescanDecor() }
    }
    property Timer _decorInit: Timer { interval: 200; running: true; onTriggered: root.rescanDecor() }

    // ── settings profiles — named snapshots of selene.json ──────────────────
    // Save the whole current config under ~/.config/selene/profiles/<name>.json;
    // load = copy a snapshot over selene.json (the FileView hot-reloads it, the
    // guard script protects it). Export/import shuttle json to/from ~/Downloads.
    property var profileList: []
    readonly property string _profilesDir: Quickshell.env("HOME") + "/.config/selene/profiles"
    function _san(n) { return ("" + (n || "")).replace(/[^A-Za-z0-9 _-]/g, "").trim().replace(/ +/g, "-") }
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
    property Process profileOpProc: Process {
        onExited: {
            root.rescanProfiles()
            if (root._profileLoadPending) {   // a profile was just copied over selene.json
                root._profileLoadPending = false
                Quickshell.execDetached([Quickshell.shellPath("scripts/apply-palette.sh")])  // re-theme external apps
                root._profileCascade.restart()                                               // then regen themed assets
            }
        }
    }
    function saveProfile(name) {
        var n = _san(name); if (!n) return
        save()   // flush current state to selene.json first
        profileOpProc.command = ["sh", "-c", "mkdir -p '" + _profilesDir + "' && cp -f \"$HOME/.config/selene/selene.json\" '" + _profilesDir + "/" + n + ".json'"]
        profileOpProc.running = true
    }
    function loadProfile(name) {
        var n = _san(name); if (!n) return
        _profileLoadPending = true
        profileOpProc.command = ["sh", "-c", "cp -f '" + _profilesDir + "/" + n + ".json' \"$HOME/.config/selene/selene.json\""]
        profileOpProc.running = true
    }
    function deleteProfile(name) {
        var n = _san(name); if (!n) return
        profileOpProc.command = ["sh", "-c", "rm -f '" + _profilesDir + "/" + n + ".json'"]
        profileOpProc.running = true
    }
    function exportProfile(name) {
        var n = _san(name); if (!n) return
        profileOpProc.command = ["sh", "-c", "cp -f '" + _profilesDir + "/" + n + ".json' \"$HOME/Downloads/selene-" + n + ".json\""]
        profileOpProc.running = true
    }
    function importProfiles() {   // pull any ~/Downloads/selene-*.json into the profiles dir
        profileOpProc.command = ["sh", "-c", "mkdir -p '" + _profilesDir + "'; for f in \"$HOME\"/Downloads/selene-*.json; do [ -e \"$f\" ] || continue; b=$(basename \"$f\" .json); b=${b#selene-}; cp -f \"$f\" '" + _profilesDir + "'/\"$b\".json; done"]
        profileOpProc.running = true
    }

    // ── system tool detection ──────────────────────────────────────────────
    // One batched `command -v` sweep at startup fills toolScan; features whose
    // external tool is missing gate themselves on Config.has("<tool>") instead of
    // error-spamming (nmcli polling, curl fetches, cliphist, playerctl, …).
    // has() is pessimistic until the scan lands (<100 ms after start) — pollers
    // simply start on the first scan tick. Shown in Réglages → Intégrations.
    readonly property var toolList: ["nmcli", "curl", "jq", "playerctl", "cliphist",
        "wl-copy", "wl-paste", "gpu-screen-recorder", "pw-play", "grim", "slurp",
        "magick", "brightnessctl", "ddcutil", "gammastep", "awww",
        "linux-wallpaperengine", "hypridle", "hyprlock", "python3"]
    property var toolScan: ({})
    property bool toolsScanned: false
    function has(t) { return toolScan[t] === true }
    property Process toolScanProc: Process {
        property string buf: ""
        command: ["sh", "-c",
            "for t in " + root.toolList.join(" ") + "; do " +
            "command -v \"$t\" >/dev/null 2>&1 && echo \"$t 1\" || echo \"$t 0\"; done"]
        stdout: SplitParser { onRead: function(l) { toolScanProc.buf += l + "\n" } }
        onExited: {
            var m = ({})
            var lines = toolScanProc.buf.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var sp = lines[i].split(" ")
                if (sp.length === 2) m[sp[0]] = (sp[1] === "1")
            }
            root.toolScan = m
            root.toolsScanned = true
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
    property Timer iconDebounce: Timer {
        interval: 40
        onTriggered: {
            if (root._iconQueue.length === 0) return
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
            var lines = iconProc.buf.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var tab = lines[i].indexOf("\t"); if (tab < 0) continue
                c[lines[i].substring(0, tab)] = lines[i].substring(tab + 1) ? ("file://" + lines[i].substring(tab + 1)) : ""
            }
            root.iconCache = c
            iconProc.buf = ""
        }
    }

    property FileView _file: FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/selene/selene.json"
        watchChanges: true
        onFileChanged: reload()
        // keep a last-known-good backup — fires on initial load, after each save (writeAdapter →
        // reload), and on external edits. selene-config-guard.sh restores from this if the live file
        // is ever corrupt at startup (before qs runs), instead of losing settings to defaults.
        onLoaded: { Quickshell.execDetached(["cp", "-f", path, path + ".bak"]); skyMoonQueue.restart() }
        // create the file with defaults on first run (any load failure → write current adapter)
        onLoadFailed: writeAdapter()

        JsonAdapter {
            id: data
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
            property var    palettes: []               // saved named palettes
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
            property bool   uiSounds: false           // UI chimes (opt-in; see Sounds.qml)
            property real   uiSoundVolume: 0.4        // 0..1, passed to pw-play --volume
            property int    cursorSize: 24               // pointer size in px
            property string cursorBodyColor: ""          // pointer body ("" = palette gold; rebuilds theme)
            property string cursorOutlineColor: ""       // pointer outline ("" = palette midnight)
            property bool   cursorTrail: true
            property string cursorTrailStyle: "braid"    // "braid" | "comet" (Genshin-style ribbons + dust)
            property string cursorTrailColor: "#e2b96a"  // braid + smoke tint
            property string cursorTrailColor2: ""        // gradient tail tint ("" = solid)
            property real   cursorSmoke: 0.6             // smoking-gold density 0..1
            property bool   cursorShake: true            // plugin shake-to-magnify
            property int    cursorStrands: 4             // braid strands (3 | 4)
            property string cursorDynMode: "rotate"      // dynamic-cursors mode
            property int    cursorRotateLength: 20       // rotate stick length (px)
            property int    cursorTiltFull: 60           // tilt full angle (°)
            property int    cursorTiltLimit: 5000        // tilt speed limit (px/s)
            property int    cursorStretchLimit: 3000     // stretch speed limit (px/s)
            property string fxOpenEffect: "stardust"     // window-open effect (none = native popin)
            property string fxCloseEffect: "stardust"    // window-close effect (none = native fade)
            property int    fxOpenMs: 900                // window-open effect duration (ms)
            property int    fxCloseMs: 900               // window-close effect duration (ms)
            property bool   fxThemeColors: true          // retint effects with the live palette
            property string blurStyle: "kawase"          // compositor blur style (applied via hyprctl reload)
            property bool   windowGlow: false            // native comet glow around windows
            property bool   windowWobble: false          // wobbly windows while dragging
            property bool   barTray: true
            property bool   barEthernet: true
            property bool   barWeather: true
            property string weatherPlace: "Hasselt"
            property real   weatherLat: 50.93
            property real   weatherLon: 5.34
            property string weatherUnit: "celsius"
            property bool   barClockSeconds: false
            property bool   dnd: false
            property real   notifScale: 1.0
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
            property string recordTarget: "focused"      // focused | all | region
            property var    menuScales: ({})           // per-menu UI scale overrides (empty key = native 1.0)
            property var    appUsage: ({})              // launcher recents: id → { n, t }
            property var    appFavorites: []            // launcher pinned app ids
            property var    clipboardPins: []           // clipboard pinned entries (text)
            property bool   cosmicBackdrop: true        // animated nebula behind menu surfaces
            property real   cosmicIntensity: 0.9        // nebula brightness 0..1
            property real   cosmicDrift: 1.0            // nebula drift-speed multiplier 0..2
            property bool   cosmicStars: true           // twinkling procedural stars
            property real   cosmicStarDensity: 1.0      // star-field crowding 0..2
            property real   cosmicMeteors: 1.0          // shooting-star frequency 0..2
            property real   cosmicDetail: 1.0           // nebula cloud fineness 0.5..2
            property real   cosmicHeart: 0.55           // magenta spine strength 0..1
            property real   cosmicAurora: 0.7           // aurora-ribbon strength 0..2
            property string cosmicAuroraColor: "#7fdcb0" // aurora curtain hue (default = aurora token)
            property real   cosmicAuroraSpeed: 1.0       // aurora drift speed 0..2
            property real   cosmicVibrance: 1.0          // master nebula saturation 0..2
            property real   cosmicVignette: 1.0          // centre-calm vignette strength 0..1
            property real   cosmicMeteorBright: 1.0      // meteor brightness scale 0..2
            property real   cosmicMeteorTrail: 1.0       // meteor tail-length scale 0..2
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
            property bool   weatherReactive: false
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
            property bool   astrolabeTickRing: true
            property bool   astrolabeActivity: true
            property bool   astrolabeLinks: true
            property bool   astrolabeHideBattery: true
            property bool   screensaver: true
            property int    idleScreensaverMin: 3
            property int    idleLockMin: 7
            property int    idleDpmsMin: 12
            property string lockChibi: ""               // lock centerpiece image/GIF path ("" = moon fallback)
            property string discSky: ""                 // surfaces backdrop sky override ("" = generated default)
            property string switcherSky: ""             // switcher sky override ("" = generated default)
            property string discSkyTint: "#060818"      // tint layer over the surfaces sky (void = darkener)
            property real   discSkyTintAmount: 0        // tint opacity 0..1 (0 = off)
            property string switcherSkyTint: "#060818"  // tint layer over the switcher sky
            property real   switcherSkyTintAmount: 0    // tint opacity 0..1 (0 = off)
            property string lockSky: ""                 // lock/screensaver sky ("" = follow the surfaces sky)
            property string lockSkyTint: "#060818"      // tint layer over the lock sky
            property real   lockSkyTintAmount: 0        // tint opacity 0..1
            property real   discSkyBlur: 0              // sky blur 0..1 (0 = sharp)
            property real   switcherSkyBlur: 0          // sky blur 0..1
            property real   lockSkyBlur: 0              // sky blur 0..1
            property string discSkyMoon: ""             // moon anchor "x,y,r" of the surfaces sky ("" = none)
            property string switcherSkyMoon: ""         // moon anchor of the switcher sky
            property string lockSkyMoon: ""             // moon anchor of the lock sky
            property string discSkyMoonFor: ""          // the sky path each anchor was scanned from
            property string switcherSkyMoonFor: ""
            property string lockSkyMoonFor: ""
            property bool   skyDrift: true              // living sky: Ken-Burns breathe + pointer parallax
            property real   cosmicOverlayStrength: 1.0  // nebula strength over a custom sky 0..2
            property real   lockBackdropBright: 1.0      // lock nebula/backdrop brightness 0.4–1.6
            property string decorPack: ""               // decor pack name ("" = none/procedural)
            property string ornaments: "engraved"       // ornament set: "engraved" | "classic"
            property bool   barNet: false               // bar net-rate pill
            property bool   barSync: false              // bar SeleneSync RGB pill
            property bool   meteoreAurora: true         // Météore aurora pane
            property bool   astrolabeHistory: true      // Astrolabe 24h history sampler
            property var    ddcBuses: [4, 5]             // /dev/i2c-* buses for external-monitor brightness (ddcutil); per-machine — find with `ddcutil detect`
        }
    }
}
