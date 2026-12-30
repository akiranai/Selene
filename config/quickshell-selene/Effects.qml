pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQml.Models
import "paint-logic.js" as Paint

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
        return _gameClass(a.appId)
    }
    function _gameClass(id) { return /^(steam_app_|gamescope|cs2|hl_|gz|.*\.exe)/.test(id || "") }

    // the stricter answer, for what must not hang on a mere full screen window (idle times and lock): a game by its class, or
    // by what scripts/is-game.sh finds. It is asked once for each window, the first time it fills the screen in front
    readonly property bool gameForSure: {
        _answers
        if (!gamesActive) return false
        var a = ToplevelManager.activeToplevel
        if (_gameClass(a.appId)) return true
        for (var i = 0; i < asked.count; i++) { var o = asked.objectAt(i); if (o && o.modelData === a) return o.yes }
        return false
    }
    property int _answers: 0
    property Instantiator asked: Instantiator {
        model: ToplevelManager.toplevels
        delegate: Process {
            required property Toplevel modelData
            property bool done: false
            property bool yes: false
            readonly property bool due: !done && fx.gamesActive && ToplevelManager.activeToplevel === modelData && !fx._gameClass(modelData.appId)
            onDueChanged: if (due) running = true
            Component.onCompleted: if (due) running = true
            command: ["bash", Quickshell.shellPath("scripts/is-game.sh")]
            stdout: StdioCollector { onStreamFinished: {
                if (ToplevelManager.activeToplevel !== modelData) return      // another window came to the front meanwhile: asked again next time
                done = true; yes = text.trim() === "yes"; fx._answers++
            } }
        }
        onObjectAdded: fx._answers++
    }

    // single long-lived cursor poll (rate follows Config.animFps); paused in games and when no overlay needs it.
    // NOTE: this stays a poll on purpose — the cursor-trail overlay is click-through
    // (empty input mask) so native QML pointer handlers never see motion, and Hyprland's
    // socket2 has no cursor-move event. Polling is the only option here.
    // The loop exits if hyprctl ever fails (compositor gone) instead of spinning forever.
    property bool trailWanted: false
    property bool _pollBounce: false       // brief drop to restart the poller on rate change
    // the pointer is somewhere else. hopped: no hand did that, Hyprland put it there (focus by keyboard, the other screen)
    signal cursorMoved(bool hopped)
    property real _pace: 0                 // px in a millisecond, at the last place that was read
    property real _paceEnds: 0             // from then on the last movement says nothing any more
    property real _movedAt: 0
    readonly property int _pollRate: Math.min(144, Math.max(20, Config.animFps))
    // A hand starts slowly, so a long way out of nothing is a hop; a long way after a fast one is a hand, or this reader was late.
    // Only changes are read: after a rest the way was made since the last reading. Right after a hop a second long way is a hand, too
    function _isHop(way, now) {
        var each = 1000 / _pollRate, gap = Math.max(4, now - _movedAt), hop = way > Math.max(120, 13 * each) && way > 6 * (now < _paceEnds ? _pace * gap : 0)
        _pace = way / Math.min(gap, each); _movedAt = now; _paceEnds = now + (hop ? 3 * each : 200); return hop
    }
    // which trail follows the pointer (overlays/trails): the chosen one, or the one of the season
    readonly property var trailUsual: ({ spring: "blossom", summer: "fireflies", autumn: "mist", winter: "aurora" })      // spring … winter, as Paint.seasonOf counts
    readonly property var trailSeasons: Object.keys(trailUsual).map(function(s) { var k = (Config.cursorTrailYear || {})[s]; return k !== "season" && Config.kinds.cursorTrailStyle.indexOf(k) > 0 ? k : fx.trailUsual[s] })
    readonly property string trailKind: Config.cursorTrailStyle === "season" ? trailSeasons[fxSeason] : Config.cursorTrailStyle
    property Process cursorProc: Process {
        property bool fresh: true              // where it is after a start is no movement
        running: !fx._pollBounce && fx.trailWanted && Config.animations && Config.cursorTrail && !fx.gamesActive && !Motion.covered      // no trail is to be seen under the lock
        onRunningChanged: fresh = true
        command: ["python3", Quickshell.shellPath("scripts/cursor-poll.py"),
                  "" + fx._pollRate]
        stdout: SplitParser {
            onRead: function(l) {
                var p = l.split(","); if (p.length !== 2) return
                var x = parseInt(p[0]), y = parseInt(p[1]), hop = fx._isHop(Math.hypot(x - fx.cx, y - fx.cy), Date.now()) || fx.cursorProc.fresh
                fx.cursorProc.fresh = false; fx.cx = x; fx.cy = y; fx.cursorMoved(hop)
            }
        }
    }
    // a command-binding change alone doesn't restart a running Process — bounce it
    property Timer pollBounceTimer: Timer { interval: 60; onTriggered: fx._pollBounce = false }
    property Connections fpsConn: Connections {
        target: Config
        function onAnimFpsChanged() { fx._pollBounce = true; fx.pollBounceTimer.restart() }
    }

    // ── what a click leaves (overlays/trails/Touch.qml) ────────────────────
    // Hyprland itself says where the left button is pressed: a second binding on it, which lets the click through to everybody else and starts no program. It is there only while it is needed.
    // A reload of hyprland.lua forgets it (configreloaded). If the shell ends without taking it away, it goes on telling an empty room; the next shell finds it by its name, or at the first click
    signal clicked(real x, real y)
    readonly property bool clickWanted: Config.cursorClick !== "none" && Config.animations && !gamesActive
    onClickWantedChanged: clickTimer.restart()
    property Timer clickTimer: Timer {
        interval: 150
        onTriggered: Quickshell.execDetached(["hyprctl", "eval", 'if selene_click then selene_click:remove(); selene_click = nil end'
            + (fx.clickWanted ? ' selene_click = hl.bind("mouse:272", function() local p = hl.get_cursor_pos(); if p then hl.dispatch(hl.dsp.event(string.format("selene-click,%.1f,%.1f", p.x, p.y))) end end, { non_consuming = true, ignore_mods = true })' : "")])
    }

    // ── dynamic-cursors plugin bridge (§5.3) ───────────────────────────────
    // The hypr-dynamic-cursors plugin owns the pointer pose (rotate/tilt/stretch)
    // and shake-to-magnify; we push Selene's knobs into it via `hyprctl eval`
    // (`hyprctl keyword` is rejected by the Lua config) and listen to its shake
    // IPC on socket2: shakestart / shakeupdate>>x,y,trail,diagonal,MAGNIFICATION /
    // shakeend. The trail leaves the pointer further back while it is large, and star dust falls from it.
    signal cursorShaken(real x, real y)       // each picture while it is larger than usual: where its tip is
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
        if (!dynCursorsActive) return        // unknown keys would only fill hyprctl configerrors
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
        function onCursorTrailStyleChanged()   { fx.fxDay = Date.now() }
        function onCursorClickChanged()        { fx.fxDay = Date.now() }
        function onCursorDustKindChanged()     { fx.fxDay = Date.now() }
        function onCursorDynModeChanged()      { fx.dynModeTimer.restart() }
        function onCursorRotateLengthChanged() { fx.dynApplyTimer.restart() }
        function onCursorTiltFullChanged()     { fx.dynApplyTimer.restart() }
        function onCursorTiltLimitChanged()    { fx.dynApplyTimer.restart() }
        function onCursorStretchLimitChanged() { fx.dynApplyTimer.restart() }
        function onCursorShakeChanged()        { fx.dynApplyTimer.restart() }
    }
    Component.onCompleted: probeDynCursors()
    onDynCursorsActiveChanged: applyDynCursors()
    onWindowFxActiveChanged: applyWindowFx()

    // ── window open/close effects (hyprimate compositor plugin) ────────────
    // hyprimate plays shader effect packages on window open/close. Selene's
