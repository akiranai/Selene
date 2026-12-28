pragma Singleton
import QtQuick
import "."

// The clock of the painted menus while one menu changes into another. Both menus draw it, each in its own window, so both have to draw
// the very same one: its look goes from the leaving menu's to the arriving one's here (the plate in the middle opens like an iris, the
// hand turns to the new choice), and overlays/DialFace.qml shows this instead of its own look while `on`. The moon's walk and the turn
// of the wheels: CarouselManager. The things on the clock: overlays/DiscVeil.qml.
QtObject {
    id: dial
    property var faces: ({})              // menu -> its DialFace
    property bool on: false
    property var from: null               // the look it had when the change began (DialFace.look())
    property var to: null                 // the DialFace it will look like; null: Settings, which has no clock
    property string holder: ""           // which menu's window draws the little moon and its line while one changes into another (two windows are never quite in step: two of them in motion are seen as two); "": all
    property string giver: ""            // who had it before goes on for two frames more: better twice for a moment than not at all
    onHolderChanged: giving.restart()
    property Timer giving: Timer { interval: 40; onTriggered: dial.giver = dial.holder }
    function draws(m) { return !on || holder === "" || holder === m || giver === m }
    property real k: 1
    property NumberAnimation run: NumberAnimation { target: dial; property: "k"; from: 0; to: 1; duration: CarouselManager.styleDur; onFinished: dial.stop() }
    function stop() { run.stop(); on = false; from = null; to = null; k = 1; holder = "" }

    function change(a, b) {
        var A = faces[a], B = faces[b], was = on ? look() : A ? A.look() : B ? B.look() : null      // called on in the middle of a change: from what is seen now
        if (!was) return
        if (!on) { holder = A && ModalState.active !== "" ? a : ""; giver = holder }
        run.stop(); from = was; to = B || null; k = 0; on = true; run.start()
    }

    function s(a, b) { var t = Math.max(0, Math.min(1, (k - a) / (b - a))); return t * t * (3 - 2 * t) }
    function mix(a, b, t) { return a + (b - a) * t }
    function turn(a, b, t) { return a + (((b - a) % 360 + 540) % 360 - 180) * t }                    // the shorter way round
    function shows(m) { var f = faces[m]; return !!f && f.running }                                  // its window is still there, below the others
    // a part that only one of the two menus has goes early or comes late
    function part(a, b, gone, come) { return a === b ? b : b < a ? mix(a, b, s(0, gone)) : mix(a, b, s(come, 0.95)) }

    readonly property real size:  !from ? 520 : to ? mix(from.size, to.mySize, s(0, 1)) : from.size       // on the screen
    readonly property real moon:  !from ? 0.8 : to ? mix(from.moon, to.moon, s(0, 1)) : from.moon
    readonly property real plate: !from ? 46 : to ? mix(from.plate, to.myPlate, s(0.10, 0.84)) : from.plate
    readonly property real cover: !from ? 0 : !to ? from.cover : to.myCover > from.cover ? mix(from.cover, to.myCover, s(0.02, 0.20)) : mix(from.cover, to.myCover, s(0.64, 0.90))
    readonly property real heart: !from ? 0 : to ? part(from.heart, to.myHeart, 0.36, 0.58) : from.heart
    readonly property real jewel: !from ? 0 : to ? part(from.jewel, to.myJewel, 0.32, 0.62) : from.jewel       // tonight's moon in the middle
    readonly property real wheels: !from ? 0 : to ? mix(from.wheels, to.wheels, s(0.08, 0.90)) : from.wheels
    readonly property real marks: !from ? 0 : to ? part(from.marks, to.myMarks, 0.36, 0.52) : from.marks
    readonly property real letters: !from ? 0 : to && k > 0.45 ? to.letters : from.letters
    readonly property real lettersOn: !from ? 0 : to ? (to.letters === from.letters ? mix(from.lettersOn, to.letters > 0 ? 1 : 0, s(0, 0.4)) : k <= 0.45 ? mix(from.lettersOn, 0, s(0.05, 0.42)) : to.letters > 0 ? s(0.48, 0.80) : 0) : from.lettersOn
    readonly property real more:  !from ? 0 : to ? part(from.more, to.myMore, 0.42, 0.50) : from.more
    readonly property real hand:  !from ? 0 : !to || !to.held ? from.hand : from.handOn < 0.05 ? to.hand : turn(from.hand, to.hand, s(0.15, 0.85))
    readonly property real handOn: !from ? 0 : to ? (from.handOn > 0.05 && to.held ? mix(from.handOn, to.handOn, s(0.5, 1)) : part(from.handOn, to.handOn, 0.34, 0.5)) : from.handOn
    readonly property real nowOn: !from ? 0 : to ? part(from.nowOn, to.myNowOn, 0.36, 0.58) : from.nowOn
    readonly property real arcA:  !from ? 0 : !to || !to.held ? from.arcA : from.handOn < 0.05 ? to.myArcA : turn(from.arcA, to.myArcA, s(0.15, 0.85))
    readonly property real arcL:  !from ? 0 : !to || !to.held ? from.arcL : from.handOn < 0.05 ? to.myArcL : mix(from.arcL, to.myArcL, s(0.15, 0.85))
    readonly property real arcOn: !from ? 1 : mix(from.arcOn, to && to.held ? to.arcOn : 1, s(0, 0.5))
    readonly property real drawn: !from ? 1 : mix(from.drawn, 1, Math.min(1, k / 0.95))                    // half drawn when it was called on: the drawing goes on, not faster than the eye
    readonly property real beat:  !from ? 1 : mix(from.beat, 1, s(0.4, 1))                               // how far the balance swings
    readonly property real open:  !from ? 1 : mix(from.open, 1, s(0, 0.40))
    function look() { return { size: size, moon: moon, plate: plate, cover: cover, heart: heart, jewel: jewel, wheels: wheels, marks: marks, letters: letters, lettersOn: lettersOn, more: more, hand: hand, handOn: handOn, nowOn: nowOn, arcA: arcA, arcL: arcL, arcOn: arcOn, drawn: drawn, beat: beat, open: open } }

    // words on the glass stay between the plate in the middle (radius `inner`, 0: none) and the band. How much room there is at the
    // height y (from the clock's middle) for a line h high, and where its middle stands if it is w wide and would like to be at x
    function span(y, h, inner) {
        var far = Math.abs(y) + h / 2, near = Math.max(0, Math.abs(y) - h / 2), most = Math.sqrt(Math.max(0, 52900 - far * far))
        return [inner > near ? Math.sqrt(inner * inner - near * near) : -most, most]
    }
    function room(y, h, inner) { var a = span(y, h, inner); return Math.max(0, a[1] - a[0] - 16) }
    function keepIn(x, y, w, h, inner) {
        var a = span(y, h, inner), least = a[0] + 8 + w / 2, most = a[1] - 8 - w / 2
        return (x < 0 ? -1 : 1) * (least > most ? (least + most) / 2 : Math.max(least, Math.min(most, Math.abs(x))))
    }

    // the clock leans a little away from the pointer, in every menu alike. In a change the pointer passes from one window to the next: hold it
    property real leanX: 0
    property real leanY: 0
    Behavior on leanX { enabled: Motion.on; NumberAnimation { duration: 120 } }
    Behavior on leanY { enabled: Motion.on; NumberAnimation { duration: 120 } }
    function lean() { if (!CarouselManager.transitioning) { leanX = -ModalState.parX * 3; leanY = -ModalState.parY * 3 } }
    property Connections pointer: Connections { target: ModalState; function onParXChanged() { dial.lean() } function onParYChanged() { dial.lean() } }
    property Connections after: Connections { target: CarouselManager; function onTransitioningChanged() { dial.lean() } }
}
