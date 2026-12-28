pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Io
import "sun-logic.js" as Sun
import "paint-logic.js" as Paint

// WallpaperState — the one way to change a wallpaper: from Settings, a favourite, the hour or the
// rotation. A wallpaper is a picture's path, or "we:<id>" for a Wallpaper Engine one. Still pictures
// come in with one of the ways of overlays/Moonrise.qml, or a fade.
Singleton {
    id: wp
    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Wallpapers/Selene/"
    readonly property string scripts: Quickshell.env("HOME") + "/.config/hypr/scripts/"
    property var rising: ({})              // output → picture on its way in
    property var risen: ({})               // output → the one that covers the whole screen now: what lay under it can go
    readonly property var ways: ["moonrise", "aurora", "stardust", "comet"]
    property string way: "moonrise"        // how the one under way comes in (overlays/Moonrise.qml)

    function screensFor(s) { return s === "*" ? Quickshell.screens.map(function(x) { return x.name }) : s ? [s] : [] }
    function live(path) { return String(path).indexOf("we:") === 0 }
    // the ones Selene paints itself (overlays/PaintedWallpapers.qml)
    readonly property var paintedOnes: ["selene:moon-gate", "selene:open-lake"]
    function painted(path) { return String(path).indexOf("selene:") === 0 }
    function preview(path) { return painted(path) ? "file://" + Quickshell.shellPath("assets/painted/wall-" + String(path).slice(7) + ".jpg") : "" }
    // stops the live wallpaper of a screen, awake or put to sleep
    function clearLive(s) {
        var who = "linux-wallpaperengine.*screen-root " + s.replace(/[^\w-]/g, "") + "( |$)"
        Quickshell.execDetached(["sh", "-c", 'pkill -CONT -f -- "$1"; pkill -f -- "$1"', "_", who])
    }
    // written down once, at the end of the moment: when a wallpaper brings its palette along, two writes in a row lost the second change
    function save() { Qt.callLater(Config.save) }
    function current(s) { return Paint.wallpaperOf(Config.wallpapersByScreen, Config.wallpaper, dir, s) }

    function apply(path, screen) {
        var ss = screensFor(screen || "*"); if (!path || !ss.length) return
        if (painted(path) && paintedOnes.indexOf(path) < 0) return
        if (live(path) && !(Config.has("linux-wallpaperengine") && Config.liveWallpaperEnabled)) return
        var m = Object.assign({}, Config.wallpapersByScreen || ({})), r = Object.assign({}, rising), c = Object.assign({}, risen)
        if (!Object.keys(rising).length) way = Config.wallTransition === "surprise" ? ways[Math.floor(Math.random() * ways.length)] : Config.wallTransition
        ss.forEach(function(s) {
            delete c[s]
            if (live(path)) { delete r[s]; Quickshell.execDetached([wp.scripts + "apply-live-wallpaper.sh", s, path.slice(3)]) }
            else if (painted(path)) delete r[s]          // its own window fades in
            else if (Config.wallTransition !== "fade" && Motion.on && !Effects.gamesActive && !Motion.covered && !(Laptop.onBattery && Config.batteryLight)) r[s] = path
            else { delete r[s]; wp.settle(path, s, painted(current(s)) ? "none" : "fade") }      // a painted one fades away over it
            m[s] = path
        })
        risen = c; rising = r
        Config.wallpapersByScreen = m
        if (!live(path) && !painted(path)) Config.wallpaper = path.split("/").pop()      // the lock screen's fallback; live ones leave it alone
        save()
    }
    // hands the picture to the wallpaper daemon, and stops a live wallpaper that would cover it
    function settle(path, s, how) {
        var who = "linux-wallpaperengine.*screen-root " + s.replace(/[^\w-]/g, "") + "( |$)"
        Quickshell.execDetached(["sh", "-c", 'awww img "$1" -o "$2" --resize crop --crop-gravity center --transition-type "$3" --transition-duration 1 --transition-fps 60; pkill -CONT -f -- "$4"; pkill -f -- "$4"', "_", path, s, how, who])
    }
    function covers(s) { var r = Object.assign({}, risen); r[s] = rising[s]; risen = r }
    function arrived(s) { var r = Object.assign({}, rising); delete r[s]; rising = r }

    // ── favourites: [{path, palette}] ──
    readonly property var favourites: Config.wallFavs || []
    function favourite(path) { return favourites.find(function(f) { return f.path === path }) || null }
    // remembers the palette in use now; doing it again updates the palette
    function keep(path) { if (!path) return; Config.wallFavs = favourites.filter(function(f) { return f.path !== path }).concat([{ path: path, palette: Config.activePalette || "" }]); save() }
    function drop(path) { Config.wallFavs = favourites.filter(function(f) { return f.path !== path }); save() }
    function wear(f, screen) {
        apply(f.path, screen)
        if ((f.palette || "") === (Config.activePalette || "")) return
        var p = (Config.palettes || []).find(function(x) { return x && x.name === f.palette })
        if (p) Config.applyPalette(p); else if (!f.palette) Config.resetPalette()
    }

    // ── by itself: with the sky's hour, or in turn ──
    function setHour(part, path) { var h = Object.assign({}, Config.wallHours || ({})); if (path) h[part] = path; else delete h[part]; Config.wallHours = h; Config.wallPart = ""; save(); check() }
    function check() {
        if (Effects.gamesActive) return                 // waits for the game to end
        if (Config.wallAuto === "hours") {
            var part = Sun.part(new Date(), Config.weatherLat, Config.weatherLon)
            if (part === Config.wallPart) return        // a picture chosen by hand stays until the next hour
            Config.wallPart = part; save()
            var p = (Config.wallHours || ({}))[part]
            if (p && screensFor("*").some(function(s) { return wp.current(s) !== p })) apply(p, "*")
        } else if (Config.wallAuto === "turn" && favourites.length > 1) {
            var now = Date.now(); if (now - Config.wallLast < Config.wallEvery * 60000) return
            next()
        }
    }
    function next() {
        if (!favourites.length) return
        var cur = current(Quickshell.screens[0].name), i = favourites.findIndex(function(f) { return f.path === cur })
        Config.wallLast = Date.now(); wear(favourites[(i + 1) % favourites.length], "*")
    }
    Timer { interval: 60000; repeat: true; running: Config.wallAuto !== "off"; onTriggered: wp.check() }
    Connections { target: Config; function onWallAutoChanged() { if (Config.wallAuto === "hours") Config.wallPart = ""; else Config.wallLast = Date.now(); soon.restart() } }
    Timer { id: soon; interval: 1500; running: true; onTriggered: wp.check() }

    IpcHandler {
        target: "wallpaper"
        function set(path: string, screen: string): void { wp.apply(path, screen || "*") }
        function next(): void { wp.next() }
        function keep(): void { wp.keep(wp.current(Quickshell.screens[0].name)) }
        function state(): string { return JSON.stringify({ now: Config.wallpapersByScreen, rising: wp.rising, auto: Config.wallAuto, part: Sun.part(new Date(), Config.weatherLat, Config.weatherLon), favourites: wp.favourites }) }
    }
}