// effects live as packages in ~/.config/hypr/effects/<name>/ (effect.json +
    // GLSL). hyprland.lua selects them at parse time from selene.json; this bridge
    // re-pushes live through `hyprctl eval` so picker/slider changes land without
    // a reload, and feeds the live palette in as package parameters. hyprimate
    // builds close on Hyprland's native fade, so "none" just hands back to it.
    // The same dynProbe as above tells us whether the plugin is loaded.
    property bool windowFxActive: false
    readonly property string fxDir: Quickshell.env("HOME") + "/.config/hypr/effects/"
    // every effect and its looks (a folder each in hypr/effects); of several, chance takes one for every window
    readonly property var fxLooks: ({
        void: ["void"], blossom: ["blossom"], butterflies: ["butterflies-dance", "butterflies-spiral", "butterflies-flight"], aurora: ["aurora-crown", "aurora-wave"],
        starlight: ["starlight"], stardust: ["stardust"], leaves: ["leaves-ring", "leaves-gust"], fireflies: ["fireflies-circle", "fireflies-strands"] })
    readonly property var fxAll: Object.keys(fxLooks)
    readonly property var fxSeasons: ["blossom", "fireflies", "leaves", "aurora"]          // spring … winter, as Paint.seasonOf counts
    readonly property var fxGuests: ["butterflies", "starlight", "void", "stardust"]     // those without a season: each drops in now and then in one
    property double fxDay: Date.now()
    readonly property int fxSeason: Paint.seasonOf(fxDay, Config.weatherLat < 0)
    onFxSeasonChanged: if (Config.fxWay === "season") fxApplyTimer.restart()
    property Timer fxDayTimer: Timer { interval: 1800000; repeat: true; running: true; onTriggered: fx.fxDay = Date.now() }     // windows, trails, leaves, the twig and the dust of a shaken pointer may all follow the year
    // Every event has its next look ready: _fxNow. _fxWas says for which choice it was drawn. "each" goes through all looks before one comes again.
    property var _fxBag: ({ open: [], close: [] })
    property var _fxNow: ({ open: "", close: "" })
    property var _fxWas: ({ open: "", close: "" })
    function _fxFrom(event) {       // which effect the settings ask for
        if (Config.fxWay === "none" || !Config.animations) return "none"
        if (Config.fxWay === "season") return fxSeasons[fxSeason]
        if (Config.fxWay === "each") return "each"
        var n = event === "open" ? Config.fxOpenEffect : Config.fxCloseEffect
        return n === "none" || fxLooks[n] ? n : "void"      // a name from an older Selene
    }
    function _fxDraw(event) {
        var from = _fxFrom(event), before = _fxNow[event], bag
        _fxWas[event] = from
        if (from === "none") { _fxNow[event] = "none"; return }
        if (from === "each") {
            bag = _fxBag[event]
            if (!bag.length) {
                bag = [].concat.apply([], fxAll.map(function(n) { return fx.fxLooks[n] }))
                for (var i = bag.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = bag[i]; bag[i] = bag[j]; bag[j] = t }
                if (bag[bag.length - 1] === before) bag.unshift(bag.pop())      // not the same one twice in a row
            }
            _fxNow[event] = bag.pop(); _fxBag[event] = bag
            return
        }
        bag = fxLooks[Config.fxWay === "season" && Config.fxVisits && Math.random() < 0.1 ? fxGuests[fxSeason] : from]
        if (bag.length > 1) bag = bag.filter(function(n) { return n !== before })
        _fxNow[event] = bag[Math.floor(Math.random() * bag.length)]
    }
    function _fxTurns(event) { var n = _fxFrom(event); return n === "each" || n !== "none" && (fxLooks[n].length > 1 || Config.fxWay === "season" && Config.fxVisits) }
    // The next look, once nothing opens or closes any more: preparing it takes a moment, and never in a game.
    property var _fxSeen: ({})
    property Timer fxDrawTimer: Timer {
        interval: Math.max(Config.fxOpenMs, Config.fxCloseMs) + 300
        onTriggered: if (!fx.gamesActive) {
            var old = fx._fxNow.open + fx._fxNow.close
            for (var e in fx._fxSeen) if (fx._fxTurns(e)) fx._fxDraw(e)
            fx._fxSeen = {}
            if (fx._fxNow.open + fx._fxNow.close !== old) fx.applyWindowFx()
        }
    }
    onGamesActiveChanged: if (!gamesActive && Object.keys(_fxSeen).length) fxDrawTimer.restart()
    function _fxFor(event) { if (!_fxNow[event] || _fxWas[event] !== _fxFrom(event)) _fxDraw(event); return _fxNow[event] }
    function _rgb(c) { c = Qt.color(c); return [c.r, c.g, c.b].map(function(v) { return Math.round(v * 1000) / 1000 }) }
    function _fxParams() {
        if (!Config.fxThemeColors) return "{}"
        var p = Paint.named(Painted.night)       // where a palette change is going, not where it is just now
        return JSON.stringify({
            uGold: _rgb(Theme.gold), uAstral: _rgb(Theme.astral), uVoid: _rgb(Theme.void_), uCyan: _rgb(Theme.cyan), uAurora: _rgb(Theme.aurora), uMagenta: _rgb(Theme.magenta),
            uShade: _rgb(p.tones[0]), uMid: _rgb(p.tones[1]), uLight: _rgb(p.tones[2]), uSky: _rgb(p.sky[0]), uLow: _rgb(p.sky[1]), uHaze: _rgb(p.sky[2]),
            uGlowLow: _rgb(p.sky[3]), uGlowHigh: _rgb(p.sky[4]), uWarm: _rgb(p.warm) })
    }
    function _fxEvent(event, ms) {
        var n = _fxFor(event)
        return n === "none" ? '{ enabled = false, style = "" }'
             : '{ enabled = true, style = "", effect = "' + fxDir + n + '/effect.json", effect_duration = ' + Math.round(ms) + ", effect_parameters = '" + _fxParams() + "' }"
    }
    // the master switch covers Hyprland's own window motion too
    function applyMotion() { Quickshell.execDetached(["hyprctl", "eval", "hl.config({ animations = { enabled = " + Config.animations + " } })"]); applyWindowFx() }
    function applyWindowFx() {
        if (!windowFxActive) return
        Quickshell.execDetached(["hyprctl", "eval", 'hl.config({ plugin = { hyprimate = { window = { open = ' + _fxEvent("open", Config.fxOpenMs) + ', close = ' + _fxEvent("close", Config.fxCloseMs) + ' } } } })'])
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
        function onAnimationsChanged()    { fx.applyMotion() }
        function onFxWayChanged()         { fx.fxDay = Date.now(); fx.fxApplyTimer.restart() }
        function onFxVisitsChanged()      { fx._fxWas = { open: "", close: "" }; fx.fxApplyTimer.restart() }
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
            // a reload re-parses hyprland.lua, which sets the effects but not the palette, and knows nothing of the click
            if (event.name === "configreloaded") { fx.fxApplyTimer.restart(); if (fx.clickWanted) fx.clickTimer.restart(); return }
            if (event.name === "custom" && event.data.indexOf("selene-click,") === 0) {
                var at = event.data.split(","); if (fx.clickWanted) fx.clicked(parseFloat(at[1]), parseFloat(at[2])); else fx.clickTimer.restart()
                return
            }
            if (event.name === "openwindow" || event.name === "closewindow") {
                var way = event.name === "openwindow" ? "open" : "close"
                if (fx.windowFxActive && fx._fxTurns(way)) { fx._fxSeen[way] = true; fx.fxDrawTimer.restart() }
                return
            }
            if (event.name === "shakestart") { fx.cursorMag = 1; return }
            if (event.name === "shakeupdate") {                       // x,y,trail,diagonal,magnification
                var u = event.data.split(",")
                var m = parseFloat(u[u.length - 1])
                if (!isNaN(m)) fx.cursorMag = m
                fx.cursorShaken(parseFloat(u[0]), parseFloat(u[1]))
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
