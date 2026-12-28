pragma Singleton
import "."
import "history-logic.js" as History
import "battery-logic.js" as Warn
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// Laptop — battery, power profile, charge limit and keyboard light. On a machine without a
// battery `present` is false and nothing in the shell shows or polls.
//   SELENE_FAKE_BATTERY=37   pretends to be a laptop at 37% (looks and tests on a desktop;
//                            nothing is written to the system)
//   qs ipc -c selene call laptop warn 5      shows the warning of 20, 10 or 5 % without an empty battery
//   qs ipc -c selene call laptop state   ·   … nextProfile   ·   … nextKbd
Singleton {
    id: root
    readonly property int  _fake: parseInt(Quickshell.env("SELENE_FAKE_BATTERY") || "-1")
    readonly property bool fake: _fake >= 0
    readonly property var  dev: UPower.displayDevice
    readonly property bool present: fake || (!!dev && dev.isLaptopBattery && dev.isPresent)

    // ── battery ─────────────────────────────────────────────────────────────
    readonly property int  pct: fake ? _fake : present ? Math.round(dev.percentage * 100) : 0
    readonly property bool charging: !fake && present && dev.state === UPowerDeviceState.Charging
    readonly property bool plugged: !fake && !UPower.onBattery
    readonly property bool onBattery: present && !plugged
    readonly property int  seconds: fake ? 9000 : !present ? 0 : charging ? dev.timeToFull : dev.timeToEmpty
    readonly property bool low:      onBattery && pct <= 20
    readonly property bool critical: onBattery && pct <= 10
    readonly property color tint: critical ? Theme.rose : low ? Theme.gold : charging ? Theme.aurora : Theme.crystalGlow
    // ── how it is doing: watts now, health, the last 24 hours (UPower keeps that record) ──
    readonly property var  cell: { var l = UPower.devices ? UPower.devices.values : []; for (var i = 0; i < l.length; i++) if (l[i] && l[i].isLaptopBattery) return l[i]; return null }
    readonly property real watts: fake ? 8.4 : present && dev ? Math.abs(dev.changeRate) : 0
    readonly property int  health: fake ? 91 : cell && cell.healthSupported ? Math.round(cell.healthPercentage) : 0       // 0: not told
    property var history: []         // [{ t, v, up }] oldest first
    function readHistory() {
        if (fake) { var n = Math.floor(Date.now() / 1000), l = []; for (var i = 96; i >= 0; i--) if (i < 60 || i > 74) l.push({ t: n - i * 900, v: i > 74 ? 90 - (96 - i) * 2 : i > 40 ? 45 + (60 - i) * 2.4 : 92 - (40 - i) * 1.35, up: i <= 60 && i > 40 }); history = l; return }
        if (cell && !past.running) past.running = true
    }
    Process {
        id: past
        command: ["busctl", "--json=short", "call", "org.freedesktop.UPower", "/org/freedesktop/UPower/devices/battery_" + (root.cell ? String(root.cell.nativePath).replace(/[^A-Za-z0-9]/g, "_") : ""),
                  "org.freedesktop.UPower.Device", "GetHistory", "suu", "charge", "86400", "200"]
        stdout: StdioCollector { onStreamFinished: root.history = History.parse(text) }
    }
    // "3 h 20" / "45 min", "" while the estimate is still settling
    readonly property string timeText: {
        if (seconds < 60) return ""
        var m = Math.round(seconds / 60), h = Math.floor(m / 60)
        return h > 0 ? h + " h " + ("0" + (m % 60)).slice(-2) : m + " min"
    }
    readonly property string stateText: {
        if (charging) return Config.t("laptop.charging") + (timeText ? " · " + timeText : "")
        if (plugged)  return Config.t("laptop.plugged")
        return timeText ? Config.t("laptop.left").replace("%1", timeText) : Config.t("laptop.onBattery")
    }

    // one warning per threshold per discharge; the last says what the system does when it is empty
    property int _warned: 100
    property string emptyAction: ""      // UPower's: PowerOff, Hibernate, HybridSleep, Suspend, Ignore
    onPctChanged: _warn()
    onOnBatteryChanged: { if (!onBattery) _warned = 100; _warn() }
    function _warn() {
        if (fake || !onBattery) return
        var t = Warn.due(pct, _warned); if (!t) return
        _warned = t; notice(t, pct)
    }
    function notice(t, level) {
        var off = t <= 5 ? Warn.ending(emptyAction) : ""
        Quickshell.execDetached(["notify-send", "-a", "Selene", "-i", "battery-caution", "-u", t <= 10 ? "critical" : "normal",
            Config.t(t <= 10 ? "laptop.criticalTitle" : "laptop.lowTitle"),
            (off ? Config.t("laptop." + off) + "\n" : "") + Config.t("laptop.lowBody").replace("%1", String(level)) + (timeText ? " · " + stateText : "")])
    }
    Process {
        running: root.present && !root.fake
        command: ["busctl", "--json=short", "call", "org.freedesktop.UPower", "/org/freedesktop/UPower", "org.freedesktop.UPower", "GetCriticalAction"]
        stdout: StdioCollector { onStreamFinished: { try { root.emptyAction = "" + JSON.parse(text).data[0] } catch (e) {} } }
    }

    // ── power profile (power-profiles-daemon) ───────────────────────────────
    property int _fakeProfile: 1
    readonly property int  profile: fake ? _fakeProfile
        : PowerProfiles.profile === PowerProfile.PowerSaver ? 0 : PowerProfiles.profile === PowerProfile.Performance ? 2 : 1
    readonly property bool canPerform: fake || PowerProfiles.hasPerformanceProfile
    function setProfile(i) {
        if (fake) { _fakeProfile = i; return }
        if (i === 2 && !canPerform) return
        PowerProfiles.profile = i === 0 ? PowerProfile.PowerSaver : i === 2 ? PowerProfile.Performance : PowerProfile.Balanced
    }
    function cycleProfile() { setProfile((profile + 1) % (canPerform ? 3 : 2)) }

    // ── charge limit + keyboard light (scripts/laptop.sh) ───────────────────
    property bool limitSupported: fake
    property bool limitOn: false
    property int  limitPct: 80
    property int  kbd: fake ? 1 : 0
    property int  kbdMax: fake ? 3 : 0
    function refresh() { if (!present) return; readHistory(); if (!fake) reader.running = true }
    onPresentChanged: refresh()
    Component.onCompleted: refresh()
    Process {
        id: reader
        command: ["bash", Quickshell.shellPath("scripts/laptop.sh"), "status"]
        stdout: SplitParser {
            onRead: function(l) {
                try {
                    var d = JSON.parse(l)
                    root.limitSupported = d.limitSupported; root.limitOn = d.limitOn; root.limitPct = d.limitPct
                    root.kbd = d.kbd; root.kbdMax = d.kbdMax
                } catch (e) {}
            }
        }
    }
    // re-read after a write: the switch shows what the machine did, not what we asked for
    property var toWrite: ({})           // what → value: a click during a write is kept, the last one wins
    function write(what, value) { toWrite[what] = value; if (!writer.running) writeNext() }
    function writeNext() {
        for (var k in toWrite) { writer.command = ["bash", Quickshell.shellPath("scripts/laptop.sh"), k, toWrite[k]]; delete toWrite[k]; writer.running = true; return }
        refresh()
    }
    Process { id: writer; onExited: Qt.callLater(root.writeNext) }
    function setLimit(on) {
        if (fake) { limitOn = on; return }
        write("limit", on ? "on" : "off")
    }
    function setKbd(n) {
        kbd = Math.max(0, Math.min(kbdMax, n))
        if (fake) return
        write("kbd", String(kbd))
    }

    IpcHandler {
        target: "laptop"
        function warn(level: int): string { if ([20, 10, 5].indexOf(level) < 0) return "error: 20, 10 or 5"; root.notice(level, level); return "ok, when empty: " + (root.emptyAction || "not known") }
        function nextProfile(): int { root.cycleProfile(); return root.profile }
        function nextKbd(): int { root.setKbd((root.kbd + 1) % (root.kbdMax + 1)); return root.kbd }
        function state(): string {
            return JSON.stringify({ present: root.present, pct: root.pct, charging: root.charging, plugged: root.plugged,
                                    profile: root.profile, limitSupported: root.limitSupported, limitOn: root.limitOn,
                                    kbd: root.kbd, kbdMax: root.kbdMax })
        }
    }
}
