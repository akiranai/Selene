pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Selene motion vocabulary — one heartbeat for the whole shell.
// Choreographed entrances/exits read their timing from here so every surface
// moves to the same rhythm and SeleneControl's speed knob governs everything.
// Naming: surfaces are SUMMONED (bloom with overshoot), they ECLIPSE on close
// (recede into the moon), and their contents RISE in staggered beats.
QtObject {
    // master switch + speed (mirrors Theme so call-sites need one symbol)
    property bool light: false                     // on battery with "gentler on battery": skies run at 24 fps, the picture rests
    // "Lighter scenes" (Settings, off by default), for a small graphics chip: the big painted scenes are drawn this much smaller (Lighter.qml) and 30 times a second
    function fine(w, h, ratio) { return Config.lightScenes ? Qt.size(Math.max(1, Math.round(w * ratio * 0.6)), Math.max(1, Math.round(h * ratio * 0.6))) : Qt.size(0, 0) }      // 0, 0: as large as it is
    function sceneTime(t) { return Config.lightScenes ? Math.floor(t * 30 + 0.001) / 30 : t }
    readonly property bool on:   Config.animations
    readonly property real _spd: Config.animSpeed > 0 ? Config.animSpeed : 1.0

    // ── choreography ────────────────────────────────────────────────────────
    // beat: delay between staggered siblings (ring orbs, journal rows, clusters)
    readonly property int beat: !on ? 0 : Math.round(60 / _spd)

    // motionFeel: 0 = snappy (shorter), 1 = smooth (longer); 0.5 reproduces the base timings.
    readonly property real _feel: 0.6 + 0.8 * Config.motionFeel
    function pace(ms) { return Math.round(ms * _feel / _spd) }                   // any time as the two settings want it
    readonly property int summonDur:  !on ? 0 : Math.round(380 * _feel / _spd)  // disc open
    readonly property int eclipseDur: !on ? 0 : Math.round(240 * _feel / _spd)  // disc close
    // a disc closing: on the lake it goes with the water; during a swap the next disc is already coming (without animations: it stays until the next window is there)
    readonly property int shutDur: !on ? (ModalState.active !== "" ? 70 : 0) : CarouselManager.styled ? Math.round(CarouselManager.styleDur * 0.80) : Config.menuScene !== "nebula" && !CarouselManager.transitioning ? Math.round(eclipseDur * 2.1) : eclipseDur
    // a window that goes holds all pictures for some 30 ms: a menu's own waits until nothing moves any more, the lake drawn back or the change over
    readonly property int tail: !on || Config.menuScene === "nebula" ? 0 : CarouselManager.styled ? Math.round(CarouselManager.styleDur * 0.2) + 60 : CarouselManager.transitioning ? 0 : Math.max(0, pace(640) - shutDur) + 30
    // how the painted clock opens this time: 0 plainly, 1 an eclipse moves off it, 2 drawn in starlight. ModalState asks at every fresh opening
    property int clockStory: 0
    readonly property int clockStoryDur: Math.round((clockStory === 1 ? 1500 : 1700) * _feel / _spd)
    function pickStory() {
        if (!on || Config.menuScene === "nebula") { clockStory = 0; return }
        if (Config.clockOpening !== "both") { clockStory = Config.clockOpening === "eclipse" ? 1 : 2; return }
        // the eclipse is the first opening of a day, and now and then a surprise
        var day = Qt.formatDate(new Date(), "yyyy-MM-dd"), first = ("" + dayFile.text()).trim() !== day
        if (first) dayFile.setText(day + "\n")
        clockStory = first || _told !== 1 && Math.random() < 1 / 12 ? 1 : 2
        _told = clockStory
    }
    property int _told: 0        // never two eclipses in a row
    property FileView dayFile: FileView { path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/selene/eclipse-day"; blockLoading: true; printErrors: false }
    function grow(p, closing) { return clockStory > 0 && !closing || CarouselManager.styled ? 1 : 0.6 + 0.4 * Math.min(1, p * 2) }
    readonly property real shutTo: CarouselManager.styled || !on && ModalState.active !== "" ? 1 : 0      // a menu that makes room for the next one holds still and only fades: the clock stays
    readonly property int easeOpen: Config.menuScene !== "nebula" ? Easing.InOutCubic : Easing.OutCubic      // on the lake the water comes first
    readonly property int easeShut: CarouselManager.styled ? Easing.InExpo : Easing.InOutCubic
    // every menu shows the same clockwork, so it can stay while the menu round it changes
    property real clockTurn: 0
    property real clockTime: 0
    property real clockWind: 0
    readonly property int riseDur:    Math.round(420 * _feel / _spd)  // per-item staggered rise
    readonly property int glintDur:   Math.round(700 / _spd)          // sparkle flares / rim flash (feel-independent)

    // ── ambient clock ───────────────────────────────────────────────────────
    // One slow heartbeat for motion that never stops (see SlowPhase). All windows step on
    // the same tick, 36 times a second: a whole fraction of 144 Hz, so the steps stay even.
    signal ambientTick(real dt)
    signal calmTick(real dt)          // the same, but no quicker than at rest: for the bar, which lies under the menus
    property real _calm: 0
    // the desktop is hidden (lock or screensaver, set by Later.qml): the bar holds still
    property bool covered: false
    property int  ambientMs: 27      // Later.qml slows this on battery
    // a painted menu is open: twice as many steps, so the clockwork runs smoothly (not on battery)
    readonly property bool menuOpen: !light && !covered && Config.menuScene !== "nebula" && ModalState.active !== ""        // (also during a swap)
    property int  menuMs: 13
    property real _last: 0
    property Timer _ambient: Timer {
        interval: menuOpen ? Math.min(ambientMs, menuMs) : ambientMs; repeat: true; running: on
        onRunningChanged: _last = 0
        onTriggered: {
            var now = Date.now(), dt = _last > 0 ? (now - _last) / 1000 : 0
            _last = now
            if (dt > 0 && dt < 0.1 && menuOpen) { clockTurn = (clockTurn + dt * 0.045) % (2 * Math.PI); clockTime = (clockTime + dt) % 7200 }
            if (dt > 0) ambientTick(Math.min(dt, 0.1))   // clamp resume and clock jumps
            if (dt > 0) { _calm += dt; if (_calm > (ambientMs - 6) / 1000) { calmTick(Math.min(_calm, 0.1)); _calm = 0 } }
        }
    }

    readonly property int easeEclipse: easeShut
}
