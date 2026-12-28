import "."
import ".."
import Quickshell
import QtQuick

// The clock behind a painted disc (shaders/dial-face.frag): enamel band with the twelve faces of the moon, meshing wheels
// in front of a night sky, a hand that points at the choice and drives the wheels, a gold one for the time now, an arc of light
// between them, two lamps for dawn and dusk. The wheels are pictures of their relief: scripts/build-clockwork.py.
Item {
    id: face
    property string menu: ""                 // whose clock it is; while menus change every open one shows the same (Dial)
    property real discSize: 520
    property real zoom: 1                    // the menu's size
    property real dpr: 1                     // screen pixels for one of the shell's
    property real open: 1                    // 0 closed .. 1 settled
    property bool running: true
    property real choice: -1                 // degrees from the top, clockwise; < 0: no hand
    property bool clockHand: true
    property real wheels: 1
    property real hub: 46                    // the hole in the middle, 0: only glass there
    property real plate: 0                   // a quiet plate for words, 0 none: then a small star points instead of the hands
    property bool marks: true                // the twelve moons
    property bool jewel: false               // tonight's moon in the middle (DiscCrown draws it)
    property bool four: false                // lamps for sun, dawn and dusk too, not only the moon's
    property real moon: 0.8                  // how large its little moon is drawn (Dial)
    property int letters: 0                  // so many words stand evenly round the band
    property real lettersUp: 1               // 0 while others take their place: the band closes over them
    property real side: 730
    property real shrink: 1                  // how much smaller than that it is drawn just now, while it opens
    anchors.centerIn: parent
    readonly property real size: Dial.on ? Dial.size / zoom : discSize
    readonly property real home: CarouselManager.indexOf(menu) * 40        // its hour on the clock, degrees
    readonly property real lamp: Dial.on ? CarouselManager.lamp : home
    readonly property bool holds: Dial.draws(menu)                         // the little moon and the line round it are drawn here
    width: side * size / 520; height: width

    // the hand always takes the shorter way round
    property real hand: 0
    property bool held: false
    onChoiceChanged: point()
    Component.onCompleted: { point(); Dial.faces[menu] = face }
    function point() {
        if (choice < 0) { held = false; return }
        var d = ((choice - hand) % 360 + 540) % 360 - 180
        if (!held) { _goal = choice; light.stop(); arcOn = 1; _tail = start(); glide.enabled = false; hand = choice; glide.enabled = Qt.binding(function() { return Motion.on }) }
        else { _goal = hand + d; shine(); hand += d }
        held = true
    }
    Behavior on hand { id: glide; enabled: Motion.on; NumberAnimation { duration: Motion.pace(400); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
    property real handOn: held && shown > 0.75 && (Motion.clockStory !== 2 || intro > 0.74) ? 1 : 0
    Behavior on handOn { enabled: Motion.on; NumberAnimation { duration: Motion.pace(320); easing.type: Easing.InOutSine } }

    // the light runs clockwise from the time (or the menu's own hour) to the choice: its end goes with the hand. When the hand passes the
    // start the light goes out and comes again from there
    readonly property real _from: !four && (plate > 0 || !clockHand) ? home : (hour % 12) * 30
    property real _goal: 0                   // where the hand is turning to
    property real _tail: 0                   // where the light starts, counted on like the hand
    property real arcOn: 1
    property bool dimming: false
    function start() { var w = (((_goal - _from) % 360) + 360) % 360; return _goal - (w < 8 ? w + 360 : w) }
    function shine() {
        var t = start(), step = Math.abs(t - _tail)
        if (step < 5 || !Motion.on || handOn < 0.05) { if (!dimming) _tail = t } else if (!dimming) light.restart()
    }
    on_FromChanged: if (held) shine()
    SequentialAnimation { id: light
        ScriptAction { script: face.dimming = true }
        NumberAnimation { target: face; property: "arcOn"; to: 0; duration: 130; easing.type: Easing.InOutSine }
        ScriptAction { script: { face.dimming = false; face._tail = face.start() } }
        NumberAnimation { target: face; property: "arcOn"; to: 1; duration: Motion.pace(300); easing.type: Easing.InOutSine }
        onStopped: face.dimming = false
    }

    readonly property real time: Motion.clockTime
    // a new choice winds the clockwork on, in whichever menu it is made
    property real _was: 0
    onHandChanged: { if (held && glide.enabled && running) Motion.clockWind += (hand - _was) * Math.PI / 180 * 0.30; _was = hand }

    // how it opens (Motion.clockStory); closing and arriving by a swap know no story
    property real intro: 1
    property real _last: 0
    property bool falling: false
    onOpenChanged: { if (open < _last) falling = true; else if (open > _last) { if (_last < 0.02) { falling = false; mend.stop(); if (Motion.clockStory > 0 && !CarouselManager.transitioning) tale.restart(); else intro = 1 } } if (falling) { if (open < _last) { tale.stop(); mend.stop() } else if (intro < 1 && !mend.running) mend.start() } _last = open }
    NumberAnimation { id: mend; target: face; property: "intro"; to: 1; duration: Math.round(Motion.clockStoryDur * 0.6) }      // called back half drawn: the drawing goes on
    NumberAnimation { id: tale; target: face; property: "intro"; from: 0; to: 1; duration: Motion.clockStoryDur }
    // while one menu changes into the next the clock stays as it is, also the one that leaves: no closing turn, the line round the little moon walks with it
    readonly property real shown: open <= 0 ? 0 : CarouselManager.styled || !falling && Motion.clockStory > 0 ? 1 : open
    readonly property real openNow: Dial.on ? Math.min(Dial.open, falling && !CarouselManager.styled ? open : 1) : shown

    // its own look, in numbers that can be mixed with another menu's
    readonly property bool drawing: Motion.clockStory === 2
    readonly property real mySize: discSize * zoom
    readonly property real myPlate: plate > 0 ? plate : 46
    readonly property real myCover: plate > 0 ? 1 : 0
    readonly property real myHeart: plate > 0 || hub <= 0 ? 0 : 1
    readonly property real myMarks: marks ? 1 : 0
    readonly property real myJewel: jewel ? 1 : 0
    readonly property real myMore: four ? 1 : 0
    readonly property real myNowOn: clockHand ? Math.max(0, Math.min(1, (shown - 0.7) / 0.3, drawing ? (intro - 0.74) * 6 : 1)) : 0
    readonly property real myArcL: Math.max(0, Math.min(360, hand - _tail)) * Math.max(0, Math.min(1, (intro - 0.3) / 0.45))
    readonly property real myArcA: _tail
    readonly property real myBeat: Math.max(0, Math.min(1, (intro - 0.7) / 0.3))
    function look() { return Dial.on ? Dial.look() : { size: mySize * shrink, moon: moon, plate: myPlate, cover: myCover, heart: myHeart, jewel: myJewel, wheels: wheels, marks: myMarks, letters: letters, lettersOn: letters > 0 ? lettersUp : 0, more: myMore, hand: hand, handOn: handOn, nowOn: myNowOn, arcA: myArcA, arcL: myArcL, arcOn: arcOn, drawn: drawing ? intro : 1, beat: myBeat, open: shown } }
    property date now: new Date()
    Timer { interval: 20000; repeat: true; triggeredOnStart: true; running: face.running && face.visible; onTriggered: face.now = new Date() }
    readonly property real hour: now.getHours() + now.getMinutes() / 60
    function lit(at) { return Math.max(0, 1 - Math.abs(hour - at) / 2.6) }

    // a click beside a seat is a near miss, not a wish to leave: only the lake round the clock closes a menu
    MouseArea {
        anchors.centerIn: parent; width: 540 * face.discSize / 520; height: width; enabled: face.running && face.open > 0.5
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        containmentMask: QtObject { function contains(p: point): bool { var r = 270 * face.discSize / 520, x = p.x - r, y = p.y - r; return x * x + y * y < r * r } }
    }

    component Map: Image { visible: false; smooth: true; mipmap: true; asynchronous: true }
    Map { id: mRelief; source: "file://" + Quickshell.shellPath("assets/painted/clock-relief.png") }
    Map { id: mParts; source: "file://" + Quickshell.shellPath("assets/painted/clock-parts.png") }
    Map { id: mShade; source: "file://" + Quickshell.shellPath("assets/painted/clock-shadow.png") }
    Map { id: mHands; source: "file://" + Quickshell.shellPath("assets/painted/clock-hands.png") }

    ShaderEffect {
        property var relief: mRelief
        property var parts: mParts
        property var shade: mShade
        property var hands: mHands
        property real swing: (Dial.on ? Dial.beat : face.myBeat) * 1.15 * Math.sin(face.time * 2 * Math.PI / 2.6)
        property real arcL: (Dial.on ? Dial.arcL : face.myArcL) * Math.PI / 180
        property real arcA: (Dial.on ? Dial.arcA : face.myArcA) * Math.PI / 180
        property real arcOn: Dial.on ? Dial.arcOn : face.arcOn
        property real drawn: Dial.on ? Dial.drawn : face.drawing ? face.intro : 1
        property real letters: Dial.on ? Dial.letters : face.letters
        property real lettersOn: Dial.on ? Dial.lettersOn : face.letters > 0 ? face.lettersUp : 0
        property color warm: Qt.hsla(0.045, 0.85, 0.72, 1)
        anchors.fill: parent
        fragmentShader: Quickshell.shellPath("shaders/dial-face.frag.qsb")
        property real side: face.side
        property real px: 520 / face.size / Math.max(0.2, face.zoom * face.dpr)
        property real open: face.openNow
        property real spin: Math.pow(1 - face.openNow, 2.2) * 2.1
        property real turn: Motion.clockTurn + Motion.clockWind + CarouselManager.wind
        property real time: face.time
        property real handA: (Dial.on ? Dial.hand : face.hand) * Math.PI / 180
        property real handOn: Dial.on ? Dial.handOn : face.handOn
        property real nowA: (face.hour % 12) / 12 * 2 * Math.PI
        property real nowOn: Dial.on ? Dial.nowOn : face.myNowOn
        property real dawn: face.lit(7)
        property real dusk: face.lit(19)
        property real wheels: Dial.on ? Dial.wheels : face.wheels
        property real hub: 46
        property real heart: Dial.on ? Dial.heart : face.myHeart
        property real plate: Dial.on ? Dial.plate : face.myPlate
        property real cover: Dial.on ? Dial.cover : face.myCover
        property real marks: Dial.on ? Dial.marks : face.myMarks
        property real more: Dial.on ? Dial.more : face.myMore
        property real lampA: face.lamp * Math.PI / 180
        property real outer: face.holds ? 1 : 0
        property real shine: (Dial.on ? Dial.jewel : face.myJewel) * (0.5 - 0.5 * Math.cos(Painted.moon * 2 * Math.PI)) * Math.max(0, Math.min(1, (face.intro - 0.5) / 0.45))
        property point shineTo: Qt.point(0.955 * Math.sin(Painted.moon * 2 * Math.PI), -0.295 * Math.sin(Painted.moon * 2 * Math.PI))
        property color ink: Painted.ink
        property color gold: Theme.gold
        property color enamel: Painted.tones[1]
        property color glass: Painted.sky[0]
        property color low: Painted.sky[3]
        property color high: Painted.sky[4]
    }
}
