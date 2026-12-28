pragma Singleton
import QtQuick
import "."

// Selene design tokens — full palette from the brief.
// Names match the brief exactly; scaffold aliases kept for compat.
QtObject {
    id: root
    // --- settings-driven (selene.json via Config) ---
    // Active accent — defaults to gold; SeleneControl/Éclairage can repoint it.
    property color accent: Config.accent
    // --- core palette ---
    // Each token falls back to its built-in hex unless an imported palette (theme mode)
    // overrides it via Config.paletteTokens — see SeleneControl ▸ Apparence ▸ Palettes.
    function _ovr(key, def) { var m = Config.paletteTokens; return (m && m[key]) ? m[key] : def }
    property color void_:       _ovr("void",      "#060818")  // deepest background
    property color midnight:    _ovr("midnight",  "#0c1230")  // base panel surfaces
    property color indigo:      _ovr("indigo",    "#141d44")  // raised surfaces
    property color nebula:      _ovr("nebula",    "#3a2f6e")  // cloud-sea, soft fills
    property color astral:      _ovr("astral",    "#5a4a9c")  // nebula glow, secondary accent
    property color magenta:     _ovr("magenta",   "#9d5bd2")  // aurora pop
    property color crystal:     _ovr("crystal",   "#5b8fe6")  // locked-card blue
    property color cyan:        _ovr("cyan",      "#8fd0ff")  // energy glow, comet body
    property color starlight:   _ovr("starlight", "#bfe3ff")  // star/edge highlights
    property color gold:        _ovr("gold",      "#e2b96a")  // frames, rune rings, active accent
    property color deepgold:    _ovr("deepgold",  "#b8923f")  // gold shadow/gradient end
    property color moonstone:   _ovr("moonstone", "#f5ede4")  // primary text, moon face
    property color rose:        _ovr("rose",      "#d4899a")  // alerts, urgent
    property color teal:        _ovr("teal",      "#6abfbf")  // ok/healthy, secondary data
    property color aurora:      _ovr("aurora",    "#7fdcb0")  // rare success

    // ── palette crossfade ──────────────────────────────────────────────────
    // When the palette/accent changes (Vision switch), smoothly tween every token so the
    // WHOLE shell crossfades instead of snapping. Behaviors animate the binding-driven value
    // change; gated on the motion switch. (Shaders read these too → their tints crossfade.)
    Behavior on accent    { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on void_     { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on midnight  { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on indigo    { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on nebula    { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on astral    { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on magenta   { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on crystal   { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on cyan      { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on starlight { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on gold      { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on deepgold  { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on moonstone { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on rose      { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on teal      { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }
    Behavior on aurora    { enabled: Config.animations; ColorAnimation { duration: 420; easing.type: Easing.InOutQuad } }

    // two derived tones, so nothing has to write them as numbers (and they follow a palette):
    //   mist  the blue-grey of secondary words, always used through tint()
    //   ink   the dark of tabs, fields and text on gold, between void and midnight
    readonly property color mist: Config.paletteTokens && Config.paletteTokens.starlight ? Qt.tint(starlight, tint(moonstone, 0.35)) : "#bfd1ff"
    readonly property color ink:  Qt.tint(void_, tint(midnight, 0.5))

    // tint(token, a) — alpha variant of a palette token. Use instead of hardcoding
    // the token's rgb in Qt.rgba(...): stays correct (and crossfades) on palette swaps.
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // a colour by its name, "gold", or as it is written, "#ff5d73". Lists that are shown keep the name and what shows them asks here:
    // a list that holds the colour itself is built anew at each step of a colour change (scripts/check-lists.sh)
    function hue(name) { return !name ? Qt.rgba(0, 0, 0, 0) : name[0] === "#" ? Qt.color(name) : root[name] }

    // scaffold aliases (keep Bar/Switcher working unchanged)
    property color crystalGlow: cyan
    property color crystalEdge: starlight
    property color ivory:       moonstone

    // translucent surfaces
    readonly property color panelBorder: tint(gold, 0.30)

    // --- frosted-glass tunables (future SeleneControl/selene.json knobs) ---
    // These pair with Hyprland blur rules: selene:barbg (full blur) and selene:launcher
    // (ignore_alpha ~0.5). Alpha must stay ABOVE that ignore_alpha for a surface to frost,
    // and the launcher scrim must stay BELOW it so the desktop reads sharp at the edges.
    property color barFrost:        tint(midnight, Math.max(0.1, Math.min(1, Config.barAlpha)))  // top-bar strip tint
    readonly property real  discFrostAlpha:  0.62                                // launcher disc translucency (frost)

    // --- typography (settings-driven via Config ▸ Apparence ▸ Police) ---
    readonly property string fontSerif: Config.fontSerif
    // title weight for the serif face: the bundled DM Serif Display ships ONE weight (Qt would
    // fake a smeared bold); the other offered serifs (Cormorant, Lora) have real bold faces
    readonly property int serifTitleWeight: fontSerif === "DM Serif Display" ? Font.Normal : Font.Bold
    readonly property string fontSans:  Config.fontSans
    readonly property string fontMono:  Config.fontMono
    // Lunar Console (orrery) text scale — settings-driven via Config (selene.json),
    // editable from SeleneControl ▸ Apparence. Helper rounds a base px size by the scale.
    readonly property real consoleFontScale: Config.fontScale
    function cfs(px) { return Math.round(px * consoleFontScale) }

    // --- per-menu scale (settings-driven via Config ▸ Échelles) ---
    // Each overlay/menu multiplies its centred container's `scale` by menuScale(key).
    // Returns the user override for `key` clamped to [0.5, 2.0], or 1.0 (native) when unset.
    // painted discs stand larger on the lake, as far as the screen allows; the user's own scale comes on top
    readonly property var paintedDiscs: ["launcher", "power", "console", "workspaces", "astrolabe", "calendar", "meteore", "skychart"]
    function discScale(key, screenHeight) {
        var big = Config.menuScene !== "nebula" && paintedDiscs.indexOf(key) >= 0
        return menuScale(key) * (big ? Math.max(0.6, Math.min(1.5, screenHeight / 930)) : 1)
    }
    function menuScale(key) {
        var m = Config.menuScales
        var v = (m && m[key] !== undefined) ? m[key] : 1.0
        return Math.max(0.5, Math.min(2.0, v > 0 ? v : 1.0))
    }

    // --- text-size tokens (px). textXS is the floor — nothing in the
    // shell renders below 10px. Secondary/informational text keeps its hue but
    // stays at alpha ≥ 0.72 (textSecondary); ≤0.6 alphas are reserved for purely
    // decorative strokes, never for words the user must read.
    // Already scaled by the text-size setting: never wrap these in cfs().
    readonly property int textXS:    cfs(10)   // badges, keycaps, micro-captions
    readonly property int textSM:    cfs(11)   // secondary rows, footers, hints
    readonly property int textMD:    cfs(13)   // body
    readonly property int textLG:    cfs(16)   // emphasized values
    readonly property int textTitle: cfs(26)   // serif titles over a disc or a full screen
    readonly property int textPanel: cfs(20)   // serif title of a floating panel
    readonly property int textCard:  cfs(15)   // serif title of a small card or popover
    readonly property color textSecondary: tint(mist, 0.78)

    // --- metrics ---
    readonly property int barHeight:  30
    readonly property int radius:     18   // floating panels (matches PanelFrame's 18 piece)
    readonly property int radiusCard: 12   // small cards and popovers (PanelFrame's 12 piece)
    readonly property int radiusSm:   9    // fields and list rows
    readonly property int radiusTab:  3    // engraved buttons (SelButton)
    // the fill of every floating panel; at 0.94 it reads over any wallpaper; never under 0.6, below which blur rules let go
    readonly property color panelFill: tint(midnight, Math.max(0.6, Math.min(1, Config.panelAlpha)))

    // --- motion (all durations in ms) — scaled by Config.animSpeed (higher = faster) ---
    readonly property real _spd:     Config.animSpeed > 0 ? Config.animSpeed : 1.0
    readonly property int durFast:   Math.round(140 / _spd)
    readonly property int durMed:    Math.round(260 / _spd)
    readonly property int durSlow:   Math.round(420 / _spd)
    readonly property int breath:    3600
    readonly property var ease:      Easing.OutCubic
}
