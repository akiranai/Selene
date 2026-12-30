import ".."
import "../paint-logic.js" as Paint
import QtQuick
import Quickshell

// Vision on the painted lake: every set of colours is one whole night. Choosing one sends its light out from the moon over sky
// and water; its name stands under the moon, its five colours under that as a small constellation, the others lie on the water as
// small lights. Changing one: all sixteen colours as stars on both sides of the moon, the chosen one below with three rails.
// What is chosen, taken and saved is Vision.qml's business (`host`); this file only shows it.
Item {
    id: night
    required property var host
    readonly property bool ready: lake.ready
    readonly property real u: Math.min(height / 1080, width / 1560)            // one step of the drawing board
    function fs(px) { return Math.max(Theme.textXS, Math.round(Theme.cfs(px) * u)) }
    function ease(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x) }
    readonly property var pals: host.pals
    readonly property bool editing: host.view === 1
    readonly property real words: ease(host.leaving ? (host.prog - 0.70) / 0.30 : (host.prog - 0.50) / 0.45)      // they come when the light has passed them, and go first
    property real edit: editing ? 1 : 0
    Behavior on edit { enabled: Motion.on; NumberAnimation { duration: Motion.pace(620); easing.type: Easing.InOutSine } }

    // the night that is looked at
    readonly property var wanted: editing && host.draft ? Paint.paint(host.draft.tokens) : host.sel >= 0 && pals[host.sel] ? Paint.paint(pals[host.sel].tokens) : Painted.night
    readonly property var hues: Paint.named(wanted)
    readonly property bool day: Paint.isDay(hues)
    property color ink: Paint.legible(hues.tones[2], hues.sky[day ? 1 : 2], 4.5, day)
    property color warm: Paint.legible(hues.warm, hues.sky[day ? 1 : 2], 4.5, day)
    readonly property color alarm: Paint.legible("" + Theme.rose, hues.sky[0], 8, day)
    property color ground: hues.sky[0]         // the shade behind words: a bright one must not be there before the light
    Behavior on ground { enabled: Motion.on; ColorAnimation { duration: Motion.pace(1100); easing.type: Easing.InQuad } }
    Behavior on ink { enabled: Motion.on; ColorAnimation { duration: Motion.pace(500) } }
    Behavior on warm { enabled: Motion.on; ColorAnimation { duration: Motion.pace(500) } }
    onWantedChanged: if (host.prog <= 0.001) turn.be(wanted); else if (editing) turn.follow(wanted); else turn.to(wanted)
    function begin() { if (host.prog <= 0.001) turn.be(wanted) }

    property real time: 0
    Component.onCompleted: { time = Painted.lakeTime(); begin() }
    FrameAnimation { running: night.host.shown && Motion.on; onTriggered: night.time += Math.min(frameTime, 0.05) }

    LightTurn { id: turn }
    PaintedLake { id: lake; anchors.fill: parent; place: "vision"; weather: false; turn: turn; time: Motion.sceneTime(night.time); wall: Date.now(); arrived: night.host.prog }
    MouseArea { anchors.fill: parent; onClicked: night.editing ? night.host.focusKeys() : night.host.close() }
    WheelHandler {
        property double last: 0
        enabled: !night.editing; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(e) { var n = Date.now(), d = e.angleDelta.y || e.angleDelta.x; if (!d || n - last < 170) return; last = n; night.host.step(d < 0 ? 1 : -1) }
    }

    // ── one colour as a star ──
    component Star: ShaderEffect {
        id: star
        property color colour: "white"
        property color light: night.ink
        property real on: 0
        property real seed: 0
        property real body: 15                 // width of the colour itself, in steps
        property real disc: 0.24
        property real time: night.time
        property real size: width
        width: body / disc * night.u; height: width
        fragmentShader: Quickshell.shellPath("shaders/vision-star.frag.qsb")
    }
    component Thread: Rectangle {              // a line of a constellation; `drawn` 0..1 of its way
        property point from
        property point to
        property real drawn: 1
        x: from.x; y: from.y - height / 2; height: Math.max(1, 1.2 * night.u); width: Math.hypot(to.x - from.x, to.y - from.y) * Math.max(0, Math.min(1, drawn))
        transformOrigin: Item.Left; rotation: Math.atan2(to.y - from.y, to.x - from.x) * 180 / Math.PI
        color: Qt.alpha(night.ink, 0.30); antialiasing: true; visible: width > 0.5
    }

    component Turned: QtObject {               // the words of one place change: the old ones go first, then the new ones come
        id: turned
        property int want: 0
        property int now: 0
        property bool seen: true
        property real lit: 1
        onWantChanged: if (Motion.on && seen) swap.restart(); else { swap.stop(); now = want; lit = 1 }
        property SequentialAnimation swap: SequentialAnimation {
            NumberAnimation { target: turned; property: "lit"; to: 0; duration: 90; easing.type: Easing.InOutSine }
            ScriptAction { script: turned.now = turned.want }
            NumberAnimation { target: turned; property: "lit"; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    // ── the name of the night and its five colours; the first plate stands for the colours in use when they are in no palette ──
    property int kept: -2                      // this palette has the very name that is in the name field: it stays where it is when the field comes and goes
    Repeater {
        model: night.pals.length + 1
        Item {
            id: plate
            required property int index
            readonly property int k: index - 1
            readonly property var p: k < 0 ? { name: Config.t("vision.now"), accent: "" + Config.accent, tokens: Config.paletteTokens } : night.pals[k] || null
            readonly property bool here: k === night.host.sel && !night.editing && !night.host.parting && night.words > 0.02
            // the old name goes first, then the new one comes; those one only runs past never show
            property real lit: 0
            property real drawn: 0
            onHereChanged: turn()
            Component.onCompleted: turn()
            function turn() {
                comes.stop(); goes.stop()
                if (here) night.kept = night.edit > 0 && p && nameField.text === p.name ? k : -2
                else if (night.kept === k && !night.editing) { night.kept = -2; lit = 1 }
                if (!Motion.on) lit = drawn = here ? 1 : 0; else if (here) { if (lit < 0.01) drawn = 0; comes.start() } else goes.start()
            }
            NumberAnimation { id: goes; target: plate; property: "lit"; to: 0; duration: Motion.pace(240); easing.type: Easing.InOutSine }
            ParallelAnimation {
                id: comes
                SequentialAnimation { PauseAnimation { duration: Motion.pace(250) } NumberAnimation { target: plate; property: "lit"; to: 1; duration: Motion.pace(560); easing.type: Easing.InOutSine } }
                SequentialAnimation { PauseAnimation { duration: Motion.pace(420) } NumberAnimation { target: plate; property: "drawn"; to: 1; duration: Motion.pace(1000); easing.type: Easing.InOutSine } }
            }
            visible: lit > 0.004 || night.kept === k; opacity: night.words
            x: night.width / 2; y: night.height * 0.515 + (here && night.kept !== k ? (1 - lit) * 10 * night.u : 0)
            Turned { id: saying; seen: plate.lit > 0.004; want: !plate.here ? now : plate.k >= 0 && night.host.delArm === plate.k ? 2 : plate.k >= 0 && plate.k === night.host.inUse ? 1 : 0 }
            Text {
                visible: text !== ""; opacity: plate.lit * saying.lit; textFormat: Text.PlainText; x: -width / 2; y: -height - 2 * night.u
                text: saying.now ? Config.t(saying.now === 2 ? "vision.sure" : "vision.active") : ""
                color: saying.now === 2 ? night.alarm : night.warm; font.family: Theme.fontSans; font.pixelSize: night.fs(saying.now === 2 ? 13.5 : 12); font.letterSpacing: 1
                SoftShade { visible: saying.now === 2; ground: night.ground; strength: 0.85; spread: 12 }
            }
            Text { id: called; opacity: night.kept !== plate.k ? plate.lit : night.editing && night.edit === 1 ? 0 : 1; textFormat: Text.PlainText; width: Math.min(implicitWidth, night.width * 0.8); x: -width / 2; elide: Text.ElideRight
                text: plate.p ? plate.p.name : ""; color: night.ink; font.family: Theme.fontSerif; font.pixelSize: night.fs(44); font.weight: Font.Normal }
            Item {
                id: five
                opacity: plate.lit
                readonly property var at: [[0.06, 0.62], [0.28, 0.24], [0.50, 0.66], [0.72, 0.30], [0.94, 0.58]]
                readonly property var colours: Paint.swatches(plate.p)
                function spot(i) { return Qt.point(at[i][0] * width, at[i][1] * height) }
                width: 330 * night.u; height: 60 * night.u; x: -width / 2; y: called.height + 6 * night.u
                Repeater { model: 4; Thread { required property int index; from: five.spot(index); to: five.spot(index + 1); drawn: plate.drawn * 4 - index } }
                Repeater { model: 5
                    Star { required property int index; readonly property real there: night.ease(plate.drawn * 4 - index + 0.8)
                        x: five.spot(index).x - width / 2; y: five.spot(index).y - height / 2; opacity: there; scale: 0.4 + 0.6 * there; colour: five.colours[index]; seed: index; on: 0.35 + night.host.flare * 1.6 } }
            }
        }
    }

    // ── all of them as small lights on the water, and an empty ring for a new one ──
    Item {
        id: row
        readonly property int n: night.pals.length + 1
        readonly property real gap: Math.min(116 * night.u, night.width * 0.86 / n)
        x: night.width / 2 - gap * (n - 1) / 2; y: night.height * 0.835 + 14 * night.u * night.edit
        opacity: night.words * night.ease(1 - night.edit * 2.2) * (1 - night.host.stir); visible: opacity > 0.01; enabled: !night.editing && !night.host.parting
        property int aim: -1
        Timer { id: rest; interval: 170; onTriggered: if (row.aim >= 0) { night.host.delArm = -1; night.host.sel = row.aim } }      // a mouse on its way over the lights must not send out one night after the other
        Repeater {
            model: row.n
            Item {
                id: bead
                required property int index
                readonly property bool plus: index === row.n - 1
                readonly property bool mine: !plus && index === night.host.sel
                readonly property var its: plus || !night.pals[index] ? night.hues : Paint.named(Paint.paint(night.pals[index].tokens))
                property real lit: mine ? 1 : over.containsMouse ? 0.45 : 0
                Behavior on lit { enabled: Motion.on; NumberAnimation { duration: Motion.pace(500); easing.type: Easing.InOutSine } }
                x: index * row.gap; y: Math.sin(night.time * 0.8 + index * 1.3) * 2.2 * night.u
                ShaderEffect {
                    width: 150 * night.u; height: 2 * width; x: -width / 2; y: -height / 4; fragmentShader: Quickshell.shellPath("shaders/vision-light.frag.qsb")
                    property real on: bead.lit + (bead.mine ? night.host.flare : 0)
                    property real time: night.time
                    property real seed: bead.index
                    property real empty: bead.plus ? 1 : 0
                    property color mid: bead.its.tones[1]
                    property color light: bead.its.tones[2]
                }
                Rectangle { opacity: !bead.plus && bead.index === night.host.inUse ? 1 : 0; visible: opacity > 0.01; Behavior on opacity { enabled: Motion.on && !night.host.parting; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.InOutSine } }
                    width: 62 * night.u; height: width; x: -width / 2; y: x; radius: width / 2; color: "transparent"; border.color: Qt.alpha(bead.its.warm, 0.62); border.width: Math.max(1, 1.2 * night.u) }
                Text { visible: bead.plus; anchors.centerIn: parent; text: "+"; textFormat: Text.PlainText; font.family: Theme.fontSans; font.pixelSize: night.fs(15); color: night.ink; opacity: 0.75 + 0.25 * bead.lit }
                MouseArea {
                    id: over
                    width: row.gap; height: 120 * night.u; x: -width / 2; y: -height / 2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    function near(x, y) { if (bead.plus || !night.host.pointer.moved(this, x, y) || row.aim === bead.index) return; row.aim = bead.index; rest.restart() }
                    onEntered: near(mouseX, mouseY)
                    onPositionChanged: function(e) { near(e.x, e.y) }
                    onExited: if (row.aim === bead.index) { row.aim = -1; rest.stop() }
                    onClicked: { rest.stop(); if (bead.plus) return night.host.startNew(); night.host.sel = bead.index; night.host.take() }
                }
            }
        }
    }

    // ── changing the colours: sixteen stars on both sides of the moon ──
    readonly property var places: [["void", -650, 170], ["midnight", -520, 118], ["indigo", -385, 168], ["nebula", -258, 112], ["astral", -300, 290], ["crystal", -432, 338], ["cyan", -565, 292], ["magenta", -690, 348],
                                   ["accent", 258, 112], ["gold", 385, 168], ["deepgold", 520, 118], ["moonstone", 650, 170], ["starlight", 690, 348], ["teal", 565, 292], ["aurora", 432, 338], ["rose", 300, 290]]
    readonly property var order: ["void", "midnight", "indigo", "nebula", "accent", "gold", "deepgold", "moonstone", "magenta", "cyan", "crystal", "astral", "rose", "aurora", "teal", "starlight"]      // as one reads
    readonly property real named: ease(edit * 2.4 - 1.4)      // the name under the moon goes first
    function place(i) { return Qt.point(width / 2 + places[i][1] * u, places[i][2] * height / 1080) }
    property int rail: 0
    Item {
        id: chart
        anchors.fill: parent; visible: night.edit > 0.01; enabled: night.editing; opacity: night.words
        Repeater { model: 14
            Thread { required property int index; readonly property int i: index + (index > 6 ? 1 : 0); from: night.place(i); to: night.place(i + 1); drawn: night.edit * 9.5 - (index % 7) - 1 } }
        Repeater {
            model: night.places
            Item {
                id: one
                required property int index
                required property var modelData
                readonly property string k: modelData[0]
                readonly property bool mine: night.host.editToken === k
                readonly property bool above: k === "nebula" || k === "moonstone"      // a line of the constellation goes down from these
                readonly property real there: night.ease(night.edit * 9.5 - (index % 8))
                property real lit: mine ? 1 : hand.containsMouse ? 0.4 : 0
                Behavior on lit { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
                x: night.place(index).x; y: night.place(index).y + (1 - there) * 8 * night.u; opacity: there
                Star { anchors.centerIn: parent; body: 27; disc: 0.30; colour: night.host.draftColor(one.k); on: one.lit; seed: one.index }
                Text { textFormat: Text.PlainText; x: -width / 2; y: one.above ? -24 * night.u - height : 24 * night.u; text: Config.t("vision.name." + one.k); color: one.mine ? night.warm : night.ink; opacity: one.mine ? 1 : 0.82
                    font.family: Theme.fontSans; font.pixelSize: night.fs(11.5); SoftShade { strength: 0.5; ground: night.ground } }
                MouseArea { id: hand; width: 110 * night.u; height: 84 * night.u; x: -width / 2; y: -34 * night.u; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { night.host.editToken = one.k; night.host.syncHsv(); night.host.focusKeys() } }
            }
        }
        // the name, where it always stands
        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; y: night.height * 0.515 - height - 2 * night.u; text: Config.t(nameField.text === "" ? "vision.nameHint" : "vision.nameLabel"); opacity: night.named
            color: night.warm; font.family: Theme.fontSans; font.pixelSize: night.fs(12); font.letterSpacing: 1 }
        TextInput {
            id: nameField
            anchors.horizontalCenter: parent.horizontalCenter; y: night.height * 0.515; width: Math.min(night.width * 0.8, Math.max(640 * night.u, contentWidth + 40 * night.u))
            opacity: night.kept > -2 && (night.edit < 1 || !night.editing) ? 0 : night.named
            horizontalAlignment: TextInput.AlignHCenter; clip: true; maximumLength: 40; selectByMouse: true
            color: night.ink; font.family: Theme.fontSerif; font.pixelSize: night.fs(44); font.weight: Font.Normal; selectionColor: Qt.alpha(night.warm, 0.35)
            onTextChanged: if (night.host.draft) night.host.draft.name = text
            Keys.onPressed: function(e) { if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Escape, Qt.Key_Tab, Qt.Key_Down].indexOf(e.key) >= 0) { night.host.focusKeys(); e.accepted = true } }
            cursorDelegate: Item {
                width: 2; visible: nameField.activeFocus
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(1.5, 2 * night.u); height: parent.height * 0.62; radius: width / 2; color: night.warm
                    SequentialAnimation on opacity { running: nameField.activeFocus && Motion.on; loops: Animation.Infinite; NumberAnimation { to: 0.25; duration: 620; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 620; easing.type: Easing.InOutSine } } }
            }
        }
        Rectangle { anchors { horizontalCenter: parent.horizontalCenter; top: nameField.bottom } height: Math.max(1, 1.2 * night.u); width: (nameField.activeFocus ? 420 : 220) * night.u * night.edit; opacity: nameField.activeFocus ? 0.8 : 0.35
            Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(night.warm, 0) } GradientStop { position: 0.5; color: night.warm } GradientStop { position: 1; color: Qt.alpha(night.warm, 0) } } }

        // the colour that is being changed
        Item {
            id: bench
            width: 660 * night.u; height: lines.height; x: (parent.width - width) / 2; y: night.height * 0.632 + (1 - night.edit) * 26 * night.u; opacity: night.ease(night.edit * 1.6 - 0.6)
            SoftShade { strength: 0.72; blur: 70 * night.u; spread: 24 * night.u; ground: night.ground }
            Column {
                id: lines
                width: parent.width; spacing: 10 * night.u
                Item {
                    width: parent.width; height: Math.max(66 * night.u, told.height)
                    Star { id: big; body: 46; disc: 0.42; x: -10 * night.u; anchors.verticalCenter: parent.verticalCenter; colour: night.host.draftColor(night.host.editToken); on: 0.6; seed: 3 }
                    Column {
                        id: told
                        anchors { left: big.right; leftMargin: 8 * night.u; right: hexBox.left; rightMargin: 14 * night.u; verticalCenter: parent.verticalCenter }
                        Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: Config.t("vision.name." + night.host.editToken); color: night.ink; font.family: Theme.fontSerif; font.pixelSize: night.fs(19) }
                        Text { textFormat: Text.PlainText; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: Config.t("vision.use." + night.host.editToken); color: night.ink; opacity: 0.78; font.family: Theme.fontSans; font.pixelSize: night.fs(12) }
                    }
                    Rectangle {
                        id: hexBox
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: Math.max(128 * night.u, hexField.contentWidth + 26); height: Math.max(36 * night.u, hexField.height + 8); radius: 8 * night.u
                        color: Qt.alpha(night.ground, 0.7); border.color: hexField.activeFocus ? night.warm : Qt.alpha(night.ink, 0.35); border.width: 1
                        TextInput {
                            id: hexField
                            anchors.centerIn: parent; width: parent.width - 20; horizontalAlignment: TextInput.AlignHCenter; maximumLength: 7; selectByMouse: true
                            text: night.host.draftColor(night.host.editToken)
                            color: night.host.hexValid(text) ? night.ink : night.alarm; font.family: Theme.fontMono; font.pixelSize: night.fs(13); selectionColor: Qt.alpha(night.warm, 0.35)
                            onTextEdited: if (night.host.hexValid(text)) { night.host.setDraftColor(night.host.editToken, text.toLowerCase()); night.host.syncHsv() }
                            // half a code is dropped, however one leaves; bound again, else the box stayed at this colour for all others
                            onActiveFocusChanged: if (!activeFocus) text = Qt.binding(function() { return night.host.draftColor(night.host.editToken) })
                            Keys.onPressed: function(e) { if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Escape, Qt.Key_Tab].indexOf(e.key) < 0) return; night.host.focusKeys(); e.accepted = true }
                        }
                    }
                }
                Rail { n: 0; label: Config.t("vision.hue"); value: night.host.eh; said: Math.round(value * 360) + "°"; stops: [0, 1, 2, 3, 4, 5, 6].map(function(i) { return Qt.hsva(i / 6, Math.max(0.45, night.host.es), Math.max(0.7, night.host.ev), 1) }) }
                Rail { n: 1; label: Config.t("vision.sat"); value: night.host.es; said: Math.round(value * 100) + " %"; stops: [0, 1, 2, 3, 4, 5, 6].map(function(i) { return Qt.hsva(night.host.eh, i / 6, Math.max(0.6, night.host.ev), 1) }) }
                Rail { n: 2; label: Config.t("vision.val"); value: night.host.ev; said: Math.round(value * 100) + " %"; stops: [0, 1, 2, 3, 4, 5, 6].map(function(i) { return Qt.hsva(night.host.eh, night.host.es, i / 6, 1) }) }
                Item { width: 1; height: 4 * night.u }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 14 * night.u
                    SelButton { size: Math.max(22, 28 * night.u); pad: 18; on: true; label: Config.t("vision.save"); onAct: night.host.commitDraft() }
                    SelButton { size: Math.max(22, 28 * night.u); pad: 18; label: Config.t("vision.cancel"); onAct: night.host.cancelDraft() }
                }
            }
        }
    }
    // a rail of light: it shows what each place on it would give
    component Rail: Item {
        id: rl
        property int n: 0
        property string label: ""
        property string said: ""
        property real value: 0
        property var stops: []
        readonly property bool mine: night.rail === n
        width: parent.width; height: Math.max(34 * night.u, words_.height)
        function set(v) { v = Math.max(0, Math.min(1, v)); night.rail = n; if (n === 0) night.host.eh = v; else if (n === 1) night.host.es = v; else night.host.ev = v; night.host.setHsv() }
        Text { id: words_; textFormat: Text.PlainText; width: track.x - 10 * night.u; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: rl.label; color: rl.mine ? night.warm : night.ink; opacity: rl.mine ? 1 : 0.8; font.family: Theme.fontSans; font.pixelSize: night.fs(12.5) }
        Text { textFormat: Text.PlainText; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: rl.said; color: night.ink; font { family: Theme.fontMono; pixelSize: night.fs(12.5); features: ({ "tnum": 1 }) } }
        Item {
            id: track
            x: Math.max(126 * night.u, 74); width: parent.width - x - Math.max(76 * night.u, 50); height: parent.height
            Rectangle {
                id: line
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } height: 7 * night.u; radius: height / 2; border.color: Qt.alpha(night.ink, 0.25); border.width: 1
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: rl.stops[0] } GradientStop { position: 1 / 6; color: rl.stops[1] } GradientStop { position: 2 / 6; color: rl.stops[2] } GradientStop { position: 3 / 6; color: rl.stops[3] }
                    GradientStop { position: 4 / 6; color: rl.stops[4] } GradientStop { position: 5 / 6; color: rl.stops[5] } GradientStop { position: 1; color: rl.stops[6] } }
            }
            Star { body: 19; disc: 0.30; x: track.width * Math.max(0, Math.min(1, rl.value)) - width / 2; anchors.verticalCenter: parent.verticalCenter; colour: night.host.draftColor(night.host.editToken); on: rl.mine || drag.containsMouse || drag.pressed ? 1 : 0; seed: rl.n }
            MouseArea {
                id: drag
                anchors { fill: parent; leftMargin: -14 * night.u; rightMargin: -14 * night.u } hoverEnabled: true; preventStealing: true; cursorShape: Qt.PointingHandCursor
                function at(x) { rl.set((x + anchors.leftMargin) / Math.max(1, track.width)) }
                onPressed: function(e) { night.host.focusKeys(); at(e.x) }
                onPositionChanged: function(e) { if (pressed) at(e.x) }
                property int rolled: 0      // a wheel sends 120 for each notch, two fingers on a touchpad many small ones
                onWheel: function(e) { rolled += e.angleDelta.y; var n = Math.trunc(rolled / 60); rolled -= n * 60; if (n) rl.set(rl.value + n / 100) }
            }
        }
    }

    // ── what the keys do; every word can be clicked too ──
    Turned { id: deal; seen: night.words > 0; want: night.editing ? 2 : night.host.sel < 0 ? 0 : 1 }
    readonly property var deeds: deal.now === 2
        ? [{ t: "colour" }, { t: "slider" }, { t: "change" }, { t: "save", go: function() { host.commitDraft() } }, { t: "cancel", go: function() { host.cancelDraft() } }]
        : [{ t: "choose" }].concat(deal.now === 0 ? [] : [{ t: "take", go: function() { host.take() } }, { t: "edit", go: function() { host.startEdit(pals[host.sel]) } }, { t: "delete", go: function() { host.askDelete() } }],
                                   [{ t: "new", go: function() { host.startNew() } }, { t: "close", go: function() { host.close() } }])
    Item {
        id: hints
        width: said.width; height: said.height; anchors.horizontalCenter: parent.horizontalCenter; y: night.height * 0.955 - height / 2; opacity: night.words * deal.lit
        SoftShade { strength: 0.66; ground: night.ground; blur: 40; spread: 10 }
        Row {
            id: said
            Repeater {
                model: night.deeds
                Row {
                    id: deed
                    required property int index
                    required property var modelData
                    Text { textFormat: Text.PlainText; visible: deed.index > 0; text: "   ·   "; color: night.ink; opacity: 0.6; font.family: Theme.fontSans; font.pixelSize: night.fs(11.5) }
                    Text {
                        textFormat: Text.PlainText; text: Config.t("vision.do." + deed.modelData.t); font.family: Theme.fontSans; font.pixelSize: night.fs(11.5)
                        color: deed.modelData.t === "delete" && night.host.delArm >= 0 ? night.alarm : hand2.containsMouse && deed.modelData.go ? night.warm : night.ink; opacity: hand2.containsMouse ? 1 : 0.86
                        MouseArea { id: hand2; anchors { fill: parent; margins: -7 } hoverEnabled: true; cursorShape: deed.modelData.go ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (deed.modelData.go) deed.modelData.go() }
                    }
                }
            }
        }
    }

    Connections { target: night.host; function onDraftOpened(fresh) { nameField.text = night.host.draft.name; night.kept = !fresh && night.pals[night.host.sel] && night.pals[night.host.sel].name === nameField.text ? night.host.sel : -2; if (fresh) nameField.forceActiveFocus() } }
    // keys while the colours are changed; true: that one was meant
    function key(e) {
        var i = order.indexOf(host.editToken), big = e.modifiers & Qt.ShiftModifier ? 5 : 1
        if (e.key === Qt.Key_Right || e.key === Qt.Key_Left) { host.editToken = order[(i + (e.key === Qt.Key_Right ? 1 : order.length - 1)) % order.length]; host.syncHsv(); return true }
        if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) { rail = Math.max(0, Math.min(2, rail + (e.key === Qt.Key_Down ? 1 : -1))); return true }
        var d = [Qt.Key_Plus, Qt.Key_Equal].indexOf(e.key) >= 0 || e.text === "+" ? 1 : [Qt.Key_Minus, Qt.Key_Underscore].indexOf(e.key) >= 0 || e.text === "-" ? -1 : 0
        if (!d) return false
        var step = d * big * (rail === 0 ? 1 / 180 : 0.01)
        if (rail === 0) host.eh = (host.eh + step + 1) % 1; else if (rail === 1) host.es = Math.max(0, Math.min(1, host.es + step)); else host.ev = Math.max(0, Math.min(1, host.ev + step))
        host.setHsv(); return true
    }
}
