import "."
import ".."
import Quickshell
import QtQuick

// A whole painted menu: its clock (DiscCrown) and the things on it, two separate children. When one menu changes into another
// (CarouselManager) its things turn one hour and go before those of the next one come; its clock stays until the next menu, which shows
// the very same one (Dial), has taken over. A change can be called on, called back or stopped at any moment: all goes on from what is seen.
// The first opening of a day: the shadow of an eclipse moves off all of it (shaders/disc-veil.frag, Motion.clockStory 1).
Item {
    id: veil
    property string menu: ""
    property bool shown: false
    property real prog: 1                    // how far the menu is open, 0..1
    property bool closing: false
    property real zoom: 1                    // the menu's size
    readonly property int index: CarouselManager.indexOf(menu)
    readonly property int dur: CarouselManager.styleDur
    anchors.fill: parent

    property real things: 1                  // how much of the things is seen
    property real dial: 1                    // and of the clock
    readonly property bool fading: things > 0.001 && things < 0.999
    readonly property real tilt: CarouselManager.lake ? _from + (_to - _from) * CarouselManager.eased : CarouselManager.tiltFor(menu)      // degrees
    property real _from: 0
    property real _to: 0
    property bool going: false
    property real _was: 1
    onDialChanged: { if (dial > 0.96 && _was <= 0.96 && Dial.on && shown) Dial.holder = menu; _was = dial }      // its clock is all there: from here on the moon is this one's
    function rest() { incoming.stop(); leaveThings.stop(); leaveDial.stop(); fadeAway.stop(); back.stop(); going = false; things = 1; dial = 1; _from = 0; _to = 0 }
    Connections {
        target: CarouselManager
        function onHold() { var t = veil.tilt; veil._to = t; veil._from = t }
        function onBegan() {
            var to = CarouselManager.toIdx, bare = CarouselManager.surfaces[to].name === "settings"       // no clock there: it leaves as well
            var under = !bare && Dial.shows(CarouselManager.surfaces[to].name)                          // called back while still open: it lies below this one
            back.stop()
            if (veil.index === to) {
                if (veil.shown) Dial.holder = veil.dial > 0.96 ? veil.menu : ""
                leaveThings.stop(); leaveDial.stop(); fadeAway.stop(); veil.going = false
                if (!veil.shown) { veil.things = 0; veil.dial = 0 }
                if (veil.things < 0.02) veil._from = -40 * CarouselManager.navDir
                veil._to = 0
                var late = ModalState.active === "", fresh = CarouselManager.surfaces[CarouselManager.fromIdx].name === "settings"
                dialIn.wait = late || veil.dial > 0.02 || veil.shown ? 0 : fresh ? 0.14 : 0.06; dialIn.take = veil.shown && !fresh ? 0.10 : fresh ? 0.40 : late ? 0.20 : 0.30
                thingsIn.wait = veil.things > 0.02 ? 0 : 0.40
                incoming.restart()
            } else if (veil.shown) {
                veil._to = veil._from + 40 * CarouselManager.navDir
                if (!veil.going) { incoming.stop(); veil.going = true; leaveThings.restart(); leaveDial.restart() }
                if (bare || under) { leaveDial.stop(); fade.wait = bare ? 0 : 0.10; fade.take = bare ? 0.46 : 0.24; fadeAway.restart() }      // not before the one below is whole again
            }
        }
        function onHalted() { incoming.stop(); if (veil.going) { leaveDial.stop(); fade.wait = 0; fade.take = 0.46; fadeAway.restart() } }
    }
    // called back while it was closing: whatever a stopped change has left undone
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active === veil.menu && veil.shown && !CarouselManager.transitioning && (veil.things < 1 || veil.dial < 1)) { leaveThings.stop(); leaveDial.stop(); fadeAway.stop(); veil.going = false; back.restart() } } }
    ParallelAnimation { id: incoming
        SequentialAnimation { id: thingsIn; property real wait: 0.40; PauseAnimation { duration: veil.dur * thingsIn.wait } NumberAnimation { target: veil; property: "things"; to: 1; duration: veil.dur * 0.42; easing.type: Easing.InOutSine } }
        SequentialAnimation { id: dialIn; property real wait: 0.06; property real take: 0.30; PauseAnimation { duration: veil.dur * dialIn.wait } NumberAnimation { target: veil; property: "dial"; to: 1; duration: veil.dur * dialIn.take; easing.type: Easing.InOutSine } }
    }
    NumberAnimation { id: leaveThings; target: veil; property: "things"; to: 0; duration: veil.dur * 0.32; easing.type: Easing.InOutSine }
    SequentialAnimation { id: leaveDial
        NumberAnimation { target: veil; property: "dial"; to: 1; duration: veil.dur * 0.12 }
        PauseAnimation { duration: veil.dur * 0.25 }        // the next menu's clock stands before it by then (dialIn): two of them in motion would be seen as two
        NumberAnimation { target: veil; property: "dial"; to: 0; duration: veil.dur * 0.12; easing.type: Easing.InOutSine }
    }
    SequentialAnimation { id: fadeAway
        PauseAnimation { duration: veil.dur * fade.wait }
        NumberAnimation { target: veil; property: "dial"; to: 0; duration: veil.dur * fade.take; easing.type: Easing.InOutSine }
    }
    QtObject { id: fade; property real wait: 0; property real take: 0.46 }
    ParallelAnimation { id: back
        NumberAnimation { target: veil; properties: "things,dial"; to: 1; duration: Motion.on ? veil.dur * 0.40 : 0; easing.type: Easing.InOutSine }
        NumberAnimation { target: veil; properties: "_from,_to"; to: 0; duration: veil.dur * 0.40; easing.type: Easing.InOutSine }
    }
    // without animations: its things go at once, its clock stays until the next window has drawn the same one (Motion.shutDur)
    onClosingChanged: if (closing && !Motion.on && Config.menuScene !== "nebula" && ModalState.active !== "") things = 0
    // the words above the clock (0) and below it (180) wait until the little moon has walked past them
    function clear(at) {
        if (!Dial.on || !shown) return 1
        var near = Math.abs((((CarouselManager.lamp - at) % 360) + 540) % 360 - 180), t = Math.max(0, Math.min(1, (near - 9) / 17), Math.min(1, (Dial.k - 0.8) / 0.2))
        return t * t * (3 - 2 * t)
    }
    // nothing can be chosen that is not seen yet
    MouseArea { anchors.fill: parent; z: 1000; visible: veil.things < 0.4; acceptedButtons: Qt.AllButtons }

    // ── the eclipse ──
    property bool opening: false
    property real k: 0
    property real away: opening && ModalState.active !== menu ? 1 : 0      // closed before it was over: moon and crown go with the menu
    Behavior on away { enabled: Motion.on && veil.shown; NumberAnimation { duration: Math.round(Motion.shutDur * 0.75); easing.type: Easing.InOutSine } }
    onShownChanged: {
        if (!shown) { tale.stop(); opening = false; rest(); return }
        if (CarouselManager.transitioning) return
        rest()
        if (Motion.clockStory === 1) { k = 0; opening = true; tale.restart() }
    }
    NumberAnimation { id: tale; target: veil; property: "k"; from: 0; to: 1; duration: Motion.clockStoryDur; onFinished: veil.opening = false }
    // closed in the middle of it: it goes as it is and does not come up any further; called back, it goes on
    Connections { target: ModalState; function onActiveChanged() { if (veil.opening) { if (ModalState.active === veil.menu) tale.resume(); else tale.pause() } } }
    Image { id: moonSrc; visible: false; mipmap: true; source: Motion.clockStory === 1 || veil.opening ? Quickshell.shellPath("assets/painted/lake-moon.png") : "" }
    layer.enabled: shown && opening
    layer.smooth: true
    layer.effect: ShaderEffect {
        fragmentShader: Quickshell.shellPath("shaders/disc-veil.frag.qsb")
        property var moonTex: moonSrc
        property real k: veil.k
        property real radius: 258 * veil.zoom
        property real away: veil.away
        property size area: Qt.size(width, height)
        property color ink: Painted.ink
        property color glass: Painted.sky[0]
        property color low: Painted.sky[3]
        property color high: Painted.sky[4]
    }
}
