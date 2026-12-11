pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "."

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
    readonly property var  btConnected: {
        for (var i = 0; i < btDevices.length; i++)
            if (btDevices[i].connected) return btDevices[i]
        return null
    }
    readonly property string btLabel: {
        if (!btEnabled) return Config.t("console.bt-disabled")
        if (btConnected) {
            var n = btConnected.name || Config.t("console.bt-device")
            if (btConnected.batteryAvailable) n += " · " + Math.round(btConnected.battery * 100) + "%"
            return n
        }
        return Config.t("console.bt-none")
    }
    function toggleBt() { if (btAdapter) btAdapter.enabled = !btAdapter.enabled }

    // ── do-not-disturb (Selene owns notifications; NotificationLayer reads this) ─
    property bool dnd: false
    function toggleDnd() { dnd = !dnd }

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
        running: state.nightAvailable && Config.nightMode === "auto"
        command: ["gammastep", "-l", Config.weatherLat + ":" + Config.weatherLon,
                  "-t", "6500:" + Config.nightTemp, "-m", "wayland"]
    }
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
            state.reconcileNight()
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
    function toggleKeepAwake() { keepAwake = !keepAwake }
    property Process inhibitProc: Process {
        running: state.keepAwake
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=Selene",
                  "--why=Selene keep-awake", "--mode=block", "sleep", "infinity"]
    }

    // ── screen recording (gpu-screen-recorder via scripts/record.sh) ────────
    // The recorder runs detached (must stop via SIGINT to finalise the mp4 — never owned by a
    // Process whose teardown SIGTERMs it), so reflect liveness by polling pgrep. Recording is only
    // ever started through Selene (tile / `record` IPC / toggleRecord), so an idle poll buys nothing:
    // the timer runs ONLY while recording (to catch an external stop) or briefly armed after a toggle
    // (to confirm the new state). At idle it's stopped → zero spawns. One startup probe catches a
    // recording already in flight from before a shell restart.
    property bool recording: false
    property bool _recArm: false
    property Timer recArmTimer: Timer { interval: 5000; onTriggered: state._recArm = false }
    property Process recPoll: Process {
        // match the full cmdline ([g]pu… bracket-trick avoids matching this poll's own sh -c;
        // `comm` is truncated to 15 chars so `pgrep -x gpu-screen-recorder` never matches).
        command: ["sh", "-c", "pgrep -f '[g]pu-screen-recorder' >/dev/null && echo 1 || echo 0"]
        stdout: SplitParser { onRead: function(l){ state.recording = (l.trim() === "1") } }
        Component.onCompleted: running = true   // one-shot startup probe
    }
    property Timer recTimer: Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: state.recording || state._recArm
        onTriggered: state.recPoll.running = true
    }
    function toggleRecord() {
        if (!Config.has("gpu-screen-recorder")) return   // no recorder installed — tile/IPC no-op
        Quickshell.execDetached(["sh", "-c",
            "SELENE_REC_FPS=" + Config.recordFps +
            " SELENE_REC_TARGET=" + Config.recordTarget +
            " SELENE_REC_AUDIO=" + (Config.recordAudio ? 1 : 0) +
            " bash " + Quickshell.shellPath("scripts/record.sh")])
        _recArm = true; recArmTimer.restart()   // arm the 2 s poll for ~5 s so the tile flips quickly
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
        function state(): string { return LunarConsoleState.keepAwake ? "on" : "off" }
    }

    // ── effective DND (manual + settings + "until" deadline + nightly schedule) ─
    readonly property bool dndScheduled:   { clockTick; return Config.dndSchedule && withinWindow(new Date(), Config.dndStart, Config.dndEnd) }
    readonly property bool dndUntilActive: { clockTick; return Config.dndUntil > Date.now() }
    readonly property bool dndEffective:   dnd || Config.dnd || dndUntilActive || dndScheduled
    function dndFor(minutes) { Config.dndUntil = Date.now() + minutes * 60000; Config.save() }
    function dndClear()      { Config.dndUntil = 0; dnd = false; Config.save() }

    // ── volume (native pipewire) ────────────────────────────────────────────
    readonly property var  sink: Pipewire.defaultAudioSink
    readonly property real volume: (sink && sink.audio) ? sink.audio.volume : 0
    readonly property bool muted:  (sink && sink.audio) ? sink.audio.muted  : false
    function setVolume(v) { if (sink && sink.audio) sink.audio.volume = Math.max(0, Math.min(1, v)) }
    function toggleMute()  { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    // keep the default sink's audio props live
    property PwObjectTracker sinkTracker: PwObjectTracker { objects: state.sink ? [state.sink] : [] }

    // ── microphone (native pipewire default source) ────────────────────────
    readonly property var  source: Pipewire.defaultAudioSource
    readonly property real micLevel: (source && source.audio) ? source.audio.volume : 0
    readonly property bool micMuted: (source && source.audio) ? source.audio.muted  : false
    function setMic(v)    { if (source && source.audio) source.audio.volume = Math.max(0, Math.min(1, v)) }
    function toggleMic()  { if (source && source.audio) source.audio.muted = !source.audio.muted }
    property PwObjectTracker srcTracker: PwObjectTracker { objects: state.source ? [state.source] : [] }

    // ── battery (UPower — absent on this desktop → pip renders "indisponible") ─
    readonly property var  batteryDev: UPower.displayDevice
    readonly property bool batteryPresent: batteryDev && batteryDev.isLaptopBattery && batteryDev.isPresent
    readonly property int  batteryPct: batteryPresent ? Math.round(batteryDev.percentage * 100) : 0
    readonly property bool batteryCharging: batteryPresent && batteryDev.state === UPowerDeviceState.Charging

    // ── screen capture (ring-2 "Capture" tap-to-fire) ──────────────────────
    property Process captureProc: Process {}
    function capture() {
        captureProc.command = ["sh", "-c", "grimblast copysave area 2>/dev/null || grim - | wl-copy"]
        captureProc.running = true
    }

    // ── brightness (ddcutil — external monitors, no laptop backlight) ────────
    // Local-first: the slider sets `brightness` immediately; writes are debounced.
    property int  brightness: 50
    property bool brightnessReady: false
    // /dev/i2c-* buses for external-monitor brightness — per-machine, from selene.json
    // (`ddcutil detect` finds them). Falls back to [4, 5] if the config key is absent.
    readonly property var ddcBuses: (Config.ddcBuses && Config.ddcBuses.length) ? Config.ddcBuses : [4, 5]

    property Process brightReadProc: Process {
        command: ["sh", "-c", "ddcutil --bus " + state.ddcBuses[0] + " getvcp 10 --brief 2>/dev/null | awk '{print $4}'"]
        stdout: SplitParser { onRead: function(l){
            var v = parseInt(l)
            if (!isNaN(v)) { state.brightness = v; state.brightnessReady = true }
        } }
    }
    function readBrightness() { if (!state.brightnessReady && Config.has("ddcutil")) state.brightReadProc.running = true }

    property Process brightWriteProc: Process {}
    property Timer brightDebounce: Timer {
        interval: 120
        onTriggered: {
            if (!Config.has("ddcutil")) return
            var cmd = ""
            for (var i = 0; i < state.ddcBuses.length; i++)
                cmd += "ddcutil --bus " + state.ddcBuses[i] + " setvcp 10 " + state.brightness + " 2>/dev/null & "
            cmd += "wait"
            state.brightWriteProc.command = ["sh", "-c", cmd]
            state.brightWriteProc.running = true
        }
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
                var parts = line.split(";")
                var out = []
                for (var i = 0; i < parts.length; i++) {
                    if (parts[i] === "") continue
                    out.push(Math.max(0, Math.min(1, parseFloat(parts[i]) / 100)))
                }
                if (out.length > 0) state.spectrum = out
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
                var parts = line.split(";")
                var out = []
                for (var i = 0; i < parts.length; i++) {
                    if (parts[i] === "") continue
                    out.push(Math.max(0, Math.min(1, parseFloat(parts[i]) / 100)))
                }
                if (out.length > 0) state.barSpectrum = out
            }
        }
        onRunningChanged: if (!running) state.barSpectrum = []
    }

    // ── media (mpris): most-recently-active playing player, else paused ─────
    readonly property var player: {
        var ps = Mpris.players ? Mpris.players.values : []
        var paused = null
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
    readonly property string mediaTitle:   mediaActive ? (player.trackTitle  || "") : ""
    readonly property string mediaArtist:  mediaActive ? (player.trackArtist || "") : ""
    readonly property real   mediaProgress: { _mediaTick; return (mediaActive && player.length > 0) ? Math.max(0, Math.min(1, player.position / player.length)) : 0 }

    // ── moon phase (same ephemeris as MoonWidget) ───────────────────────────
    readonly property double synodic:  29.53058867
    readonly property double knownNew: 2451550.1
    function phaseAt(date) {
        var jd = (date.getTime() / 86400000.0) + 2440587.5
        var age = ((jd - knownNew) % synodic + synodic) % synodic
        return age / synodic                       // 0 new … 0.5 full … 1 new
    }
    function illumAt(date) { return (1 - Math.cos(2 * Math.PI * phaseAt(date))) / 2 }
    function phaseName(p) {
        var names = [Config.t("console.phase-new"), Config.t("console.phase-waxing-crescent"), Config.t("console.phase-first-quarter"), Config.t("console.phase-waxing-gibbous"),
                     Config.t("console.phase-full"), Config.t("console.phase-waning-gibbous"), Config.t("console.phase-last-quarter"), Config.t("console.phase-waning-crescent")]
        return names[Math.floor((p * 8) + 0.5) % 8]
    }
}
