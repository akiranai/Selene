.pragma library
// Sunrise and sunset without the network (tests: scripts/check-sun.sh). Good to a few minutes,
// which is plenty for dimming a screen or changing a wallpaper.

// {rise, set} in local hours (0..24, fractions) for that day; null when the sun does not rise or set
function sunTimes(date, lat, lon) {
    var r = Math.PI / 180
    var start = Date.UTC(date.getFullYear(), 0, 0), day = Math.floor((Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - start) / 86400000)
    var g = 2 * Math.PI / 365 * (day - 1 + 0.5)
    var eq = 229.18 * (0.000075 + 0.001868 * Math.cos(g) - 0.032077 * Math.sin(g) - 0.014615 * Math.cos(2 * g) - 0.040849 * Math.sin(2 * g))
    var dec = 0.006918 - 0.399912 * Math.cos(g) + 0.070257 * Math.sin(g) - 0.006758 * Math.cos(2 * g) + 0.000907 * Math.sin(2 * g) - 0.002697 * Math.cos(3 * g) + 0.00148 * Math.sin(3 * g)
    var c = Math.cos(90.833 * r) / (Math.cos(lat * r) * Math.cos(dec)) - Math.tan(lat * r) * Math.tan(dec)
    if (c > 1 || c < -1) return null
    var ha = Math.acos(c) / r, noon = 720 - 4 * lon - eq - date.getTimezoneOffset()
    function wrap(m) { return ((m / 60) % 24 + 24) % 24 }
    return { rise: wrap(noon - 4 * ha), set: wrap(noon + 4 * ha), polarDay: false }
}

// "dawn" and "dusk" last from 45 min before to 45 min after the sun crosses the horizon
function part(date, lat, lon) {
    var t = sunTimes(date, lat, lon), h = date.getHours() + date.getMinutes() / 60
    if (!t) { var m = date.getMonth(), summer = m > 2 && m < 9; return (lat >= 0) === summer ? "day" : "night" }
    function near(x) { var d = Math.abs(h - x); return Math.min(d, 24 - d) < 0.75 }
    if (near(t.rise)) return "dawn"
    if (near(t.set))  return "dusk"
    return t.rise < t.set ? (h > t.rise && h < t.set ? "day" : "night") : (h > t.rise || h < t.set ? "day" : "night")
}
// the screen dims when the sun is down
function isNight(date, lat, lon) {
    var t = sunTimes(date, lat, lon), h = date.getHours() + date.getMinutes() / 60
    if (!t) return part(date, lat, lon) === "night"
    return t.rise < t.set ? h < t.rise || h >= t.set : h < t.rise && h >= t.set
}
