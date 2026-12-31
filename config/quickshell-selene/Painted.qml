pragma Singleton
import Quickshell
import Quickshell.Wayland
import QtQuick
import "paint-logic.js" as Paint
import "almanac-logic.js" as Almanac

Singleton {
    id: root
    // The colours of the painted surfaces (window switcher, lock screen, menus, lake): worked out from the palette in use, some palettes
    // tuned by hand (paint-logic.js). Another palette crosses over as quietly as Theme's own colours do.
    readonly property var night: Paint.paint(Config.paletteTokens)      // the figures of the palette in use, at once
    property var _was: null
    property var _to: null
    property real _way: 1
    Component.onCompleted: { _was = night; _to = night }
    onNightChanged: { if (!_to) return; _was = Paint.blend(_was, _to, _way); _to = night; if (Config.animations) cross.restart(); else { cross.stop(); _way = 1 } }
    NumberAnimation { id: cross; target: root; property: "_way"; from: 0; to: 1; duration: Motion.pace(420); easing.type: Easing.InOutQuad }
    // shade/mid/light of the clouds; sky top, sky low, haze, aurora low, aurora high; fire body, bright
    readonly property var colours: Paint.named(_to ? Paint.blend(_was, _to, _way) : night)
    readonly property color warm: colours.warm
    readonly property var tones: colours.tones
    readonly property var sky: colours.sky
    readonly property var fire: colours.fire
    readonly property color ink: Qt.tint(tones[2], Qt.rgba(1, 0.96, 0.88, 0.62))      // lines, signs and words on painted things
    // tonight's moon: 0 new, 0.5 full
    property real moon: Almanac.phaseAt(Date.now())
    Timer { interval: 1800000; running: true; repeat: true; onTriggered: root.moon = Almanac.phaseAt(Date.now()) }
    // the moon's seas and its dark side: from the palette, or as chosen in Settings
    readonly property color moonSea: Config.changed("moonMaria") ? Config.moonMaria : Qt.tint(tones[1], Qt.alpha(sky[2], 0.40))
    readonly property color moonEarth: Config.changed("moonEarthshine") ? Config.moonEarthshine : Qt.tint(tones[0], Qt.alpha(tones[1], 0.42))
    // Settings: Lock and sleep. "tree" the painted night, "picture" the user's own picture with the same clock and login.
    readonly property string lockScene: Config.lockScene === "picture" && Config.lockPicture !== "" ? "picture" : "tree"
    readonly property string lockPicture: Config.fileUrl(Config.lockPicture)
    // Settings: Menus. A picture of the user's own behind them; "" the lake.
    readonly property string menuPicture: Config.menuScene === "picture" ? Config.fileUrl(Config.menuPicture) : ""
    // Unlocking: a locked screen never shows what is behind it, so the lock lets go at once and LockDawn.qml
    // (an ordinary click-through layer with the same lake) parts above the real desktop.
    signal parted()
    // The lock lets go only once that layer is really drawn on every screen, and the layer opens only once the
    // lock has let go. With fixed times the desktop or an empty lake flashed in between.
    signal released()
    property bool locked: false           // the layer is there, empty, as long as the lock is; drawn over it (above_lock in hyprland.lua)
    property var covers: ({})             // screen name → drawn; only screens that show the lock (a switched-off one never draws)
    function part(screen) { cover(screen, false); parted() }
    onReleased: covers = ({})
    function cover(screen, on) { var c = Object.assign({}, covers); c[screen] = on; covers = c }
    readonly property bool covered: !Config.animations || Object.keys(covers).every(function(s) { return covers[s] })
    property var farewells: ({})          // screen name → what was on its lock screen (LockFarewell)
    // The pictures from before are let go by hand: each one holds its callback and that one the list the picture is kept in, a ring nothing
    // would ever sweep up. They are as large as the screen: 30 to 70 MB stayed behind at every unlock.
    function leave(screen, what) {
        var old = farewells[screen], f = Object.assign({}, farewells)
        f[screen] = what; farewells = f
        if (old) old.parts.splice(0).forEach(function(p) { p.keep.destroy() })
    }
    // Locking, the same the other way round: LockDawn takes a still picture of every screen, the lock comes on beneath it,
    // and the night closes over the picture. "closing" is true until the lock screen itself is to be seen.
    readonly property bool gentle: Config.animations
    signal freeze()
    signal unfreeze()
    property bool closing: false
    property var stills: ({})             // screen name → its picture is on the screen
    readonly property bool frozen: Quickshell.screens.every(function(s) { return stills[s.name] === true })
    function still(screen) { var c = Object.assign({}, stills); c[screen] = true; stills = c }
    function shut() { stills = ({}); closing = true; same = false; tooLong.restart(); freeze() }
    function open() { tooLong.stop(); same = false; if (closing) { closing = false; unfreeze() } }
    property bool same: false             // the screensaver already shows this night: nothing closes, clock and slips stay, only the login comes
    Timer { id: tooLong; interval: 2600; onTriggered: root.open() }      // whatever happens, the lock screen comes to the front
    // the screen that Vision, the scene of a menu or Win+Tab covers altogether: the wallpaper under it rests
    property string over: ""
    property string overMenu: ""
    property string overTab: ""
    function hides(name) { return over === name || overMenu === name || overTab === name }
    // seconds, the same for every surface that shows the lake, so one can take over from another
    function lakeTime() { return (Date.now() / 1000) % 36000 }

    // The night of the lock screen and the screensaver has that clock too, less what it has slept. On battery the lake comes to rest when
    // nobody has touched keys or mouse for a while: nothing falls any more, the wind dies down, and then nothing is drawn at all.
    property int nights: 0                // painted nights that run now (PaintedNight)
    property int seen: 0                  // and those of them on a screen that is not dark
    property bool resting: false
    property bool hushed: false           // it has come to a stop
    property real flow: 1                 // how fast it moves
    property var _drift: ({ at: 0, flow: 1, lost: 0 })
    // from here the seconds of the scene are counted, for all nights that run: when each began to count for itself, the one that parts
    // over the desktop stood ten hours beside the lock. It moves on while nobody sees a night, and after a day in any case: a shader
    // has no fine steps left for a longer time.
    property double nightFrom: 0
    function nightNow() {                 // ms; to be asked by timers, not in bindings
        _drift = Paint.drift(_drift, Date.now(), resting, 7000, 1400); flow = _drift.flow; hushed = resting && flow === 0
        var n = _drift.at - _drift.lost; if (!seen || n - nightFrom > 1e8) nightFrom = 36e6 * Math.floor(n / 36e6)
        return n
    }
    IdleMonitor { id: hands; enabled: root.nights > 0 && Motion.light; timeout: 1; respectInhibitors: false; onIsIdleChanged: if (!isIdle) root._wake() }
    Timer { interval: 20000; running: hands.enabled && hands.isIdle; onTriggered: root.resting = true }
    readonly property bool _mayRest: hands.enabled
    on_MayRestChanged: if (!_mayRest) _wake()
    function _wake() { if (resting) { nightNow(); resting = hushed = false } }      // first what it has slept until now
}
