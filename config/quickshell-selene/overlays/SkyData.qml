pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "StarCatalog.js" as Stars
import "."

// Sky Chart data bridge. Holds a curated bright-star catalogue + constellation stick-figures
// (J2000), and computes a live horizontal-coordinate (alt/az) projection of the sky onto the
// canonical disc for the observer's location and time. Ephemeris for Sun/Moon/planets uses
// Paul Schlyter's compact algorithm (paulschlyter.se) — ~arc-minute class, ample for a chart.
// v1: ~55 naked-eye stars, 7 constellations, Mercury–Neptune, ~30 Messier DSOs, Moon phase via
// [[LunarConsoleState]], + approximate IAU boundary extent boxes (6 charted constellations).
// Catalogue is precessed J2000→epoch-of-date (Config.skychartPrecession). Tracked satellites use a
// simplified Keplerian propagation from a fresh Celestrak TLE (validated vs SGP4 to ~0.2° near epoch).
// Deferred: full Hipparcos catalogue, full Delporte boundary polygons.
QtObject {
    id: sky

    // disc geometry (matches the 520px family; dome radius = horizon at the rim)
    readonly property real cx: 260
    readonly property real cy: 260
    readonly property real domeR: 252

    // observer — reuses the weather location (Config / selene.json)
    readonly property real lat: Config.weatherLat
    readonly property real lon: Config.weatherLon
    property var observerTime: new Date()

    // ── curated bright-star catalogue: {n:name, ra:hours, de:deg, m:mag} (J2000) ──
    readonly property var catalog: [
        {n:"Sirius", ra:6.7525, de:-16.72, m:-1.46},
        {n:"Arcturus", ra:14.261, de:19.18, m:-0.05},
        {n:"Véga", ra:18.615, de:38.78, m:0.03},
        {n:"Capella", ra:5.278, de:45.99, m:0.08},
        {n:"Rigel", ra:5.242, de:-8.20, m:0.13},
        {n:"Procyon", ra:7.655, de:5.22, m:0.34},
        {n:"Bételgeuse", ra:5.919, de:7.41, m:0.50},
        {n:"Altaïr", ra:19.846, de:8.87, m:0.77},
        {n:"Aldébaran", ra:4.599, de:16.51, m:0.85},
        {n:"Antarès", ra:16.490, de:-26.43, m:1.09},
        {n:"Spica", ra:13.420, de:-11.16, m:1.04},
        {n:"Pollux", ra:7.755, de:28.03, m:1.14},
        {n:"Deneb", ra:20.690, de:45.28, m:1.25},
        {n:"Régulus", ra:10.139, de:11.97, m:1.35},
        {n:"Castor", ra:7.577, de:31.89, m:1.58},
        {n:"Polaris", ra:2.530, de:89.26, m:1.98},
        // Grande Ourse
        {n:"Dubhe", ra:11.062, de:61.75, m:1.79},
        {n:"Merak", ra:11.031, de:56.38, m:2.37},
        {n:"Phecda", ra:11.897, de:53.69, m:2.44},
        {n:"Megrez", ra:12.257, de:57.03, m:3.31},
        {n:"Alioth", ra:12.900, de:55.96, m:1.77},
        {n:"Mizar", ra:13.399, de:54.93, m:2.27},
        {n:"Alkaid", ra:13.792, de:49.31, m:1.86},
        // Petite Ourse
        {n:"Kochab", ra:14.845, de:74.16, m:2.07},
        {n:"Pherkad", ra:15.345, de:71.83, m:3.00},
        // Cassiopée
        {n:"Schedar", ra:0.675, de:56.54, m:2.24},
        {n:"Caph", ra:0.153, de:59.15, m:2.28},
        {n:"Cih", ra:0.945, de:60.72, m:2.47},
        {n:"Ruchbah", ra:1.430, de:60.24, m:2.68},
        {n:"Segin", ra:1.907, de:63.67, m:3.38},
        // Cygne
        {n:"Sadr", ra:20.371, de:40.26, m:2.23},
        {n:"Gienah", ra:20.770, de:33.97, m:2.48},
        {n:"Fawaris", ra:19.749, de:45.13, m:2.87},
        {n:"Albireo", ra:19.512, de:27.96, m:3.08},
        // Lyre
        {n:"Sheliak", ra:18.834, de:33.36, m:3.52},
        {n:"Sulafat", ra:18.982, de:32.69, m:3.25},
        // Bouvier
        {n:"Izar", ra:14.749, de:27.07, m:2.35},
        {n:"Muphrid", ra:13.911, de:18.40, m:2.68},
        {n:"Seginus", ra:14.534, de:38.31, m:3.03},
        {n:"Nekkar", ra:15.032, de:40.39, m:3.49},
        // Lion
        {n:"Denebola", ra:11.818, de:14.57, m:2.11},
        {n:"Algieba", ra:10.333, de:19.84, m:2.01},
        {n:"Zosma", ra:11.235, de:20.52, m:2.56},
        {n:"Chort", ra:11.237, de:15.43, m:3.33},
        {n:"Algenubi", ra:9.764, de:23.77, m:2.97},
        {n:"Adhafera", ra:10.278, de:23.42, m:3.43},
        // fill / other bright
        {n:"Alphecca", ra:15.578, de:26.71, m:2.22},
        {n:"Eltanin", ra:17.943, de:51.49, m:2.23},
        {n:"Alphard", ra:9.460, de:-8.66, m:1.98},
        {n:"Hamal", ra:2.119, de:23.46, m:2.00},
        {n:"Mirfak", ra:3.405, de:49.86, m:1.79},
        {n:"Almach", ra:2.065, de:42.33, m:2.10},
        {n:"Rasalhague", ra:17.582, de:12.56, m:2.07},
        {n:"Unukalhai", ra:15.738, de:6.43, m:2.63}
    ]

    // ── curated bright deep-sky objects (Messier): {n, ra(hours), de(deg), m(mag), type} ──
    // Naked-eye / binocular highlights — a curated selection, NOT the full 110.
    // type ∈ galaxy | nebula | open (open cluster) | globular
    readonly property var dsoCatalog: [
        {n:"M31 Andromède",  ra:0.712,  de:41.27,  m:3.4, type:"galaxy"},
        {n:"M42 Orion",      ra:5.588,  de:-5.39,  m:4.0, type:"nebula"},
        {n:"M45 Pléiades",   ra:3.790,  de:24.10,  m:1.6, type:"open"},
        {n:"M44 Praesepe",   ra:8.670,  de:19.67,  m:3.7, type:"open"},
        {n:"M13 Hercule",    ra:16.695, de:36.46,  m:5.8, type:"globular"},
        {n:"M3",             ra:13.703, de:28.38,  m:6.2, type:"globular"},
        {n:"M5",             ra:15.310, de:2.08,   m:5.6, type:"globular"},
        {n:"M22",            ra:18.607, de:-23.90, m:5.1, type:"globular"},
        {n:"M81 Bode",       ra:9.926,  de:69.07,  m:6.9, type:"galaxy"},
        {n:"M82 Cigare",     ra:9.931,  de:69.68,  m:8.4, type:"galaxy"},
        {n:"M51 Tourbillon", ra:13.498, de:47.20,  m:8.4, type:"galaxy"},
        {n:"M101",           ra:14.053, de:54.35,  m:7.9, type:"galaxy"},
        {n:"M104 Sombrero",  ra:12.667, de:-11.62, m:8.0, type:"galaxy"},
        {n:"M63 Tournesol",  ra:13.264, de:42.03,  m:8.6, type:"galaxy"},
        {n:"M64 Œil noir",   ra:12.945, de:21.68,  m:8.5, type:"galaxy"},
        {n:"M27 Dumbbell",   ra:19.994, de:22.72,  m:7.4, type:"nebula"},
        {n:"M57 Anneau",     ra:18.893, de:33.03,  m:8.8, type:"nebula"},
        {n:"M8 Lagune",      ra:18.061, de:-24.38, m:6.0, type:"nebula"},
        {n:"M20 Trifide",    ra:18.045, de:-23.03, m:6.3, type:"nebula"},
        {n:"M11 Canard",     ra:18.851, de:-6.27,  m:6.3, type:"open"},
        {n:"M7 Ptolémée",    ra:17.897, de:-34.79, m:3.3, type:"open"},
        {n:"M6 Papillon",    ra:17.668, de:-32.25, m:4.2, type:"open"},
        {n:"M15",            ra:21.500, de:12.17,  m:6.2, type:"globular"},
        {n:"M2",             ra:21.558, de:-0.82,  m:6.5, type:"globular"},
        {n:"M92",            ra:17.285, de:43.14,  m:6.4, type:"globular"},
        {n:"M67",            ra:8.855,  de:11.81,  m:6.1, type:"open"},
        {n:"M35",            ra:6.151,  de:24.34,  m:5.1, type:"open"},
        {n:"M36",            ra:5.605,  de:34.14,  m:6.0, type:"open"},
        {n:"M37",            ra:5.873,  de:32.55,  m:5.6, type:"open"},
        {n:"M38",            ra:5.478,  de:35.85,  m:6.4, type:"open"}
    ]

    // ── constellation stick-figures (segments by star name) + label star ──
    readonly property var constellations: [
        {n:"GRANDE OURSE", lab:"Alioth", seg:[["Dubhe","Merak"],["Merak","Phecda"],["Phecda","Megrez"],["Megrez","Dubhe"],["Megrez","Alioth"],["Alioth","Mizar"],["Mizar","Alkaid"]]},
        {n:"PETITE OURSE", lab:"Kochab", seg:[["Polaris","Kochab"],["Kochab","Pherkad"]]},
        {n:"CASSIOPÉE", lab:"Schedar", seg:[["Caph","Schedar"],["Schedar","Cih"],["Cih","Ruchbah"],["Ruchbah","Segin"]]},
        {n:"CYGNE", lab:"Sadr", seg:[["Deneb","Sadr"],["Sadr","Albireo"],["Gienah","Sadr"],["Sadr","Fawaris"]]},
        {n:"LYRE", lab:"Véga", seg:[["Véga","Sheliak"],["Sheliak","Sulafat"],["Sulafat","Véga"]]},
        {n:"BOUVIER", lab:"Izar", seg:[["Arcturus","Izar"],["Izar","Seginus"],["Seginus","Nekkar"],["Arcturus","Muphrid"]]},
        {n:"LION", lab:"Algieba", seg:[["Régulus","Algieba"],["Algieba","Adhafera"],["Adhafera","Algenubi"],["Régulus","Chort"],["Chort","Denebola"],["Chort","Zosma"],["Zosma","Algieba"]]}
    ]

    // ── IAU constellation boundaries (approx). The modern Delporte boundaries run along lines
    // of constant RA / constant Dec, so each is approximated by its RA/Dec extent box {ra0,ra1
    // in hours (ra1 may exceed 24 to wrap past 0h), de0,de1 in deg}. These are bounding extents,
    // not the full multi-corner polygons. Petite Ourse is omitted — its polar wedge does not box. ──
    readonly property var conBoundaries: [
        {n:"GRANDE OURSE", ra0:8.10,  ra1:14.42, de0:28.3, de1:73.1},
        {n:"CASSIOPÉE",    ra0:22.90, ra1:27.42, de0:46.6, de1:77.7},   // wraps 0h (ra1 = 3.42 + 24)
        {n:"CYGNE",        ra0:19.08, ra1:22.06, de0:27.7, de1:61.4},
        {n:"LYRE",         ra0:18.22, ra1:19.42, de0:25.6, de1:47.7},
        {n:"BOUVIER",      ra0:13.55, ra1:15.78, de0:7.5,  de1:55.1},
        {n:"LION",         ra0:9.34,  ra1:11.98, de0:-6.0, de1:33.0}
    ]

    // ── tracked satellites (NORAD catalogue id → label + tint), fetched from Celestrak ──
    // Curated to bright, recognisable, naked-eye targets confirmed present in Celestrak's "visual"
    // group. (NOAA-15 / Landsat-8 aren't in that group — they would never resolve — so omitted.)
    readonly property var satTargets: [
        {catnr:25544, name:"ISS",       tint:Qt.rgba(0.95,0.95,0.70,1)},
        {catnr:48274, name:"Tiangong",  tint:Qt.rgba(0.95,0.72,0.55,1)},
        {catnr:20580, name:"Hubble",    tint:Qt.rgba(0.70,0.88,0.98,1)}
    ]
    property var satTLE: ({})       // catnr → {name, l1, l2}

    // ════════════════ astronomy (Schlyter compact ephemeris) ════════════════
    function rad(d) { return d * Math.PI / 180 }
    function deg(r) { return r * 180 / Math.PI }
    function rev(x) { return x - 360 * Math.floor(x / 360) }

    // first-order precession of a J2000 position to the epoch of `t` (good to ~arc-min over decades).
    // dRA in seconds of time, dDec in arcsec, accumulated over the years since 2000.0.
    function precess(raH, deDeg, t) {
        var yr = (t.getUTCFullYear() + t.getUTCMonth()/12 + t.getUTCDate()/365.25) - 2000.0
        var ra = rad(raH * 15), de = rad(deDeg)
        var dRA  = (3.07496 + 1.33621 * Math.sin(ra) * Math.tan(de)) * yr   // seconds of time
        var dDec = (20.0431 * Math.cos(ra)) * yr                           // arcsec
        return { ra: raH + dRA/3600, de: deDeg + dDec/3600 }
    }

    // days since 2000 Jan 0.0 (TT≈UT for our precision) + fractional UT
    function dayNumber(t) {
        var y = t.getUTCFullYear(), m = t.getUTCMonth() + 1, D = t.getUTCDate()
        var ut = t.getUTCHours() + t.getUTCMinutes()/60 + t.getUTCSeconds()/3600
        var d = 367*y - Math.floor(7*(y + Math.floor((m+9)/12))/4) + Math.floor(275*m/9) + D - 730530
        return d + ut/24
    }

    // local sidereal time (degrees) — Schlyter: GMST0 from Sun's mean longitude
    function lstDeg(d, ut) {
        var w = 282.9404 + 4.70935e-5 * d
        var M = rev(356.0470 + 0.9856002585 * d)
        var L = rev(w + M)                       // Sun's mean longitude
        var gmst0 = L / 15 + 12                   // hours
        var lstH = gmst0 + ut + lon / 15
        return rev(lstH * 15)
    }

    // RA(hours)/Dec(deg) → {alt,az} for the observer (az 0=N, 90=E)
    function eqToHoriz(raH, decDeg, lstD) {
        var ha = rev(lstD - raH * 15)            // hour angle, deg
        var H = rad(ha), dec = rad(decDeg), la = rad(lat)
        var sinAlt = Math.sin(dec)*Math.sin(la) + Math.cos(dec)*Math.cos(la)*Math.cos(H)
        var alt = deg(Math.asin(Math.max(-1, Math.min(1, sinAlt))))
        var az = deg(Math.atan2(-Math.cos(dec)*Math.sin(H),
                                 Math.sin(dec)*Math.cos(la) - Math.cos(dec)*Math.sin(la)*Math.cos(H)))
        return { alt: alt, az: rev(az) }
    }

    // alt/az → disc xy (zenith centre, horizon at rim). Returns null if below horizon.
    // Stereographic (Config.skychartStereographic): r = domeR·tan((90−alt)/2) — zenith→0,
    // horizon→domeR (tan45°=1) — expands low-altitude constellations the way the eye sees them.
    // Else the original zenith-equidistant mapping r = domeR·(1−alt/90).
    function project(alt, az) {
        if (alt < 0) return null
        var rpx = Config.skychartStereographic ? domeR * Math.tan(rad((90 - alt) / 2))
                                                : domeR * (1 - alt/90)
        return { x: cx + rpx*Math.sin(rad(az)), y: cy - rpx*Math.cos(rad(az)) }
    }

    // ── satellite propagation: simplified Keplerian from TLE → ECI(TEME) → topocentric look-angle.
    // Validated against skyfield (full SGP4) to ~0.2° near epoch; fresh TLE is fetched on open. ──
    readonly property real satMu: 398600.4418        // km³/s²
    readonly property real earthR: 6378.137          // km
    function tleEpoch(l1) {
        var yy = parseInt(l1.substring(18, 20))
        var doy = parseFloat(l1.substring(20, 32))
        var year = yy < 57 ? 2000 + yy : 1900 + yy
        return Date.UTC(year, 0, 1) + (doy - 1) * 86400000   // ms (UTC)
    }
    // ECI(TEME) position {x,y,z} in km at Date t
    function satEci(tle, t) {
        var l2 = tle.l2
        var inc  = rad(parseFloat(l2.substring(8, 16)))
        var raan = rad(parseFloat(l2.substring(17, 25)))
        var ecc  = parseFloat("0." + l2.substring(26, 33).replace(/ /g, ""))
        var argp = rad(parseFloat(l2.substring(34, 42)))
        var M0   = rad(parseFloat(l2.substring(43, 51)))
        var n    = parseFloat(l2.substring(52, 63))          // rev/day
        var nrad = n * 2 * Math.PI / 86400                    // rad/s
        var a    = Math.pow(satMu / (nrad * nrad), 1/3)
        var dt   = (t.getTime() - tleEpoch(tle.l1)) / 1000    // s since epoch
        var M = M0 + nrad * dt
        var E = M
        for (var k = 0; k < 8; k++) E = E - (E - ecc*Math.sin(E) - M) / (1 - ecc*Math.cos(E))
        var nu = Math.atan2(Math.sqrt(1 - ecc*ecc) * Math.sin(E), Math.cos(E) - ecc)
        var r  = a * (1 - ecc * Math.cos(E))
        var xo = r * Math.cos(nu), yo = r * Math.sin(nu)
        var cO = Math.cos(raan), sO = Math.sin(raan)
        var ci = Math.cos(inc),  si = Math.sin(inc)
        var cw = Math.cos(argp), sw = Math.sin(argp)
        return {
            x: (cO*cw - sO*sw*ci)*xo + (-cO*sw - sO*cw*ci)*yo,
            y: (sO*cw + cO*sw*ci)*xo + (-sO*sw + cO*cw*ci)*yo,
            z: (sw*si)*xo + (cw*si)*yo
        }
    }
    // ECI(km) + LST(deg) → {alt, az, range km} for the observer (topocentric SEZ)
    function satLookAngle(eci, lstD) {
        var lst = rad(lstD), phi = rad(lat)
        var ox = earthR*Math.cos(phi)*Math.cos(lst), oy = earthR*Math.cos(phi)*Math.sin(lst), oz = earthR*Math.sin(phi)
        var rx = eci.x - ox, ry = eci.y - oy, rz = eci.z - oz
        var rS =  Math.sin(phi)*Math.cos(lst)*rx + Math.sin(phi)*Math.sin(lst)*ry - Math.cos(phi)*rz
        var rE = -Math.sin(lst)*rx + Math.cos(lst)*ry
        var rZ =  Math.cos(phi)*Math.cos(lst)*rx + Math.cos(phi)*Math.sin(lst)*ry + Math.sin(phi)*rz
        var rng = Math.sqrt(rS*rS + rE*rE + rZ*rZ)
        return { alt: deg(Math.asin(rZ/rng)), az: rev(deg(Math.atan2(rE, -rS))), range: rng }
    }

    // generic ecliptic-rectangular → equatorial {ra(hours), dec(deg), dist}
    function eclToEq(xe, ye, ze, oblecl) {
        var xq = xe
        var yq = ye*Math.cos(rad(oblecl)) - ze*Math.sin(rad(oblecl))
        var zq = ye*Math.sin(rad(oblecl)) + ze*Math.cos(rad(oblecl))
        var ra = rev(deg(Math.atan2(yq, xq))) / 15
        var dec = deg(Math.atan2(zq, Math.sqrt(xq*xq + yq*yq)))
        return { ra: ra, dec: dec, dist: Math.sqrt(xq*xq+yq*yq+zq*zq) }
    }

    // Sun: returns equatorial + ecliptic-rect (xs,ys) used by the planets
    function sunPos(d) {
        var w = 282.9404 + 4.70935e-5 * d
        var e = 0.016709 - 1.151e-9 * d
        var M = rev(356.0470 + 0.9856002585 * d)
        var oblecl = 23.4393 - 3.563e-7 * d
        var E = M + deg(e*Math.sin(rad(M))*(1 + e*Math.cos(rad(M))))
        var xv = Math.cos(rad(E)) - e
        var yv = Math.sin(rad(E))*Math.sqrt(1 - e*e)
        var v = deg(Math.atan2(yv, xv))
        var r = Math.sqrt(xv*xv + yv*yv)
        var lon = rev(v + w)
        var xs = r*Math.cos(rad(lon)), ys = r*Math.sin(rad(lon))
        var eq = eclToEq(xs, ys, 0, oblecl)
        return { ra: eq.ra, dec: eq.dec, xs: xs, ys: ys, oblecl: oblecl, lon: lon }
    }

    // Moon: geocentric, with the main perturbation terms; returns equatorial + phase
    function moonPos(d, sun) {
        var N = rev(125.1228 - 0.0529538083 * d)
        var i = 5.1454
        var w = rev(318.0634 + 0.1643573223 * d)
        var a = 60.2666
        var e = 0.054900
        var M = rev(115.3654 + 13.0649929509 * d)
        var E = M + deg(e*Math.sin(rad(M))*(1 + e*Math.cos(rad(M))))
        for (var k=0; k<2; k++) E = E - (E - deg(e*Math.sin(rad(E))) - M) / (1 - e*Math.cos(rad(E)))
        var xv = a*(Math.cos(rad(E)) - e)
        var yv = a*Math.sqrt(1 - e*e)*Math.sin(rad(E))
        var v = rev(deg(Math.atan2(yv, xv)))
        var r = Math.sqrt(xv*xv + yv*yv)
        // position in ecliptic (geocentric)
        var xh = r*(Math.cos(rad(N))*Math.cos(rad(v+w)) - Math.sin(rad(N))*Math.sin(rad(v+w))*Math.cos(rad(i)))
        var yh = r*(Math.sin(rad(N))*Math.cos(rad(v+w)) + Math.cos(rad(N))*Math.sin(rad(v+w))*Math.cos(rad(i)))
        var zh = r*Math.sin(rad(v+w))*Math.sin(rad(i))
        var lonecl = deg(Math.atan2(yh, xh))
        var latecl = deg(Math.atan2(zh, Math.sqrt(xh*xh + yh*yh)))
        // perturbations
        var Ms = rev(356.0470 + 0.9856002585 * d)            // Sun mean anomaly
        var Ls = rev(sun.lon)                                 // Sun mean longitude approx
        var Lm = rev(N + w + M)                               // Moon mean longitude
        var D2 = rev(Lm - Ls)                                 // mean elongation
        var F = rev(Lm - N)                                   // argument of latitude
        lonecl += -1.274*Math.sin(rad(M - 2*D2))
                + 0.658*Math.sin(rad(2*D2))
                - 0.186*Math.sin(rad(Ms))
                - 0.059*Math.sin(rad(2*M - 2*D2))
                - 0.057*Math.sin(rad(M - 2*D2 + Ms))
                + 0.053*Math.sin(rad(M + 2*D2))
                + 0.046*Math.sin(rad(2*D2 - Ms))
                + 0.041*Math.sin(rad(M - Ms))
                - 0.035*Math.sin(rad(D2))
                - 0.031*Math.sin(rad(M + Ms))
        latecl += -0.173*Math.sin(rad(F - 2*D2))
                - 0.055*Math.sin(rad(M - F - 2*D2))
                - 0.046*Math.sin(rad(M + F - 2*D2))
                + 0.033*Math.sin(rad(F + 2*D2))
        var xe = Math.cos(rad(lonecl))*Math.cos(rad(latecl))
        var ye = Math.sin(rad(lonecl))*Math.cos(rad(latecl))
        var ze = Math.sin(rad(latecl))
        var eq = eclToEq(xe, ye, ze, sun.oblecl)
        return { ra: eq.ra, dec: eq.dec }
    }

    // planet orbital elements (Schlyter): each as functions of d
    function planetPos(d, sun, P) {
        var N = rev(P.N0 + P.Nd*d), i = P.i0 + P.id*d
        var w = rev(P.w0 + P.wd*d), a = P.a
        var e = P.e0 + P.ed*d, M = rev(P.M0 + P.Md*d)
        var E = M + deg(e*Math.sin(rad(M))*(1 + e*Math.cos(rad(M))))
        for (var k=0; k<3; k++) E = E - (E - deg(e*Math.sin(rad(E))) - M) / (1 - e*Math.cos(rad(E)))
        var xv = a*(Math.cos(rad(E)) - e)
        var yv = a*Math.sqrt(1 - e*e)*Math.sin(rad(E))
        var v = rev(deg(Math.atan2(yv, xv)))
        var r = Math.sqrt(xv*xv + yv*yv)
        var xh = r*(Math.cos(rad(N))*Math.cos(rad(v+w)) - Math.sin(rad(N))*Math.sin(rad(v+w))*Math.cos(rad(i)))
        var yh = r*(Math.sin(rad(N))*Math.cos(rad(v+w)) + Math.cos(rad(N))*Math.sin(rad(v+w))*Math.cos(rad(i)))
        var zh = r*Math.sin(rad(v+w))*Math.sin(rad(i))
        // geocentric = heliocentric + sun's geocentric rect (xs,ys,0)
        var eq = eclToEq(xh + sun.xs, yh + sun.ys, zh, sun.oblecl)
        return { ra: eq.ra, dec: eq.dec }
    }

    readonly property var planetDefs: [
        {n:"Mercure", tint:Qt.rgba(0.78,0.80,0.85,1), sz:3, N0:48.3313,Nd:3.24587e-5, i0:7.0047,id:5.00e-8, w0:29.1241,wd:1.01444e-5, a:0.387098, e0:0.205635,ed:5.59e-10, M0:168.6562,Md:4.0923344368},
        {n:"Vénus", tint:Qt.rgba(1,0.97,0.88,1), sz:5, N0:76.6799,Nd:2.46590e-5, i0:3.3946,id:2.75e-8, w0:54.8910,wd:1.38374e-5, a:0.723330, e0:0.006773,ed:-1.302e-9, M0:48.0052,Md:1.6021302244},
        {n:"Mars", tint:Qt.rgba(0.86,0.43,0.31,1), sz:4, N0:49.5574,Nd:2.11081e-5, i0:1.8497,id:-1.78e-8, w0:286.5016,wd:2.92961e-5, a:1.523688, e0:0.093405,ed:2.516e-9, M0:18.6021,Md:0.5240207766},
        {n:"Jupiter", tint:Qt.rgba(0.94,0.86,0.70,1), sz:5, N0:100.4542,Nd:2.76854e-5, i0:1.3030,id:-1.557e-7, w0:273.8777,wd:1.64505e-5, a:5.20256, e0:0.048498,ed:4.469e-9, M0:19.8950,Md:0.0830853001},
        {n:"Saturne", tint:Qt.rgba(0.92,0.84,0.59,1), sz:4, N0:113.6634,Nd:2.38980e-5, i0:2.4886,id:-1.081e-7, w0:339.3939,wd:2.97661e-5, a:9.55475, e0:0.055546,ed:-9.499e-9, M0:316.9670,Md:0.0334442282},
        // Uranus & Neptune — Schlyter elements; fainter (mag ~5.7 / 7.8), so dimmed a touch.
        {n:"Uranus",  tint:Qt.rgba(0.68,0.88,0.90,1), sz:4, N0:74.0005,Nd:1.3978e-5,  i0:0.7733,id:1.9e-8,   w0:96.6612,wd:3.0565e-5,  a:19.18171, e0:0.047318,ed:7.45e-9, M0:142.5905,Md:0.011725806},
        {n:"Neptune", tint:Qt.rgba(0.45,0.58,0.95,1), sz:4, N0:131.7806,Nd:3.0173e-5, i0:1.7700,id:-2.55e-7, w0:272.8461,wd:-6.027e-6, a:30.05826, e0:0.008606,ed:2.15e-9, M0:260.2471,Md:0.005995147}
    ]

    // ════════════════ computed projection (rebuilt on time/location change) ════════════════
    property var stars: []
    property var starsFaint: []     // anonymous BSC5 fill-ins (single Canvas layer)
    property var dsos: []
    property var conLines: []
    property var conLabels: []
    property var boundLines: []
    property var planets: []
    property var moonState: ({})
    property var sunState: ({})
    property real sunAltitude: -90
    property var satellites: []
    property bool satActive: false       // SkyChart sets this true while the sat layer is shown

    function findStar(name) { for (var i=0;i<catalog.length;i++) if (catalog[i].n === name) return catalog[i]; return null }

    // ── object search ───────────────────────────────────────────────────
    function _norm(v) { return ("" + v).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    property var _searchIdx: null
    function _buildIndex() {
        var ix = []
        function add(kind, name) { ix.push({ kind: kind, name: name, disp: label(name), key: _norm(name) + " " + _norm(label(name)) }) }
        for (var i = 0; i < catalog.length; i++) add("star", catalog[i].n)
        for (var d = 0; d < dsoCatalog.length; d++) add("dso", dsoCatalog[d].n)
        for (var p = 0; p < planetDefs.length; p++) add("planet", planetDefs[p].n)
        add("moon", "Lune"); add("sun", "Soleil")
        _searchIdx = ix
    }
    function search(q) {
        if (!_searchIdx) _buildIndex()
        var nq = _norm(q)
        if (!nq) return []
        var ex = [], pre = [], sub = []
        for (var i = 0; i < _searchIdx.length; i++) {
            var e = _searchIdx[i]
            var words = e.key.split(" ")
            if (words.indexOf(nq) >= 0) ex.push(e)
            else if (words.some(function(w){ return w.indexOf(nq) === 0 })) pre.push(e)
            else if (e.key.indexOf(nq) >= 0) sub.push(e)
        }
        return ex.concat(pre).concat(sub).slice(0, 5)
    }
    // resolve an object's CURRENT place, even below the horizon (+ next rise)
    function locate(kind, name) {
        if (kind === "moon") { var ms = moonState; return ms && ms.alt !== undefined ? { alt: ms.alt, az: ms.az, x: ms.x || 0, y: ms.y || 0, up: ms.alt > 0, rise: "" } : null }
        if (kind === "sun")  { var ss = sunState;  return ss && ss.alt !== undefined ? { alt: ss.alt, az: ss.az, x: ss.x || 0, y: ss.y || 0, up: ss.alt > 0, rise: "" } : null }
        if (kind === "planet") {
            for (var pi = 0; pi < planets.length; pi++) if (planets[pi].name === name)
                return { alt: planets[pi].alt, az: planets[pi].az, x: planets[pi].x, y: planets[pi].y, up: planets[pi].alt > 0, rise: "" }
            return { alt: -1, az: 0, x: 0, y: 0, up: false, rise: "" }   // computed but below horizon → not in planets[]
        }
        var ra = null, de = null
        if (kind === "star") { var st = findStar(name); if (st) { ra = st.ra; de = st.de } }
        else if (kind === "dso") { for (var di = 0; di < dsoCatalog.length; di++) if (dsoCatalog[di].n === name) { ra = dsoCatalog[di].ra; de = dsoCatalog[di].de } }
        if (ra === null) return null
        var t = observerTime, d = dayNumber(t)
        var ut = t.getUTCHours() + t.getUTCMinutes()/60 + t.getUTCSeconds()/3600
        var pe = Config.skychartPrecession ? precess(ra, de, t) : { ra: ra, de: de }
        var h = eqToHoriz(pe.ra, pe.de, lstDeg(d, ut))
        var p = project(h.alt, h.az)
        var res = { alt: h.alt, az: h.az, x: p ? p.x : 0, y: p ? p.y : 0, up: h.alt > 0 && !!p, rise: "" }
        if (!res.up) {
            for (var m = 10; m <= 720; m += 10) {           // next 12h, 10-min steps
                var tt = new Date(t.getTime() + m * 60000)
                var hh = eqToHoriz(pe.ra, pe.de, lstDeg(dayNumber(tt), tt.getUTCHours() + tt.getUTCMinutes()/60 + tt.getUTCSeconds()/3600))
                if (hh.alt > 0) { res.rise = Qt.formatTime(tt, "HH:mm"); res.riseAz = hh.az; break }
            }
        }
        return res
    }

    // Localized display name for a sky object (star / DSO / constellation / planet / satellite).
    // The raw `n:` value stays the internal matching key (pos[], segments, findStar); only the
    // rendered label is translated, via the lexicon, falling back to the raw name when absent.
    function label(raw) {
        if (!raw) return ""
        var k = "skychart.sky-" + raw
        var v = Config.t(k)
        return v === k ? raw : v
    }

    // moon altitude (deg) at an arbitrary time — used by Météore to find moonrise/set
    function moonAltAt(t) {
        var d = dayNumber(t)
        var ut = t.getUTCHours() + t.getUTCMinutes()/60 + t.getUTCSeconds()/3600
        var sun = sunPos(d)
        var mo = moonPos(d, sun)
        return eqToHoriz(mo.ra, mo.dec, lstDeg(d, ut)).alt
    }

    function recompute() {
        var t = observerTime
        var d = dayNumber(t)
        var ut = t.getUTCHours() + t.getUTCMinutes()/60 + t.getUTCSeconds()/3600
        var lstD = lstDeg(d, ut)

        // stars (cache alt/az/xy by name for the line builder)
        var pos = {}
        var outStars = []
        for (var i=0;i<catalog.length;i++) {
            var s = catalog[i]
            var pe = Config.skychartPrecession ? precess(s.ra, s.de, t) : { ra: s.ra, de: s.de }
            var h = eqToHoriz(pe.ra, pe.de, lstD)
            var p = project(h.alt, h.az)
            pos[s.n] = p ? {x:p.x, y:p.y, alt:h.alt, az:h.az} : null
            if (p) outStars.push({ x:p.x, y:p.y, mag:s.m, name:s.n, alt:h.alt, az:h.az })
        }
        stars = outStars

        // faint anonymous stars (BSC5 fill-ins) — drawn as one Canvas layer
        var outF = []
        if (Config.skychartFaintStars) {
            for (var fi = 0; fi < Stars.extra.length; fi++) {
                var fs = Stars.extra[fi]
                var fpe = Config.skychartPrecession ? precess(fs.ra, fs.de, t) : { ra: fs.ra, de: fs.de }
                var fh = eqToHoriz(fpe.ra, fpe.de, lstD)
                if (fh.alt < -1) continue
                var fp = project(fh.alt, fh.az)
                if (fp) outF.push({ x: fp.x, y: fp.y, mag: fs.m })
            }
        }
        starsFaint = outF

        // deep-sky objects (same pipeline as stars: precess → horizon → project)
        var outD = []
        for (var di=0; di<dsoCatalog.length; di++) {
            var dso = dsoCatalog[di]
            var dpe = Config.skychartPrecession ? precess(dso.ra, dso.de, t) : { ra: dso.ra, de: dso.de }
            var dh = eqToHoriz(dpe.ra, dpe.de, lstD)
            var dp = project(dh.alt, dh.az)
            if (dp) outD.push({ x:dp.x, y:dp.y, name:dso.n, type:dso.type, mag:dso.m, alt:dh.alt, az:dh.az })
        }
        dsos = outD

        // constellation lines + labels (only segments with both ends up)
        var lines = [], labels = []
        for (var c=0;c<constellations.length;c++) {
            var con = constellations[c], any = false
            for (var sg=0; sg<con.seg.length; sg++) {
                var A = pos[con.seg[sg][0]], B = pos[con.seg[sg][1]]
                if (A && B) { lines.push({x1:A.x,y1:A.y,x2:B.x,y2:B.y}); any = true }
            }
            var lp = pos[con.lab]
            if (lp && any) labels.push({ x:lp.x, y:lp.y, name:con.n })
        }
        conLines = lines; conLabels = labels

        // constellation boundaries — sample each extent box's 4 edges, project, connect both-up pairs
        var bl = []
        var K = 8
        function projRD(raH, deDeg) {
            var pe2 = Config.skychartPrecession ? precess(raH, deDeg, t) : { ra: raH, de: deDeg }
            var hh = eqToHoriz(pe2.ra, pe2.de, lstD)
            return project(hh.alt, hh.az)
        }
        for (var bi=0; bi<conBoundaries.length; bi++) {
            var bx = conBoundaries[bi], pts = []
            for (var e1=0; e1<=K; e1++) pts.push({ ra: bx.ra0 + (bx.ra1-bx.ra0)*e1/K, de: bx.de0 })   // bottom
            for (var e2=1; e2<=K; e2++) pts.push({ ra: bx.ra1, de: bx.de0 + (bx.de1-bx.de0)*e2/K })    // right
            for (var e3=1; e3<=K; e3++) pts.push({ ra: bx.ra1 + (bx.ra0-bx.ra1)*e3/K, de: bx.de1 })   // top
            for (var e4=1; e4<=K; e4++) pts.push({ ra: bx.ra0, de: bx.de1 + (bx.de0-bx.de1)*e4/K })    // left
            for (var pi2=0; pi2<pts.length-1; pi2++) {
                var A = projRD(pts[pi2].ra, pts[pi2].de), B = projRD(pts[pi2+1].ra, pts[pi2+1].de)
                if (A && B) bl.push({ x1:A.x, y1:A.y, x2:B.x, y2:B.y })
            }
        }
        boundLines = bl

        // sun
        var sun = sunPos(d)
        var sh = eqToHoriz(sun.ra, sun.dec, lstD)
        sunAltitude = sh.alt
        var sp = project(sh.alt, sh.az)
        sunState = { alt:sh.alt, az:sh.az, x: sp?sp.x:0, y: sp?sp.y:0, vis: !!sp }

        // moon
        var mo = moonPos(d, sun)
        var mh = eqToHoriz(mo.ra, mo.dec, lstD)
        var mp = project(mh.alt, mh.az)
        moonState = {
            alt: mh.alt, az: mh.az, x: mp?mp.x:0, y: mp?mp.y:0, vis: !!mp,
            phase: LunarConsoleState.phaseAt(t), illum: LunarConsoleState.illumAt(t),
            phaseName: LunarConsoleState.phaseName(LunarConsoleState.phaseAt(t))
        }

        // planets
        var outP = []
        for (var pi=0; pi<planetDefs.length; pi++) {
            var P = planetDefs[pi]
            var pp = planetPos(d, sun, P)
            var ph = eqToHoriz(pp.ra, pp.dec, lstD)
            var pj = project(ph.alt, ph.az)
            if (pj) outP.push({ x:pj.x, y:pj.y, name:P.n, tint:P.tint, sz:P.sz, alt:ph.alt, az:ph.az })
        }
        planets = outP
    }

    onObserverTimeChanged: recompute()
    Component.onCompleted: recompute()

    // ── satellites: recomputed on a fast tick (they move ~1°/s) while the layer is shown ──
    function recomputeSats() {
        if (!satActive) return
        var t = observerTime
        var d = dayNumber(t)
        var ut = t.getUTCHours() + t.getUTCMinutes()/60 + t.getUTCSeconds()/3600
        var lstD = lstDeg(d, ut)
        var out = []
        for (var i=0; i<satTargets.length; i++) {
            var tg = satTargets[i], tle = satTLE[tg.catnr]
            if (!tle) continue
            var la = satLookAngle(satEci(tle, t), lstD)
            if (la.alt < 0) continue
            var p = project(la.alt, la.az)
            if (!p) continue
            var trk = []                                       // short forward heading track (~4 min)
            for (var s=1; s<=8; s++) {
                var tt = new Date(t.getTime() + s*30000)
                var dd = dayNumber(tt), uu = tt.getUTCHours() + tt.getUTCMinutes()/60 + tt.getUTCSeconds()/3600
                var la2 = satLookAngle(satEci(tle, tt), lstDeg(dd, uu))
                if (la2.alt < 0) break
                var p2 = project(la2.alt, la2.az); if (p2) trk.push({ x:p2.x, y:p2.y })
            }
            out.push({ x:p.x, y:p.y, name:tg.name, tint:tg.tint, alt:la.alt, az:la.az, range:la.range, track:trk })
        }
        satellites = out
    }
    property Timer _satTimer: Timer {
        interval: 2000; repeat: true; triggeredOnStart: true; running: sky.satActive
        onTriggered: sky.recomputeSats()
    }

    function fetchTLE() { tleProc.running = true }
    property Process tleProc: Process {
        running: false
        command: ["sh","-c","curl -sf --max-time 8 --connect-timeout 4 'https://celestrak.org/NORAD/elements/gp.php?GROUP=visual&FORMAT=TLE'"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ tleProc.buf += t } }
        onExited: function() {
            try {
                var lines = tleProc.buf.split("\n")
                var want = {}; for (var i=0; i<sky.satTargets.length; i++) want[sky.satTargets[i].catnr] = true
                var map = {}
                for (var j=0; j+1<lines.length; j++) {
                    if (lines[j].charAt(0) === "1" && lines[j].charAt(1) === " " && lines[j+1].charAt(0) === "2") {
                        var catnr = parseInt(lines[j].substring(2, 7))
                        if (want[catnr]) map[catnr] = { name: (j>0 ? lines[j-1] : "").trim(), l1: lines[j], l2: lines[j+1] }
                    }
                }
                sky.satTLE = map
                sky.recomputeSats()
            } catch (e) { }
            tleProc.buf = ""
        }
    }
}
