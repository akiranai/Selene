pragma Singleton
import Quickshell.Io
import QtQuick
import "."

// Météore data bridge. One no-key Open-Meteo call (same provider the bar uses) gives current
// conditions + 168h hourly (incl. cloudcover) + 7-day daily (incl. sunrise/sunset). Moonrise/
// set + phase come from [[SkyData]]. Exposes the shape the Météore disc renders. Fetches on
// open and every 10 min while relevant. Severe-weather bands are derived from the fetched codes;
// aurora K-index comes from NOAA SWPC. Deferred: multi-provider daemon (IRM/MeteoBlue), real
// seeing/Bortle.
QtObject {
    id: w

    readonly property real lat: Config.weatherLat
    readonly property real lon: Config.weatherLon
    readonly property string unit: Config.weatherUnit
    readonly property string place: Config.weatherPlace
    // the login screen has no place: its settings say so with an empty name. A name left out by hand does not count, there are coordinates
    readonly property bool asks: Config.has("curl") && (place !== "" || lat !== Config.plain.weatherLat || lon !== Config.plain.weatherLon)

    // The last answer is kept as it came, in °C. All below is worked out of it and of the hour that is running: so the unit and the
    // words are right at once when they are changed, and after some hours without an answer the rings still begin with now.
    property var _raw: null
    property double _top: 0          // when the running hour began, ms
    readonly property var _now: _raw ? _raw.current : ({ temperature_2m: 0, apparent_temperature: 0, relativehumidity_2m: 0, surface_pressure: 0, windspeed_10m: 0, winddirection_10m: 0, weathercode: 0, is_day: 1 })
    readonly property int _off: _raw && _raw.utc_offset_seconds !== undefined ? _raw.utc_offset_seconds : -60 * new Date().getTimezoneOffset()
    function _clock(ms) { return new Date(ms + _off * 1000).toISOString() }      // what the clocks of the place show, "2026-12-27T02:41…"
    readonly property int _first: _raw ? _raw.hourly.time.indexOf(_clock(_top).slice(0, 13) + ":00") : -1      // the running hour among the hours
    function _deg(c) { return unit === "fahrenheit" ? c * 9 / 5 + 32 : c }
    function tick() {
        _top = Math.floor((Date.now() + _off * 1000) / 3600000) * 3600000 - _off * 1000
        old = Date.now() - readAt > 3 * 3600000
        if (Date.now() - _kpAt > 3 * 3600000) kp = -1
    }

    // current
    readonly property real temp: _deg(_now.temperature_2m)
    readonly property real feels: _deg(_now.apparent_temperature)
    readonly property int humidity: Math.round(_now.relativehumidity_2m)
    readonly property real pressure: Math.round(_now.surface_pressure)
    readonly property string pressureTrend: { var d = _first < 3 || !_raw ? 0 : pressure - _raw.hourly.surface_pressure[_first - 3]; return d > 1 ? "↗" : d < -1 ? "↘" : "↔" }      // against three hours ago
    readonly property real windSpeed: Math.round(_now.windspeed_10m)
    readonly property int windDir: _now.winddirection_10m
    readonly property int code: live ? _now.weathercode : -1        // -1 = nothing is known
    readonly property bool isDay: _now.is_day !== 0
    // true while the numbers are at most three hours old; a PC that lost its connection shows "--" after that
    readonly property bool live: readAt > 0 && !old
    property double readAt: 0
    property bool old: false
    onOldChanged: if (old && readAt > 0) feed.running = true      // the PC has slept, and the timers with it: ask now, not at the next quarter of an hour
    readonly property string asOf: { var c = _clock(readAt); return dowFr[new Date(c.slice(0, 10) + "T12:00:00").getDay()] + " " + Config.hm(c.slice(11, 16)) }      // when the last answer came
    property Timer ageCheck: Timer { interval: 60000; repeat: true; running: w.readAt > 0; onTriggered: w.tick() }

    function _hour(j) {
        var H = _raw.hourly, c = H.weathercode[j], p = H.precipitation[j]
        return { hour: +H.time[j].slice(11, 13), temp: _deg(H.temperature_2m[j]), code: c, precip: p, cloud: H.cloudcover[j], sev: severity(c, p, H.windspeed_10m ? H.windspeed_10m[j] : 0) }
    }
    // next 24h: [{hour,temp,code,precip,cloud,sev}]
    readonly property var hourly: { var out = []; for (var j = _first; j >= 0 && j < _raw.hourly.time.length && out.length < 24; j++) out.push(_hour(j)); return out }
    // 7 days from today on: [{dow,high,low,code,precip,hours}], each with its own hours (Météore's strip)
    readonly property var daily: {
        var out = [], D = _raw ? _raw.daily : { time: [] }, today = _clock(_top).slice(0, 10)
        D.time.forEach(function(day, n) {
            if (day < today) return
            var hours = []; _raw.hourly.time.forEach(function(t, j) { if (t.slice(0, 10) === day) hours.push(_hour(j)) })
            out.push({ dow: dowFr[new Date(day + "T12:00:00").getDay()], high: Math.round(_deg(D.temperature_2m_max[n])), low: Math.round(_deg(D.temperature_2m_min[n])), code: D.weathercode[n], precip: D.precipitation_sum[n], hours: hours })
        })
        return out
    }
    // [{kind,label,time,frac}] sun/moon rise/set in the 24h of the ring, which begins at the running hour like its dots and marks; time "14:05"
    readonly property var astro: {
        var out = [], D = _raw ? _raw.daily : null; if (!D) return out
        function add(kind, label, ms) { var f = (ms - _top) / 86400000; if (f >= 0 && f < 1 && !out.some(function(e) { return e.kind === kind })) out.push({ kind: kind, label: label, time: _clock(ms).slice(11, 16), frac: f }) }
        D.sunrise.forEach(function(t, n) { add("sunrise", "☀", Date.parse(t + "Z") - _off * 1000); add("sunset", "☀", Date.parse(D.sunset[n] + "Z") - _off * 1000) })
        for (var k = 0; k < 2; k++) { var e = SkyData.crossing("moon", "Lune", _top, k === 0); if (e) add(k ? "moonset" : "moonrise", "☽", e.ms) }
        return out
    }
    // The night that is running or comes next, from 22 to 6 o'clock, in four parts [{from,to,q,past}]: q 0..3 from the clouds, a bright
    // moon above them takes one away
    readonly property var photo: {
        var out = [], h = +_clock(_top).slice(11, 13), from = _first - h + (h < 6 ? -2 : 22)
        for (var k = 0; k < 4 && _first >= 0 && from >= 0 && from + 7 < _raw.hourly.time.length; k++) {
            var j = from + 2 * k, mid = new Date(_top + (j + 1 - _first) * 3600000), a = (_raw.hourly.cloudcover[j] + _raw.hourly.cloudcover[j + 1]) / 2
            var q = a < 25 ? 3 : a < 55 ? 2 : a < 85 ? 1 : 0
            if (q > 0 && LunarConsoleState.illumAt(mid) > 0.6 && SkyData.moonAltAt(mid) > 0) q--
            out.push({ from: (22 + 2 * k) % 24, to: 2 * k || 24, q: q, past: j + 1 < _first })
        }
        return out
    }
    function photoCol(q) { return q === 3 ? Theme.aurora : q === 2 ? Theme.crystal : q === 1 ? Theme.gold : Theme.rose }
    readonly property string bestPhoto: {
        var b = null; photo.forEach(function(s) { if (!s.past && (!b || s.q > b.q)) b = s })
        return !b ? "" : b.q < 2 ? Config.t("meteore.photo_poor") : Config.hour(b.from) + "–" + Config.hour(b.to % 24) + " " + Config.t(b.q === 3 ? "meteore.photo_excellent" : "meteore.photo_good")
    }

    // planetary K-index (geomagnetic activity) from NOAA SWPC — drives the aurora indicator.
    property real kp: -1        // -1 = unavailable
    property double _kpAt: 0

    // WMO weathercode → {cond, color, glyph}; \uFE0E = the plain sign, not the coloured emoji
    function decode(c) {
        if (c === 0)                 return {cond:Config.t("meteore.cond_clear"),       col: Theme.gold,      g:"☀"}
        if (c === 1)                 return {cond:Config.t("meteore.cond_mostly_clear"), col: Theme.gold,      g:"☀"}
        if (c === 2)                 return {cond:Config.t("meteore.cond_partly"),      col: Theme.starlight, g:"⛅\uFE0E"}
        if (c === 3)                 return {cond:Config.t("meteore.cond_overcast"),    col: Theme.crystal,   g:"☁"}
        if (c === 45 || c === 48)    return {cond:Config.t("meteore.cond_fog"),         col: Theme.mist,      g:"≡"}
        if (c >= 51 && c <= 67)      return {cond:Config.t("meteore.cond_rain"),        col: Theme.rose,      g:"☂"}
        if (c >= 71 && c <= 77)      return {cond:Config.t("meteore.cond_snow"),        col: Theme.moonstone, g:"❄"}
        if (c >= 80 && c <= 82)      return {cond:Config.t("meteore.cond_showers"),     col: Theme.rose,      g:"☂"}
        if (c >= 85 && c <= 86)      return {cond:Config.t("meteore.cond_snow"),        col: Theme.moonstone, g:"❄"}
        if (c >= 95)                 return {cond:Config.t("meteore.cond_storm"),       col: Theme.magenta,   g:"⚡\uFE0E"}
        return {cond:"—", col: Theme.crystal, g:"☁"}
    }
    // severe-weather classification of one hour — 0 none · 1 watch · 2 severe. wind: km/h
    function severity(code, precip, wind) {
        if (code >= 95) return 2                                    // thunderstorm
        if ((code >= 71 && code <= 77) || (code >= 85 && code <= 86)) return 1   // snow
        if (code === 82) return 1                                   // violent showers
        if ((precip || 0) > 5) return 1                             // heavy precip (mm/h)
        if ((wind || 0) > 50) return 1                              // gale
        return 0
    }
    readonly property color severeWatchCol:  Theme.gold
    readonly property color severeAlertCol:  Theme.magenta

    function tempColor(t) {      // t in the user's unit
        if (unit === "fahrenheit") t = (t - 32) / 1.8
        if (t < 0)  return Theme.tint(Theme.cyan, 1)
        if (t < 10) return Theme.cyan
        if (t < 18) return Theme.teal
        if (t < 25) return Theme.gold
        if (t < 32) return Theme.rose
        return Qt.hsva(Theme.rose.hsvHue, 0.62, 0.9, 1)      // a deeper rose
    }
    readonly property var dowFr: [Config.t("meteore.dow_sun"),Config.t("meteore.dow_mon"),Config.t("meteore.dow_tue"),Config.t("meteore.dow_wed"),Config.t("meteore.dow_thu"),Config.t("meteore.dow_fri"),Config.t("meteore.dow_sat")]

    // for the bar, the lake, the lock and the wallpapers: every 15 min, again a minute after a failure, at once for a new place
    property Timer barTick: Timer {
        interval: 900000; running: w.asks; repeat: true; triggeredOnStart: true
        onTriggered: w.feed.running = true
    }
    property Timer retry: Timer { interval: 60000; onTriggered: w.feed.running = true }
    readonly property string where: lat + " " + lon
    onWhereChanged: { _raw = null; readAt = 0; barChange.restart() }      // nothing of the old place under the name of the new one
    property Timer barChange: Timer { interval: 200; onTriggered: if (w.asks) w.feed.running = true }

    function fetch() { tick(); if (!asks) return; feed.running = true; kpFeed.running = true; kpForecastFeed.running = true }

    // ── NOAA 3-day Kp outlook — the forecast product is an array of objects
    // {time_tag, kp, observed: "observed"|"estimated"|"predicted", noaa_scale},
    // spanning past observed days too (times in UTC); we keep today onward and reduce to
    // the maxima of our days (today / D+1 / D+2).
    property var _kpDays: []            // [["2026-12-27", max Kp]]
    readonly property var kpOutlook: {  // [{label, maxKp}] from today on
        var today = Qt.formatDate(new Date(_top || Date.now()), "yyyy-MM-dd")
        return _kpDays.filter(function(d) { return d[0] >= today }).slice(0, 3).map(function(d) { return { label: d[0] === today ? Config.t("meteore.kp_today") : dowFr[new Date(d[0] + "T12:00:00").getDay()], maxKp: d[1] } })
    }
    property Process kpForecastFeed: Process {
        running: false
        command: ["sh","-c","curl -sf --max-time 8 --connect-timeout 4 'https://services.swpc.noaa.gov/products/noaa-planetary-k-index-forecast.json'"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ kpForecastFeed.buf += t } }
        onExited: function() {
            try {
                var arr = JSON.parse(kpForecastFeed.buf)
                var byDay = ({})
                arr.forEach(function(e) { var k = parseFloat(e.kp), day = Qt.formatDate(new Date(("" + e.time_tag).replace(" ", "T") + "Z"), "yyyy-MM-dd"); if (!isNaN(k) && day) byDay[day] = Math.max(byDay[day] || 0, k) })
                w._kpDays = Object.keys(byDay).sort().map(function(d) { return [d, byDay[d]] })
            } catch (e) { }                                        // no answer: the days that are known stay
            kpForecastFeed.buf = ""
        }
    }

    // NOAA planetary K-index: JSON array of objects {time_tag, Kp, a_running, station_count}.
    // The last element is the most recent 3-hour value.
    property Process kpFeed: Process {
        running: false
        command: ["sh","-c","curl -sf --max-time 8 --connect-timeout 4 'https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json'"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ kpFeed.buf += t } }
        onExited: function() {
            try {
                var arr = JSON.parse(kpFeed.buf)
                if (arr && arr.length) {
                    var k = parseFloat(arr[arr.length - 1].Kp)
                    if (!isNaN(k)) { w.kp = k; w._kpAt = Date.now() }
                }
            } catch (e) { }                                        // no answer: the last one holds for three hours, as long as it was meant for
            kpFeed.buf = ""
        }
    }

    property Process feed: Process {
        running: false
        command: ["curl", "-sf", "--max-time", "8", "--connect-timeout", "4",
            "https://api.open-meteo.com/v1/forecast?latitude=" + w.lat + "&longitude=" + w.lon +
            "&current=temperature_2m,relativehumidity_2m,apparent_temperature,surface_pressure,weathercode,windspeed_10m,winddirection_10m,is_day" +
            "&hourly=temperature_2m,weathercode,precipitation,cloudcover,surface_pressure,windspeed_10m" +
            "&daily=weathercode,temperature_2m_max,temperature_2m_min,precipitation_sum,sunrise,sunset" +
            "&timezone=auto&past_days=1&forecast_days=7"]      // yesterday: at night the pressure of three hours ago stands there
        property string buf: ""
        property string asked: ""
        onRunningChanged: if (running) asked = w.where
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ feed.buf += t } }
        onExited: function() {
            if (asked !== w.where) { feed.buf = ""; w.barChange.restart(); return }      // another place meanwhile
            try { w.parse(JSON.parse(feed.buf)) } catch(e) { console.warn("Météore parse:", e); w.retry.restart() }
            feed.buf = ""
        }
    }

    function parse(d) {
        if (!d.current || !d.hourly || !d.daily) throw "no weather in the answer"
        _raw = d; readAt = Date.now(); tick()
    }
}
