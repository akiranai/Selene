pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "."
import "../sun-logic.js" as Sun
import "../almanac-logic.js" as Almanac
import "../sound-logic.js" as Sound

// Single source of state for the Lunar Console (§4.3). The panel binds to these
// properties; the toggles/sliders call the mutators here. Native bindings are used
// where they exist and react instantly (wifi enable, bluetooth, volume, media);
// strings that are cheaper to poll (ssid) come from small processes.
QtObject {
    id: state

    // set by LunarConsole (Binding on visible) — gates the console-only pollers
    // (ssid); their triggeredOnStart refreshes them the moment the disc opens
    property bool consoleOpen: false

    // ── identity ──────────────────────────────────────────────────────────
    property string username: "user"

    // Called by the console when it opens — refresh the slow/polled values.
    function requestRefresh() {
        readBrightness()
        refreshNight()
    }

    property Process idProc: Process {
        running: true
        command: ["sh", "-c", "id -un"]
        stdout: SplitParser { onRead: function(l){ if (l.length) state.username = l } }
    }

    // ── wi-fi (Quickshell Networking via NetState — live, no polling) ──────────
    readonly property bool wifiEnabled: NetState.wifiEnabled
    readonly property string wifiSsid: NetState.ssid
    function toggleWifi() { NetState.toggleWifi() }

    // ── bluetooth (fully native) ────────────────────────────────────────────
    readonly property var  btAdapter: Bluetooth.defaultAdapter
    readonly property bool btEnabled: btAdapter ? btAdapter.enabled : false
    readonly property var  btDevices: btAdapter && btAdapter.devices ? btAdapter.devices.values : []
    // of the connected devices the one that must be charged first; "" without one
    readonly property string btLabel: {
        var all = btEnabled ? btDevices : [], left = function(d) { return d.batteryAvailable ? d.battery : 2 }, one = null
        for (var i = 0; i < all.length; i++) if (all[i].connected && (!one || left(all[i]) < left(one))) one = all[i]
        return !one ? "" : (one.name || Config.t("console.bt-device")) + (one.batteryAvailable ? " · " + Math.round(one.battery * 100) + "%" : "")
    }
    function toggleBt() { if (btAdapter) btAdapter.enabled = !btAdapter.enabled }

    // ── do-not-disturb (Selene owns notifications; NotificationLayer reads this) ─
    // one switch with Settings, so it survives a restart and either place can turn it off;
    // turning it off also ends a "for one hour"
    readonly property bool dnd: Config.dnd
    function toggleDnd() { if (Config.dnd || dndUntilActive) dndClear(); else { Config.dnd = true; Config.save() } }

    // ── night light (gammastep) — mode-driven: off | manual | auto | custom ──
    // nightAvailable is detected at runtime, so the console tile lights up the moment
    // gammastep is on PATH — no code change needed once it's installed.
    //   manual → one-shot warm now; off → reset.
    //   auto   → a persistent gammastep daemon does real sunset→sunrise transitions from
    //            the weather location (gammastep owns the gamma; the Process `running:`
    //            binding tears it down on mode change — gammastep resets gamma on exit).
    //   custom → the shared scheduler flips warm/neutral one-shots at nightStart/nightEnd.
    // Only ONE gammastep ever runs: the auto daemon is alive only in auto mode; manual/custom
    // use transient one-shots (-O/-x exit immediately). The console tile is a manual quick-toggle.
    property bool nightAvailable: false
    property Process nightDetect: Process {
        running: true
        command: ["sh", "-c", "command -v gammastep >/dev/null 2>&1 && echo yes || echo no"]
        stdout: SplitParser { onRead: function(l){ state.nightAvailable = (l.trim() === "yes") } }
    }
    onNightAvailableChanged: if (nightAvailable) reconcileTimer.restart()

    // auto: real solar transitions from the weather lat/lon (gammastep does the ephemeris)
    property Process nightDaemon: Process {
        running: state.nightAvailable && Config.nightMode === "auto" && !state._nightAgain
        onExited: state._nightAgain = false
        command: ["gammastep", "-l", Config.weatherLat + ":" + Config.weatherLon,
                  "-t", "6500:" + Config.nightTemp, "-m", "wayland"]
    }
    // another warmth or another place while the light is warm: at once
    property bool _nightAgain: false          // gammastep takes new numbers only when it starts
    property Connections nightWatch: Connections { target: Config; function onNightTempChanged() { nightChange.restart() } function onWeatherLatChanged() { nightChange.restart() } }
    property Timer nightChange: Timer { interval: 250; onTriggered: if (state.nightDaemon.running) state._nightAgain = true; else { state._nightWarmApplied = false; state.reconcileNight() } }
    // manual/custom: transient one-shots
    property Process nightOneShot: Process {}
    property bool _nightWarmApplied: false
    readonly property bool nightCustomActive: { clockTick; return Config.nightMode === "custom" && withinWindow(new Date(), Config.nightStart, Config.nightEnd) }
    readonly property bool nightShouldWarm: Config.nightMode === "manual" || nightCustomActive
    onNightShouldWarmChanged: reconcileTimer.restart()
    // tile/state: auto shows on whenever enabled; manual/custom track the warm state.
    readonly property bool nightOn: Config.nightMode === "auto" ? nightAvailable : nightShouldWarm
    property Timer reconcileTimer: Timer { interval: 280; onTriggered: state.reconcileNight() }
    function reconcileNight() {
        if (!nightAvailable) return
        if (Config.nightMode === "auto") { state._nightWarmApplied = false; return }   // daemon owns gamma
        if (nightShouldWarm === state._nightWarmApplied) return                          // no change → no flicker
        state._nightWarmApplied = nightShouldWarm
        nightOneShot.command = nightShouldWarm
            ? ["gammastep", "-P", "-O", String(Config.nightTemp)]   // reset+warm one-shot
            : ["gammastep", "-x"]                                   // neutral
        nightOneShot.running = true
    }
    // console tile: manual quick-toggle (manual ↔ off); auto/custom are chosen in Settings.
    function toggleNight() {
        if (!nightAvailable) return
        setNightMode(nightOn ? "off" : "manual")
    }
    function setNightMode(m) { Config.nightMode = m; Config.save(); reconcileTimer.restart() }
    function refreshNight() { nightDetect.running = true }

    // ── shared wall-clock scheduler (DND windows + custom night-light) ───────
    // One 30 s tick bumps clockTick so the withinWindow computeds re-evaluate, expires a
    // "DND until" deadline, and reconciles the night-light. Driven by the wall clock (not
    // elapsed counting) so it stays correct across the shell's no-hot-reload restarts.
    property double clockTick: 0
    property Timer schedTimer: Timer {
        interval: 30000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            state.clockTick = Date.now()
            if (Config.dndUntil > 0 && Config.dndUntil <= Date.now()) { Config.dndUntil = 0; Config.save() }
            state.reconcileNight(); state.reconcileBright()
        }
    }
    // true when `now` (Date) falls inside [start,end); handles windows that cross midnight.
    function withinWindow(now, startStr, endStr) {
        function mins(s) { var p = ("" + (s || "0:0")).split(":"); return (parseInt(p[0]) || 0) * 60 + (parseInt(p[1]) || 0) }
        var t = now.getHours() * 60 + now.getMinutes()
        var a = mins(startStr), b = mins(endStr)
        if (a === b) return false
        return a < b ? (t >= a && t < b) : (t >= a || t < b)
    }

    // ── keep-awake (idle inhibitor) ─────────────────────────────────────────
    // A logind idle+sleep inhibitor held by the shell. hypridle honours it, so this pauses
    // the screensaver/lock/DPMS timers AND blocks suspend without touching hypridle.conf.
    // NOT persisted: the held process dies with the shell, so off-after-restart is honest.
    property bool keepAwake: false
    property double keepAwakeUntil: 0          // epoch ms, 0 = until switched off
    onKeepAwakeChanged: if (!keepAwake) keepAwakeUntil = 0
    readonly property int keepAwakeLeft: { clockTick; return keepAwake && keepAwakeUntil > 0 ? Math.max(1, Math.ceil((keepAwakeUntil - Date.now()) / 60000)) : 0 }
    readonly property string keepAwakeText: keepAwakeLeft <= 0 ? "" : keepAwakeLeft < 60 ? keepAwakeLeft + " min" : Math.floor(keepAwakeLeft / 60) + " h " + ("0" + keepAwakeLeft % 60).slice(-2)
    function toggleKeepAwake() { keepAwake = !keepAwake }
    // minutes: 0 = until switched off, negative = off
    function keepAwakeFor(minutes) {
        keepAwakeUntil = minutes > 0 ? Date.now() + minutes * 60000 : 0
        keepAwake = minutes >= 0; clockTick = Date.now()
    }
    // the console tile's right-click: 30 min → 1 h → 2 h → 4 h → off
    function stepKeepAwake() { var l = keepAwake ? keepAwakeLeft : -1; keepAwakeFor(l < 0 ? 30 : l === 0 ? -1 : l <= 30 ? 60 : l <= 60 ? 120 : l <= 120 ? 240 : -1) }
    property Timer keepAwakeEnd: Timer {
        running: state.keepAwakeUntil > 0; repeat: true; interval: 5000      // wall clock, so a suspend does not stretch it
        onTriggered: if (Date.now() >= state.keepAwakeUntil) state.keepAwake = false
    }
    // "idle" only: it stops the PC from going to sleep by itself, never you (Suspend, the sleep timer, the lid)
    property Process inhibitProc: Process {
        running: state.keepAwake
        command: ["systemd-inhibit", "--what=idle", "--who=Selene",
                  "--why=Selene keep-awake", "--mode=block", "sleep", "infinity"]
    }

    // ── screen recording (gpu-screen-recorder via scripts/record.sh) ────────
    // The recorder runs detached (must stop via SIGINT to finalise the mp4 — never owned by a
    // Process whose teardown SIGTERMs it), so reflect liveness by polling `record.sh --status`. Recording is only
    // ever started through Selene (tile / `record` IPC / toggleRecord), so an idle poll buys nothing:
    // the timer runs ONLY while recording (to catch an external stop) or briefly armed after a toggle, then
    // often: the tile answers the press. At idle it's stopped → zero spawns. One startup probe catches a
    // recording already in flight from before a shell restart.
    property bool recording: false
    property bool _recArm: false
    property Timer recArmTimer: Timer { interval: 5000; onTriggered: state._recArm = false }
    property Process recPoll: Process {
        // record.sh knows which recorder is ours; another program's must not light the tile
        command: ["bash", Quickshell.shellPath("scripts/record.sh"), "--status"]
        stdout: SplitParser { onRead: function(l){ state.recording = (l.trim() === "recording") } }
        Component.onCompleted: running = true   // one-shot startup probe
    }
    property Timer recTimer: Timer {
        interval: state._recArm ? 300 : 2000; repeat: true; triggeredOnStart: true
        running: state.recording || state._recArm
        onTriggered: state.recPoll.running = true
    }
    // region: "WxH+X+Y" on the desktop, chosen with the capture tool
    function recordArea(region) { toggleRecord(region) }
    function toggleRecord(region) {
        if (!Config.has("gpu-screen-recorder")) return   // no recorder installed — tile/IPC no-op
        if (!recording && !region && Config.recordTarget === "region") { CaptureState.open("record"); return }
        var env = ["SELENE_REC_FPS=" + Config.recordFps, "SELENE_REC_TARGET=" + Config.recordTarget, "SELENE_REC_AUDIO=" + (Config.recordAudio ? 1 : 0), "SELENE_REC_MIC=" + (Config.recordMic ? 1 : 0)]
        if (/^\d+x\d+[+]-?\d+[+]-?\d+$/.test(region || "")) env.push("SELENE_REC_REGION=" + region)
        Quickshell.execDetached(["env"].concat(env, ["bash", Quickshell.shellPath("scripts/record.sh")]))
        _recArm = true; recArmTimer.restart()
        recPoll.running = true                   // optimistic re-poll
    }
    // IPC lives here (not shell.qml): this singleton isn't in shell.qml's root scope.
    //   qs ipc -c selene call record toggle   ·   qs ipc -c selene call keepawake toggle
    property IpcHandler recordIpc: IpcHandler {
        target: "record"
        function toggle(): void { LunarConsoleState.toggleRecord() }
        function state(): string { return LunarConsoleState.recording ? "recording" : "idle" }
    }
    property IpcHandler keepAwakeIpc: IpcHandler {
        target: "keepawake"
        function toggle(): void { LunarConsoleState.toggleKeepAwake() }
        function during(minutes: int): void { LunarConsoleState.keepAwakeFor(minutes) }
        function state(): string { return LunarConsoleState.keepAwake ? "on" : "off" }
    }

    // ── effective DND (manual + settings + "until" deadline + nightly schedule) ─
    readonly property bool dndScheduled:   { clockTick; return Config.dndSchedule && withinWindow(new Date(), Config.dndStart, Config.dndEnd) }
    readonly property bool dndUntilActive: { clockTick; return Config.dndUntil > Date.now() }
    readonly property bool dndEffective:   dnd || dndUntilActive || dndScheduled || (Config.focusQuiet && AlmanacState.focusing)
    function dndFor(minutes) { Config.dndUntil = Date.now() + minutes * 60000; Config.save() }
    // silent although the switch is off: say who asked for it (a click cannot end those)
    readonly property string dndWhy: dnd || dndUntilActive ? "" : dndScheduled ? Config.t("console.toggle-silence") + " → " + Config.hm(Config.dndEnd) : dndEffective ? Config.t("console.toggle-silence") + " · " + Config.t("almanac.focus") : ""
    function dndClear()      { Config.dndUntil = 0; Config.dnd = false; Config.save() }

    // ── volume (native pipewire) ────────────────────────────────────────────
    readonly property var  sink: Pipewire.defaultAudioSink
    readonly property bool volKnown: !!sink && !!sink.audio
    readonly property real volume: (sink && sink.audio) ? sink.audio.volume : 0
    readonly property bool muted:  (sink && sink.audio) ? sink.audio.muted  : false
    function setVolume(v) { if (sink && sink.audio) sink.audio.volume = Math.max(0, Math.min(1, v)) }
    function toggleMute()  { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    // keep the default sink's audio props live
    property PwObjectTracker sinkTracker: PwObjectTracker { objects: state.sink ? [state.sink] : [] }

    // ── microphone (native pipewire default source) ────────────────────────
    readonly property var  source: Pipewire.defaultAudioSource
    readonly property bool micKnown: !!source && !!source.audio        // no microphone, or one made by a program (Audio/Source/Virtual): Quickshell cannot read those
    readonly property real micLevel: (source && source.audio) ? source.audio.volume : 0
    readonly property bool micMuted: (source && source.audio) ? source.audio.muted  : false
    function setMic(v)    { if (source && source.audio) source.audio.volume = Math.max(0, Math.min(1, v)) }
    function toggleMic()  { if (source && source.audio) source.audio.muted = !source.audio.muted }
    property PwObjectTracker srcTracker: PwObjectTracker { objects: state.source ? [state.source] : [] }

    // ── restart into the firmware settings (UEFI) — only where the machine can ──
    property bool canFirmware: false
    property Process fwProc: Process {
        running: true
        command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "CanRebootToFirmwareSetup"]
        stdout: SplitParser { onRead: function(l) { state.canFirmware = l.indexOf('"yes"') >= 0 || l.indexOf('"challenge"') >= 0 } }
    }

    // ── screen capture (ring-2 "Capture" tap-to-fire) ──────────────────────
    function capture() { CaptureState.open("picture") }

    // ── brightness (scripts/brightness.sh — built-in panel and/or external monitors) ──
    // Local-first: the slider sets `brightness` immediately; writes are debounced.
    property int  brightness: 50
    property bool brightnessReady: false
    readonly property bool canBright: Config.has("ddcutil") || Config.has("brightnessctl")
    onCanBrightChanged: readBrightness()   // the tool scan lands after startup
    // the script finds the screens itself; selene.json's ddcBuses overrides which monitors
    readonly property var _brightCmd: ["env", "SELENE_DDC_BUSES=" + (Config.ddcBuses || []).join(" "),
                                       "bash", Quickshell.shellPath("scripts/brightness.sh")]

    readonly property var _trims: { var t = Config.brightTrim || ({}), o = []; for (var k in t) if (t[k]) o.push(k + ":" + t[k]); return o }
    // the screens by name, looked up when Settings shows them (["DP-1", "panel"])
    property var brightScreens: []
    property Process brightListProc: Process {
        command: state._brightCmd.concat(["screens"])
        stdout: StdioCollector { onStreamFinished: { var l = text.trim(); state.brightScreens = l ? l.split("\n") : [] } }
    }
    function listScreens() { if (canBright) brightListProc.running = true }
    function screenLevel(name) { return Math.max(1, Math.min(100, brightness + ((Config.brightTrim || ({}))[name] || 0))) }
    function setScreenLevel(name, pct) {
        var t = Object.assign({}, Config.brightTrim || ({})), d = Math.round(pct) - brightness
        if (d) t[name] = d; else delete t[name]
        Config.brightTrim = t; Config.save(); brightnessReady = true; brightDebounce.restart()
    }
    // day and night levels: applied once when the sun crosses the horizon (or at the first look
    // after a boot), so a level chosen by hand stays until then
    function reconcileBright() {
        if (!Config.brightAuto || !canBright) return
        var p = Sun.isNight(new Date(), Config.weatherLat, Config.weatherLon) ? "night" : "day"
        if (p === Config.brightPart) return
        Config.brightPart = p; Config.save(); setBrightness(p === "night" ? Config.brightNight : Config.brightDay)
    }
    property Process brightReadProc: Process {
        command: state._brightCmd.concat(["get"], state._trims)
        stdout: SplitParser { onRead: function(l){
            var v = parseInt(l)
            if (!isNaN(v)) { state.brightness = v; state.brightnessReady = true }
        } }
    }
    function readBrightness() { if (!state.brightnessReady && state.canBright) state.brightReadProc.running = true }

    property Process brightWriteProc: Process {}
    property Timer brightDebounce: Timer {
        interval: 120
        onTriggered: {
            if (!state.canBright) return
            if (state.brightWriteProc.running) { restart(); return }   // a monitor is still answering
            state.brightWriteProc.command = state._brightCmd.concat(["set", String(state.brightness)], state._trims)
            state.brightWriteProc.running = true
        }
    }
    // brightness keys: every screen moves together, like the slider
    //   qs ipc -c selene call brightness step 5   ·   … step -5
    property IpcHandler brightIpc: IpcHandler {
        target: "brightness"
        function step(d: int): int {
            if (state.brightnessReady) state.setBrightness(state.brightness + d); else state.readBrightness()
            return state.brightness
        }
        function get(): int { return state.brightness }
    }
    function setBrightness(pct) {
        state.brightness = Math.max(0, Math.min(100, Math.round(pct)))
        state.brightnessReady = true
        state.brightDebounce.restart()
    }

    // ── audio spectrum (cava → circular waveform aura in the orrery) ────────
    // The console sets cavaActive = (open && a player is playing). cava only runs then.
    property bool cavaActive: false
    readonly property int cavaBands: 48
    property var spectrum: []                       // cavaBands values, each 0..1
    property Process cavaProc: Process {
        running: state.cavaActive
        command: ["sh", "-c", "cava -p \"$HOME/.config/selene/cava-orrery.conf\""]
        stdout: SplitParser {
            onRead: function(line) {
                var l = Sound.levels(line); if (l && state.cavaActive) state.spectrum = l      // a last line may come after the end
            }
        }
    }
    onCavaActiveChanged: if (!cavaActive) spectrum = []

    // ── bar audio (persistent low-rate cava → the always-visible moon pulses with
    // the beat, Console open or not). Runs only while a player is actually playing
    // and Config.barPulse is on — off ⇒ no process spawned (zero cost). Separate,
    // low-rate config so it's cheap; the orrery keeps its own 48-band feed. ──
    property var barSpectrum: []
    readonly property real barAvgAmp: {
        var s = barSpectrum
        if (!s || !s.length) return 0
        var sum = 0; for (var i = 0; i < s.length; i++) sum += s[i]
        return sum / s.length
    }
    property Process barCavaProc: Process {
        running: Config.barPulse && Config.animations && state.mediaPlaying
        command: ["sh", "-c", "cava -p \"$HOME/.config/selene/cava-bar.conf\""]
        stdout: SplitParser {
            onRead: function(line) {
                var l = Sound.levels(line); if (l) state.barSpectrum = l
            }
        }
        onRunningChanged: if (!running) state.barSpectrum = []
    }

    // ── media (mpris): most-recently-active playing player, else paused ─────
    // …unless one was picked by hand (pickPlayer); the pick ends when that player closes
    property string pinnedPlayer: ""
    readonly property int playerCount: Mpris.players ? Mpris.players.values.length : 0
    readonly property string playerName: player ? (player.identity || "") : ""
    function pickPlayer() {
        var ps = Mpris.players ? Mpris.players.values : []
        if (ps.length < 2) return
        var i = ps.indexOf(player)
        pinnedPlayer = ps[(i + 1) % ps.length].dbusName
    }
    property IpcHandler mediaIpc: IpcHandler {
        target: "media"
        function next(): string { state.pickPlayer(); return state.playerName }
        // the media keys: the player shown in the bar, not whichever playerctl finds first
        function toggle(): string { if (!state.player) return "none"; state.player.togglePlaying(); return "ok" }
        function skip(): string { if (!state.player) return "none"; state.player.next(); return "ok" }
        function back(): string { if (!state.player) return "none"; state.player.previous(); return "ok" }
        function stop(): string { if (!state.player) return "none"; state.player.stop(); return "ok" }
    }
    readonly property var player: {
        var ps = Mpris.players ? Mpris.players.values : []
        var paused = null
        if (pinnedPlayer) for (var k = 0; k < ps.length; k++) if (ps[k].dbusName === pinnedPlayer) return ps[k]
        for (var i = 0; i < ps.length; i++) {
            if (ps[i].playbackState === MprisPlaybackState.Playing) return ps[i]
            if (!paused) paused = ps[i]
        }
        return paused
    }
    // bar-friendly media fields (MediaComet) — no Mpris import needed downstream.
    property int _mediaTick: 0
    // Force a DBus position re-poll each tick. Quickshell only refreshes `player.position`
    // when the player emits MPRIS Seeked or we explicitly call positionChanged(). Spotify
    // self-reports, so its cached position advances; browsers (YouTube/Chromium/Firefox)
    // do NOT emit Seeked during playback, so without this their progress freezes. Gated on
    // mediaPlaying so we don't poll DBus while paused (position holds at its last value).
    property Timer _mediaTimer: Timer {
        running: state.mediaPlaying; repeat: true; interval: 1000
        onTriggered: { if (state.player) state.player.positionChanged(); state._mediaTick++ }
    }
    readonly property bool   mediaActive:  !!player
    readonly property bool   mediaPlaying: mediaActive && player.playbackState === MprisPlaybackState.Playing
    // in the bar only while there is something to go on with: a film at its end, a stopped player or one that has been silent
    // for ten minutes leaves it. The Console and the media keys still reach it.
    readonly property bool   mediaOver:    mediaActive && !mediaPlaying && (player.playbackState === MprisPlaybackState.Stopped || player.length > 0 && player.position >= player.length - 1.5)
    property bool            mediaSilent:  false
    readonly property bool   mediaShown:   mediaActive && !mediaOver && !mediaSilent
    readonly property bool   _quiet:       mediaActive && !mediaPlaying
    on_QuietChanged: mediaSilent = false       // not by the timer's own running: that also changes when it has struck
    property Timer _silence: Timer { interval: 600000; running: state._quiet; onTriggered: state.mediaSilent = true }
    readonly property string mediaTitle:   mediaActive ? (player.trackTitle  || "") : ""
    readonly property string mediaArtist:  mediaActive ? (player.trackArtist || "") : ""
    readonly property real   mediaProgress: { _mediaTick; return (mediaActive && player.length > 0) ? Math.max(0, Math.min(1, player.position / player.length)) : 0 }

    // ── moon phase ── 0 new … 0.5 full … 1 new
    function phaseAt(date) { return Almanac.phaseAt(date.getTime()) }
    function illumAt(date) { return (1 - Math.cos(2 * Math.PI * phaseAt(date))) / 2 }
    function phaseName(p) {
        var names = [Config.t("console.phase-new"), Config.t("console.phase-waxing-crescent"), Config.t("console.phase-first-quarter"), Config.t("console.phase-waxing-gibbous"),
                     Config.t("console.phase-full"), Config.t("console.phase-waning-gibbous"), Config.t("console.phase-last-quarter"), Config.t("console.phase-waning-crescent")]
        return names[Math.floor((p * 8) + 0.5) % 8]
    }
}
