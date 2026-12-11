pragma Singleton
import Quickshell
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

    // current
    property real temp: 0
    property real feels: 0
    property int humidity: 0
    property real pressure: 0
    property string pressureTrend: "↔"
    property real windSpeed: 0
    property int windDir: 0
    property int code: 0
    property bool live: false

    property var hourly: []     // next 24h: [{hour,temp,code,precip,cloud}]
    property var daily: []      // 7 days: [{dow,high,low,code,precip}]
    property var astro: []      // [{kind,label,time,frac}] sun/moon rise/set in next 24h
    property var photo: []      // 4 night segments: [{from,to,color,q}]
    property string bestPhoto: ""

    // planetary K-index (geomagnetic activity) from NOAA SWPC — drives the aurora indicator.
    property real kp: -1        // -1 = unavailable
    property string kpTime: ""

    // WMO weathercode → {cond, color, glyph}
    function decode(c) {
        if (c === 0)                 return {cond:Config.t("meteore.cond_clear"),       col: Theme.gold,      g:"☀"}
        if (c === 1)                 return {cond:Config.t("meteore.cond_mostly_clear"), col: Theme.gold,      g:"☀"}
        if (c === 2)                 return {cond:Config.t("meteore.cond_partly"),      col: Theme.starlight, g:"⛅"}
        if (c === 3)                 return {cond:Config.t("meteore.cond_overcast"),    col: Theme.crystal,   g:"☁"}
        if (c === 45 || c === 48)    return {cond:Config.t("meteore.cond_fog"),         col: Theme.nebula,    g:"▒"}
        if (c >= 51 && c <= 67)      return {cond:Config.t("meteore.cond_rain"),        col: Theme.rose,      g:"☂"}
        if (c >= 71 && c <= 77)      return {cond:Config.t("meteore.cond_snow"),        col: Theme.moonstone, g:"❄"}
        if (c >= 80 && c <= 82)      return {cond:Config.t("meteore.cond_showers"),     col: Theme.rose,      g:"☂"}
        if (c >= 85 && c <= 86)      return {cond:Config.t("meteore.cond_snow"),        col: Theme.moonstone, g:"❄"}
        if (c >= 95)                 return {cond:Config.t("meteore.cond_storm"),       col: Theme.magenta,   g:"⚡"}
        return {cond:"—", col: Theme.crystal, g:"☁"}
    }
    // severe-weather classification from data we already fetch — 0 none · 1 watch · 2 severe.
    // wind is the current 10m wind (km/h); per-hour wind isn't in the hourly pull, so gusty
    // conditions colour the whole disc as a watch.
    function severity(code, precip, wind) {
        if (code >= 95) return 2                                    // thunderstorm
        if ((code >= 71 && code <= 77) || (code >= 85 && code <= 86)) return 1   // snow
        if (code >= 80 && code <= 82) return 1                      // violent showers
        if ((precip || 0) > 5) return 1                             // heavy precip (mm/h)
        if ((wind || 0) > 50) return 1                              // gale
        return 0
    }
    readonly property color severeWatchCol:  Theme.gold
    readonly property color severeAlertCol:  Theme.magenta

    function tempColor(t) {
        if (t < 0)  return Theme.tint(Theme.cyan, 1)
        if (t < 10) return Theme.cyan
        if (t < 18) return Theme.teal
        if (t < 25) return Theme.gold
        if (t < 32) return Theme.rose
        return "#e0556a"
    }
    readonly property var dowFr: [Config.t("meteore.dow_sun"),Config.t("meteore.dow_mon"),Config.t("meteore.dow_tue"),Config.t("meteore.dow_wed"),Config.t("meteore.dow_thu"),Config.t("meteore.dow_fri"),Config.t("meteore.dow_sat")]

    function fetch() { if (!Config.has("curl")) return; feed.running = true; kpFeed.running = true; kpForecastFeed.running = true }

    // ── NOAA 3-day Kp outlook — the forecast product is an array of objects
    // {time_tag, kp, observed: "observed"|"estimated"|"predicted", noaa_scale},
    // spanning past observed days too; we keep today onward and reduce to
    // per-UTC-day maxima (today / D+1 / D+2).
    property var kpOutlook: []          // [{label, maxKp}]
    property Process kpForecastFeed: Process {
        running: false
        command: ["sh","-c","curl -sf --max-time 8 --connect-timeout 4 'https://services.swpc.noaa.gov/products/noaa-planetary-k-index-forecast.json'"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ kpForecastFeed.buf += t } }
        onExited: function() {
            try {
                var arr = JSON.parse(kpForecastFeed.buf)
                var today = new Date().toISOString().substring(0, 10)
                var byDay = ({}), order = []
                for (var i = 0; i < arr.length; i++) {
                    var t = arr[i].time_tag, k = parseFloat(arr[i].kp)
                    if (isNaN(k) || !t) continue
                    var day = ("" + t).substring(0, 10)            // UTC date
                    if (day < today) continue                      // past days are history, not outlook
                    if (!(day in byDay)) { byDay[day] = 0; order.push(day) }
                    if (k > byDay[day]) byDay[day] = k
                }
                var out = []
                for (var j = 0; j < Math.min(3, order.length); j++) {
                    var d = new Date(order[j] + "T12:00:00Z")
                    out.push({ label: j === 0 ? Config.t("meteore.kp_today") : w.dowFr[d.getDay()], maxKp: byDay[order[j]] })
                }
                w.kpOutlook = out
            } catch (e) { w.kpOutlook = [] }                       // degrade to current-Kp only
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
                    var row = arr[arr.length - 1]
                    var k = parseFloat(row.Kp)
                    w.kp = isNaN(k) ? -1 : k
                    w.kpTime = row.time_tag || ""
                }
            } catch (e) { w.kp = -1 }
            kpFeed.buf = ""
        }
    }

    property Process feed: Process {
        running: false
        command: ["sh","-c",
            "curl -sf --max-time 8 --connect-timeout 4 'https://api.open-meteo.com/v1/forecast?latitude=" + w.lat + "&longitude=" + w.lon +
            "&current=temperature_2m,relativehumidity_2m,apparent_temperature,surface_pressure,weathercode,windspeed_10m,winddirection_10m" +
            "&hourly=temperature_2m,weathercode,precipitation,cloudcover,surface_pressure" +
            "&daily=weathercode,temperature_2m_max,temperature_2m_min,precipitation_sum,sunrise,sunset" +
            "&timezone=auto&forecast_days=7&temperature_unit=" + w.unit + "'"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ feed.buf += t } }
        onExited: function() {
            try { w.parse(JSON.parse(feed.buf)) } catch(e) { console.warn("Météore parse:", e) }
            feed.buf = ""
        }
    }

    function hourOf(iso)  { return parseInt(iso.slice(11,13)) }
    function hmOf(iso)    { return iso.slice(11,16) }

    function parse(d) {
        var cur = d.current, H = d.hourly, D = d.daily
        temp = cur.temperature_2m; feels = cur.apparent_temperature
        humidity = Math.round(cur.relativehumidity_2m); pressure = Math.round(cur.surface_pressure)
        windSpeed = Math.round(cur.windspeed_10m); windDir = cur.winddirection_10m; code = cur.weathercode

        // index of the current hour within the hourly arrays
        var key = cur.time.slice(0,13)
        var idx = 0; for (var i=0;i<H.time.length;i++) if (H.time[i].slice(0,13) === key) { idx = i; break }

        // pressure trend vs 3h ago
        if (idx >= 3) { var dp = pressure - H.surface_pressure[idx-3]; pressureTrend = dp > 1 ? "↗" : dp < -1 ? "↘" : "↔" }

        // next 24h
        var hh = []
        for (var k=0; k<24 && idx+k < H.time.length; k++) {
            var j = idx+k
            hh.push({ hour: hourOf(H.time[j]), temp: H.temperature_2m[j], code: H.weathercode[j],
                      precip: H.precipitation[j], cloud: H.cloudcover[j] })
        }
        hourly = hh

        // 7-day — each day also carries its own hourly slice (Météore's hover strip)
        var hoursFor = ({})
        for (var hi2=0; hi2<H.time.length; hi2++) {
            var dk = H.time[hi2].slice(0,10)
            if (!hoursFor[dk]) hoursFor[dk] = []
            hoursFor[dk].push({ hour: hourOf(H.time[hi2]), temp: H.temperature_2m[hi2],
                                code: H.weathercode[hi2], precip: H.precipitation[hi2] })
        }
        var dd = []
        for (var n=0; n<D.time.length; n++) {
            var dt = new Date(D.time[n] + "T12:00:00")
            dd.push({ dow: dowFr[dt.getDay()], high: Math.round(D.temperature_2m_max[n]),
                      low: Math.round(D.temperature_2m_min[n]), code: D.weathercode[n], precip: D.precipitation_sum[n],
                      hours: hoursFor[D.time[n]] || [] })
        }
        daily = dd

        // astro events in the next 24h: sun (Open-Meteo) + moon (SkyData sampling)
        var now = new Date()
        var ev = []
        function frac(t) { var h = t.getHours() + t.getMinutes()/60; var dh = ((t - now)/3600000); return dh } // hours from now
        function pushIfSoon(kind, label, t) { var dh = (t - now)/3600000; if (dh >= -0.2 && dh <= 24) ev.push({kind:kind, label:label, time: hmStr(t), frac: dh/24}) }
        // sunrise/sunset for today + tomorrow
        for (var s=0; s<2 && s<D.sunrise.length; s++) {
            pushIfSoon("sunrise","☀", new Date(D.sunrise[s]))
            pushIfSoon("sunset", "☀", new Date(D.sunset[s]))
        }
        // moonrise / moonset by sampling altitude every 12 min over next 24h
        var prev = SkyData.moonAltAt(now), pt = now
        for (var m=1; m<=120; m++) {
            var tt = new Date(now.getTime() + m*12*60000)
            var alt = SkyData.moonAltAt(tt)
            if (prev < 0 && alt >= 0) ev.push({kind:"moonrise", label:"☽", time: hmStr(tt), frac: (tt-now)/86400000})
            if (prev >= 0 && alt < 0) ev.push({kind:"moonset",  label:"☽", time: hmStr(tt), frac: (tt-now)/86400000})
            prev = alt
        }
        astro = ev

        // photo conditions — 4 night chunks tonight, quality from cloud cover (+ moon glare)
        var segs = []
        var moonBright = SkyData.moonAltAt(now) > 0 && LunarConsoleState.illumAt(now) > 0.6
        var chunks = [ {from:22,to:24}, {from:0,to:2}, {from:2,to:4}, {from:4,to:6} ]
        for (var ci=0; ci<chunks.length; ci++) {
            var c = chunks[ci], sum = 0, cnt = 0
            for (var hi=0; hi<hourly.length; hi++) {
                var hr = hourly[hi].hour
                var inChunk = (c.from < c.to) ? (hr >= c.from && hr < c.to) : (hr >= c.from || hr < c.to)
                if (inChunk) { sum += hourly[hi].cloud; cnt++ }
            }
            var avg = cnt ? sum/cnt : 100
            var q = avg < 25 ? 3 : avg < 55 ? 2 : avg < 85 ? 1 : 0
            if (moonBright && q > 0) q--          // full-ish moon degrades DSO quality
            var col = q===3 ? Theme.aurora : q===2 ? Theme.crystal : q===1 ? Theme.gold : Theme.rose
            segs.push({ from:c.from, to:c.to, q:q, color:col })
        }
        photo = segs
        var bw = null
        for (var pi=0; pi<segs.length; pi++) if (!bw || segs[pi].q > bw.q) bw = segs[pi]
        bestPhoto = (bw && bw.q >= 2) ? (("0"+(bw.from%24)).slice(-2) + "h–" + ("0"+(bw.to%24)).slice(-2) + "h "
                    + (bw.q===3?Config.t("meteore.photo_excellent"):Config.t("meteore.photo_good"))) : Config.t("meteore.photo_poor")
        live = true
    }
    function hmStr(t) { return ("0"+t.getHours()).slice(-2) + ":" + ("0"+t.getMinutes()).slice(-2) }
}
