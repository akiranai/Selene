pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// Shared state for the ambient effect overlays (cursor trail, comet border) and the
// compositor-plugin bridges (dynamic-cursors, hyprimate window effects): the live cursor
// position (single hyprctl poll) and a game-detection flag that quiets all effects in
// fullscreen games. §5.3. Plugin events come from Quickshell's native Hyprland.rawEvent
// (no socat).
QtObject {
    id: fx
    property real cx: 0
    property real cy: 0

    // disable effects in games: fullscreen window or a game-like class.
    // Config.effectsExclusions whitelists appIds (substring, case-insensitive) that may
    // run fullscreen WITHOUT being games — e.g. a browser playing a video (§Settings ▸
    // Motion ▸ Fullscreen effects)
    readonly property bool gamesActive: {
        // a Selene modal (settings, console, launcher…) sits ON TOP of whatever is
        // fullscreen — while one is open, the effects belong to the surface, not the
        // game behind it. Reverts the moment the modal closes.
        if (ModalState.active !== "") return false
        var a = ToplevelManager.activeToplevel
        if (!a) return false
        var id = (a.appId || "").toLowerCase()
        var ex = Config.effectsExclusions || []
        for (var i = 0; i < ex.length; i++)
            if (ex[i] && id.indexOf(("" + ex[i]).toLowerCase()) >= 0) return false
        if (a.fullscreen) return true
        return /^(steam_app_|gamescope|cs2|hl_|gz|.*\.exe)/.test(a.appId || "")
    }

    // single long-lived cursor poll (rate follows Config.animFps); paused in games and when no overlay needs it.
    // NOTE: this stays a poll on purpose — the cursor-trail overlay is click-through
    // (empty input mask) so native QML pointer handlers never see motion, and Hyprland's
    // socket2 has no cursor-move event. Polling is the only option here.
    // The loop exits if hyprctl ever fails (compositor gone) instead of spinning forever.
    property bool trailWanted: false
    property bool _pollBounce: false       // brief drop to restart the poller on rate change
    property Process cursorProc: Process {
        running: !fx._pollBounce && fx.trailWanted && Config.animations && Config.cursorTrail && !fx.gamesActive
        command: ["python3", Quickshell.shellPath("scripts/cursor-poll.py"),
                  "" + Math.min(144, Math.max(20, Config.animFps))]
        stdout: SplitParser {
            onRead: function(l) {
                var p = l.split(",")
                if (p.length === 2) { fx.cx = parseInt(p[0]); fx.cy = parseInt(p[1]) }
            }
        }
    }
    // a command-binding change alone doesn't restart a running Process — bounce it
    property Timer pollBounceTimer: Timer { interval: 60; onTriggered: fx._pollBounce = false }
    property Connections fpsConn: Connections {
        target: Config
        function onAnimFpsChanged() { fx._pollBounce = true; fx.pollBounceTimer.restart() }
    }

    // ── dynamic-cursors plugin bridge (§5.3) ───────────────────────────────
    // The hypr-dynamic-cursors plugin owns the pointer pose (rotate/tilt/stretch)
    // and shake-to-magnify; we push Selene's knobs into it via `hyprctl eval`
    // (`hyprctl keyword` is rejected by the Lua config) and listen to its shake
    // IPC on socket2: shakestart / shakeupdate>>x,y,trail,diagonal,MAGNIFICATION /
    // shakeend. cursorMag drives the trail's anchor distance and stroke width.
    signal cursorShakeBurst()
    property real cursorMag: 1
    // is the plugin actually loaded? Without it every pose/shake push is a silent
    // no-op — Settings dims the section and says how to install. Probed at startup
    // and re-probed whenever Settings opens (the user may have just loaded it).
    property bool dynCursorsActive: false
    function probeDynCursors() { dynProbe.buf = ""; dynProbe.running = true }
    property Process dynProbe: Process {
        command: ["hyprctl", "plugin", "list"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ fx.dynProbe.buf += t } }
        onExited: {
            fx.dynCursorsActive = fx.dynProbe.buf.indexOf("dynamic-cursors") >= 0
            fx.windowFxActive   = fx.dynProbe.buf.indexOf("hyprimate") >= 0
            fx.dynProbe.buf = ""
        }
    }
    function applyDynCursors() {
        var lua = 'hl.config({ plugin = { dynamic_cursors = {'
                + ' enabled = true,'
                + ' mode = "' + Config.cursorDynMode + '",'
                + ' rotate = { length = ' + Math.round(Config.cursorRotateLength) + ' },'
                + ' tilt = { full = ' + Math.round(Config.cursorTiltFull) + ', limit = ' + Math.round(Config.cursorTiltLimit) + ' },'
                + ' stretch = { limit = ' + Math.round(Config.cursorStretchLimit) + ' },'
                + ' shake = { enabled = ' + (Config.cursorShake ? 'true' : 'false') + ', ipc = true },'
                + ' hyprcursor = { nearest = 0 }'        // Selene-cursors is scalable SVG — keep it crisp
                + ' } } })'
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }
    property Timer dynApplyTimer: Timer {       // debounce slider drags into one eval
        interval: 150
        onTriggered: fx.applyDynCursors()
    }
    // MODE is parse-cached inside the plugin (VariantValue reloads only on the
    // config.reloaded event) — an eval push never lands. hyprland.lua reads the
    // knobs from selene.json at parse time, so a full `hyprctl reload` applies the
    // new mode. Debounced past Config.save() so the json is on disk first.
    property Timer dynModeTimer: Timer {
        interval: 450
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }
    property Connections dynConn: Connections {
        target: Config
        function onCursorDynModeChanged()      { fx.dynModeTimer.restart() }
        function onCursorRotateLengthChanged() { fx.dynApplyTimer.restart() }
        function onCursorTiltFullChanged()     { fx.dynApplyTimer.restart() }
        function onCursorTiltLimitChanged()    { fx.dynApplyTimer.restart() }
        function onCursorStretchLimitChanged() { fx.dynApplyTimer.restart() }
        function onCursorShakeChanged()        { fx.dynApplyTimer.restart() }
    }
    Component.onCompleted: { applyDynCursors(); applyWindowFx(); probeDynCursors() }

    // ── window open/close effects (hyprimate compositor plugin) ────────────
    // hyprimate plays shader effect packages on window open/close. Selene's seven
    // effects live as packages in ~/.config/hypr/effects/<name>/ (effect.json +
    // GLSL). hyprland.lua selects them at parse time from selene.json; this bridge
    // re-pushes live through `hyprctl eval` so picker/slider changes land without
    // a reload, and feeds the live palette in as package parameters. hyprimate
    // builds close on Hyprland's native fade, so "none" just hands back to it.
    // The same dynProbe as above tells us whether the plugin is loaded.
    property bool windowFxActive: false
    readonly property string fxDir: Quickshell.env("HOME") + "/.config/hypr/effects/"
    readonly property var fxSelene:  ["stardust","comet","aurora","moonrise","dawn","constellation","void"]
    // hyprimate's own built-in styles, chosen per event (window.open/close.style)
    readonly property var fxBuiltin: ["liquid","paper","cloth","swarm","bubble","smoke","burn","construction"]
    function isBuiltinFx(n) { return fxBuiltin.indexOf(n) >= 0 }
    function _fxName(n) {   // sanitize stale/unknown names (e.g. the retired "eclipse")
        return (fxSelene.indexOf(n) >= 0 || isBuiltinFx(n) || n === "none") ? n : "void"
    }
    function _rgb(c) { return [c.r, c.g, c.b].map(function(v){ return Math.round(v * 1000) / 1000 }) }
    function _argb(c, a) {  // hyprimate colours are 0xAARRGGBB integers
        function h(v) { var x = Math.round(v * 255).toString(16); return x.length < 2 ? "0" + x : x }
        return "0x" + h(a) + h(c.r) + h(c.g) + h(c.b)
    }
    function _fxParams() {
        if (!Config.fxThemeColors) return "{}"
        return JSON.stringify({
            uGold: _rgb(Theme.gold), uStarlight: _rgb(Theme.starlight), uAstral: _rgb(Theme.astral),
            uVoid: _rgb(Theme.void_), uCyan: _rgb(Theme.cyan), uAurora: _rgb(Theme.aurora),
            uMagenta: _rgb(Theme.magenta) })
    }
    function _fxEvent(name, ms) {
        var n = _fxName(name), params = _fxParams().replace(/'/g, "")
        if (n === "none") return '{ enabled = false, style = "" }'
        if (isBuiltinFx(n))   // per-event built-in (window.open/close.style — Selene's hyprimate patch)
            return '{ enabled = true, effect = "", style = "' + n + '", options = { ' + n + ' = { duration = ' + Math.round(ms) + ' } } }'
        return '{ enabled = true, style = "", effect = "' + fxDir + n + '/effect.json", effect_duration = '
             + Math.round(ms) + ", effect_parameters = '" + params + "' }"
    }
    function applyWindowFx() {
        var o = _fxName(Config.fxOpenEffect), c = _fxName(Config.fxCloseEffect)
        // palette-follow for the built-ins that take a colour: liquid's edge, smoke's tint
        var opts = Config.fxThemeColors
            ? ' options = { liquid = { color = ' + _argb(Theme.void_, 1) + ' }, smoke = { color = '
              + _argb(Theme.astral, 0.55) + ' } },'
            : ' options = { liquid = { color = 0xff000000 }, smoke = { color = 0x00000000 } },'
        var lua = 'hl.config({ plugin = { hyprimate = { window = {'
                + opts
                + ' open = '  + _fxEvent(o, Config.fxOpenMs)  + ','
                + ' close = ' + _fxEvent(c, Config.fxCloseMs)
                + ' } } } })'
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }
    property Timer lookReloadTimer: Timer {     // let Config.save() land on disk first
        interval: 400
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }
    property Timer fxApplyTimer: Timer {        // debounce slider drags into one push
        interval: 150
        onTriggered: fx.applyWindowFx()
    }
    property Connections fxConn: Connections {
        target: Config
        function onFxOpenEffectChanged()  { fx.fxApplyTimer.restart() }
        function onFxCloseEffectChanged() { fx.fxApplyTimer.restart() }
        function onFxOpenMsChanged()      { fx.fxApplyTimer.restart() }
        function onFxCloseMsChanged()     { fx.fxApplyTimer.restart() }
        function onFxThemeColorsChanged() { fx.fxApplyTimer.restart() }
        // 0.57 window looks are read by hyprland.lua at parse — re-parse to apply
        function onBlurStyleChanged()     { fx.lookReloadTimer.restart() }
        function onWindowGlowChanged()    { fx.lookReloadTimer.restart() }
        function onWindowWobbleChanged()  { fx.lookReloadTimer.restart() }
        // theme-follow: retint the effects when the palette swaps
        function onPaletteTokensChanged() { if (Config.fxThemeColors) fx.fxApplyTimer.restart() }
        function onAccentChanged()        { if (Config.fxThemeColors) fx.fxApplyTimer.restart() }
    }

    // ── screen-share indicator (§5.x) ──────────────────────────────────────
    // Hyprland emits `screencast>>STATE,OWNER` on socket2: STATE 1=on / 0=off;
    // OWNER 0=monitor / 1=window — OWNER is NOT a window address, so we can only
    // surface that a cast is live, not focus the exact shared surface. Count
    // concurrent casts so overlapping shares (e.g. monitor + window) don't flip
    // the flag off while one is still active.
    property int screencastCount: 0
    readonly property bool screencasting: screencastCount > 0

    // listen to Hyprland's event stream via Quickshell's native singleton (replaces a socat).
    property Connections evConn: Connections {
        target: Hyprland
        function onRawEvent(event) {
            // a reload re-parses hyprland.lua, which sets the effects but not the palette
            if (event.name === "configreloaded") { fx.fxApplyTimer.restart(); return }
            if (event.name === "shakestart") { fx.cursorMag = 1; fx.cursorShakeBurst(); return }
            if (event.name === "shakeupdate") {                       // x,y,trail,diagonal,magnification
                var u = event.data.split(",")
                var m = parseFloat(u[u.length - 1])
                if (!isNaN(m)) fx.cursorMag = m
                return
            }
            if (event.name === "shakeend") { fx.cursorMag = 1; return }
            if (event.name === "screencast") {                        // STATE,OWNER — not gated by games (can share while a game is up)
                var st = event.data.split(",")[0]
                var on = st === "1" || st === "true"
                fx.screencastCount = Math.max(0, fx.screencastCount + (on ? 1 : -1))
                return
            }
        }
    }
}
