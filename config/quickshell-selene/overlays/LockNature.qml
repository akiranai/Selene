pragma Singleton
import "."
import ".."
import "../paint-logic.js" as Paint
import Quickshell
import QtQuick

// The weather and the season of the painted lock screen. In one place, so that every screen and the layer that parts
// after unlocking (LockDawn) show the same sky at the same moment. Read by PaintedNight; nothing runs in here.
Singleton {
    id: nature
    // ── weather: WeatherData's own numbers, 0..1 each, changing over some seconds ──
    readonly property int code: Config.lockWeather && WeatherData.live ? WeatherData.code : -1
    property real rain: code >= 95 ? 1 : code === 65 || code === 67 || code === 82 ? 1 : code === 63 || code === 81 ? 0.8 : code === 61 || code === 66 || code === 80 ? 0.6 : code >= 51 && code <= 57 ? 0.4 : 0
    property real snow: code === 75 || code === 86 ? 1 : code === 73 || code === 77 ? 0.8 : code === 71 || code === 85 ? 0.6 : 0
    property real fog: code === 45 || code === 48 ? 1 : 0
    property real cloud: code === 3 ? 0.55 : code === 2 ? 0.25 : snow * 0.35
    property real wind: code < 0 ? 0 : Math.max(0, Math.min(1, (WeatherData.windSpeed - 14) / 40))      // km/h
    Behavior on rain  { enabled: Motion.on; NumberAnimation { duration: 6000 } }
    Behavior on snow  { enabled: Motion.on; NumberAnimation { duration: 6000 } }
    Behavior on fog   { enabled: Motion.on; NumberAnimation { duration: 6000 } }
    Behavior on cloud { enabled: Motion.on; NumberAnimation { duration: 6000 } }
    Behavior on wind  { enabled: Motion.on; NumberAnimation { duration: 6000 } }
    // how far the wind has carried the petals, in heights: grows evenly and never jumps when the wind changes
    property real _run: 0
    property real _rate: 0
    property double _since: Date.now()
    onWindChanged: { var now = Date.now(); _run += _rate * (now - _since) / 1000; _since = now; _rate = wind * 0.085 }
    function carried(ms) { return (_run + _rate * Math.max(0, ms - _since) / 1000) % 4000 }

    // what the slips draw for a day: 0 clear, 1 some cloud, 2 cloud or fog, 3 rain, 4 snow, 5 storm
    function ink(c) { return c >= 95 ? 5 : (c >= 71 && c <= 77) || c === 85 || c === 86 ? 4 : c >= 51 ? 3 : c === 3 || c === 45 || c === 48 ? 2 : c === 2 ? 1 : 0 }

    // the sleeper's pictures, counted once when the shell starts (LockScreen), so it lies on the water from the first frame
    property var sleeper: ({ of: "", frames: 0, delay: 40 })
    function count(of, out) { var n = out.trim().split(/\s+/).map(Number); sleeper = { of: of, frames: n[0] || 0, delay: n[1] >= 20 ? n[1] : 40 } }

    // ── season: 0 blossom, 1 summer, 2 autumn, 3 winter ──
    property int hold: 40000         // "turn": each season stays, then becomes the next one
    property int turn: 5000
    property int _screens: 0
    property double lockedAt: Date.now()
    function enter() { if (_screens++ === 0) lockedAt = Date.now() }
    function leave() { _screens = Math.max(0, _screens - 1) }
    function calendar(ms) { return Paint.seasonOf(ms, Config.weatherLat < 0) }
    // [now, next, share of next]
    function season(ms) { return _year(ms - lockedAt, calendar(lockedAt), hold, turn) }
    // a wallpaper is there for hours: a season stays for ten minutes and takes its time to turn
    readonly property double woke: Date.now()
    function slowSeason(ms) { return _year(ms - woke, calendar(woke), 600000, 40000) }
    function _year(gone, first, hold, turn) {
        if (Config.lockSeason === "blossom") return [0, 0, 0]
        return Config.lockSeason === "year" || !Motion.on ? [first, first, 0] : Paint.turnOfYear(gone, first, hold, turn)
    }
}
