import "."
import ".."
import "../notif-logic.js" as Logic
import QtQuick
import QtQuick.Effects

// One notification on the screen: a small window of the shell (Sheet). In the seat its sender; the light round the seat is the time it
// still stays, and stands still while the mouse is on the card. One that waits to be read keeps its whole light and breathes in its own
// colour. NotificationLayer holds what is said (`note`) and where the cards stand.
Item {
    id: card
    required property string key
    required property bool going                // it leaves
    required property bool held                 // it waits until the menu above it has gone
    required property var home
    readonly property var blank: ({ id: -1, cat: "info", app: "", title: "", body: "", picture: "", desk: "", icon: "", chips: [], reply: false, hint: "", done: -1, time: 1, at: 0, count: 1 })
    readonly property var note: home.byKey[key] || blank
    property var d: blank                       // what stands on it: a newer message comes in with a small turn
    readonly property color hue: Theme.hue(JournalState.hues[d.cat] || "aurora")
    readonly property bool waits: d.time === 0 && d.id >= 0
    readonly property bool replying: home.replyTo === key && !going

    // ── coming, going, making room ──
    property bool thrown: false                 // the hand has pushed it out
    property real slide: 0                      // its own way to the right
    readonly property real here: thrown ? 1 - slide / 420 : sheet.p
    readonly property bool gap: (going || held) && here < 0.5      // the others may close up
    property real want: 0                       // its place in the row
    property bool snap: true                    // not on the screen yet: straight there
    function put(to) { want = to; if (here <= 0 || !Motion.on) { snap = true; y = to; snap = false } else y = to }
    onGapChanged: home.arrange()
    onHeightChanged: home.arrange()
    onHereChanged: if (here <= 0 && (going || held)) home.away(key)
    onGoingChanged: if (going && here <= 0) home.away(key)
    width: 350; height: Math.max(84, lines.implicitHeight + 28)
    z: going || held ? -1 : 0
    Behavior on y { enabled: Motion.on && !card.snap; SmoothedAnimation { duration: Motion.pace(260); velocity: -1 } }
    function throwOut(speed) { thrown = true; home.send(key, false); out.duration = Math.max(110, Math.min(300, (420 - slide) / Math.max(0.9, speed))); out.start() }
    NumberAnimation { id: out; target: card; property: "slide"; to: 420; easing.type: Easing.OutSine }
    NumberAnimation { id: back; target: card; property: "slide"; to: 0; duration: Motion.pace(220); easing.type: Easing.OutCubic }

    // ── its time ──
    property real rest: 1
    property bool minded: false                 // the mouse is on it by intention: one that only lies there stops nothing
    Connections {
        target: card.home
        enabled: !card.waits && !card.minded && !card.replying && !card.going && !card.held
        function onTick(ms) { card.rest -= ms / card.d.time; if (card.rest <= 0) card.home.send(card.key, true) }
    }
    HoverHandler { id: hover; onHoveredChanged: if (!hovered) card.minded = false; onPointChanged: if (hovered && card.home.hand.moved(card, point.position.x, point.position.y)) card.minded = true }

    // ── what it says ──
    Component.onCompleted: d = note
    onNoteChanged: {
        if (note === blank) return
        var other = note.id !== d.id
        if (other || note.title !== d.title || note.body !== d.body || note.done !== d.done) rest = 1       // a newer message, or a changed one: its time begins again
        if (!other || !Motion.on || sheet.p <= 0.5) d = note
        else if (!turn.running || d.id !== turn.from) { turn.from = d.id; turn.restart() }       // the old words are still going: what comes now is taken along
    }
    SequentialAnimation {
        id: turn
        property int from: -1                   // whose words go
        NumberAnimation { target: lines; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InOutSine }
        ScriptAction { script: { card.d = card.note; lines.come = 14 } }
        ParallelAnimation {
            NumberAnimation { target: lines; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: lines; property: "come"; to: 0; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    SlowPhase { id: breath; period: 4600; running: card.waits && sheet.p > 0 && Motion.on && !Motion.covered }
    readonly property real glow: !waits ? 1 : Motion.on ? 0.45 + 0.55 * breath.wave : 0.8
    RectangularShadow {
        visible: card.waits; anchors.fill: sheet; radius: sheet.radius; blur: 26; spread: 2; opacity: Math.max(0, card.here * 4 - 3) * sheet.opacity      // it shines once the plate is there
        color: Theme.tint(card.hue, 0.16 + 0.26 * card.glow)
    }
    Sheet {
        id: sheet
        x: card.slide; width: card.width; height: card.height
        opacity: Math.max(0, 1 - card.slide / 330)
        shown: (!card.going || card.thrown) && !card.held
        radius: Theme.radiusCard; beads: Qt.vector4d(0, 0, 0, 0)
        tone: card.waits ? Theme.tint(card.hue, 0.40 + 0.35 * card.glow) : "transparent"
        Behavior on height { enabled: Motion.on && sheet.p === 1; SmoothedAnimation { duration: Motion.pace(220); velocity: -1 } }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property real from: 0
            property real at: 0
            property real when: 0
            property real speed: 0              // points per ms, to the right
            property bool pulled: false
            onPressed: function(e) { if (e.button === Qt.RightButton) { card.home.send(card.key, false); return } back.stop(); from = at = mapToItem(card, e.x, 0).x - card.slide; when = Date.now(); speed = 0; pulled = false }
            onPositionChanged: function(e) {
                if (!(pressedButtons & Qt.LeftButton) || card.going) return
                var x = mapToItem(card, e.x, 0).x, now = Date.now()
                if (now > when) { speed = 0.5 * speed + 0.5 * (x - at) / (now - when); at = x; when = now }
                if (x - from > 6) pulled = true
                if (pulled) card.slide = Math.max(0, x - from)
            }
            onReleased: function(e) {
                if (e.button !== Qt.LeftButton || !pulled || card.going) return
                if (Date.now() - when > 90) speed = 0
                if (card.slide > 110 || card.slide > 24 && speed > 0.7) card.throwOut(speed)
                else if (Motion.on) back.start(); else card.slide = 0
            }
            onClicked: function(e) { if (e.button === Qt.LeftButton && !pulled && !card.replying) card.home.open(card.key) }
        }
        Rectangle { anchors.fill: parent; radius: sheet.radius; color: Theme.tint(Theme.starlight, 0.05); opacity: card.minded ? 1 : 0; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } } }

        NoteSeat {
            id: seat
            x: 12; y: Math.round(Math.min((sheet.height - height) / 2, 14))
            kind: card.d.cat; picture: card.d.picture; app: card.d.app; desk: card.d.desk; icon: card.d.icon
            sel: card.minded ? 0.45 : 0
            Behavior on sel { enabled: Motion.on; NumberAnimation { duration: 140 } }
            NoteTime { radius: seat.radius; rest: card.waits ? 1 : card.rest; glow: card.glow; ink: seat.ink; light: card.hue }
        }

        Column {
            id: lines
            property real come: 0
            x: 80; width: parent.width - x - 16; y: Math.round((sheet.height - implicitHeight) / 2) + come
            spacing: 2
            Item {
                width: parent.width; height: app.implicitHeight
                Text { id: app; textFormat: Text.PlainText; width: parent.width - age.implicitWidth - 10; elide: Text.ElideRight
                       text: card.d.app.toUpperCase(); color: Qt.tint(Theme.moonstone, Theme.tint(card.hue, 0.70)); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.DemiBold; font.letterSpacing: 0.8 }
                Text { id: age; textFormat: Text.PlainText; anchors.right: parent.right; opacity: card.minded ? 0 : 1
                       text: JournalState.ageText(card.d.at, card.home.now); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                       Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } } }
                Text { anchors { right: parent.right; verticalCenter: age.verticalCenter } text: "✕"; opacity: card.minded ? 1 : 0; color: shut.containsMouse ? Theme.gold : Theme.textSecondary; font.pixelSize: Theme.cfs(12)
                       Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
                       MouseArea { id: shut; enabled: card.minded; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.home.send(card.key, false) } }
            }
            Text { textFormat: Text.PlainText
                visible: text !== ""; width: parent.width; elide: Text.ElideRight
                wrapMode: Text.Wrap; maximumLineCount: card.d.body === "" ? 3 : 1
                text: card.d.title; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.DemiBold
            }
            Text { textFormat: Text.StyledText
                visible: text !== ""; width: parent.width; elide: Text.ElideRight
                wrapMode: Text.Wrap; maximumLineCount: card.waits ? card.home.roomy : 2             // an urgent one says all it can
                text: Logic.inLines(card.d.body); color: Theme.tint(Theme.moonstone, 0.78); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
            }
            Item {                              // how far it is (a download, a copy)
                visible: card.d.done >= 0; width: parent.width; height: 12
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: Theme.tint(Theme.moonstone, 0.15)
                    Rectangle { id: done; height: 2; radius: 1; width: parent.width * Math.max(0, card.d.done)
                        Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.pace(220); easing.type: Easing.OutCubic } }
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Theme.tint(card.hue, 0.45) }
                            GradientStop { position: 1; color: card.hue } } }
                    Rectangle { x: done.width - 3; y: -2; width: 6; height: 6; radius: 3; color: Qt.tint(Theme.moonstone, Theme.tint(card.hue, 0.35)) } }
            }
            Flow {
                visible: !card.replying && (card.d.reply || card.d.chips.length > 0 || card.d.count > 1)
                width: parent.width; spacing: 6; topPadding: 5
                component Chip: SelButton {
                    id: chip
                    property string say: ""
                    size: 20; pad: 9; label: cut.elidedText
                    TextMetrics { id: cut; text: chip.say; elide: Text.ElideRight; elideWidth: 220; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10) }
                }
                Chip { visible: card.d.reply; say: Config.t("notif.reply"); tint: card.hue; onAct: { card.home.replyTo = card.key; answer.forceActiveFocus() } }
                Repeater { model: card.d.chips; Chip { required property var modelData; say: modelData.text || Config.t("notif.action_fallback"); onAct: card.home.press(card.key, modelData.id) } }
                Chip { visible: card.d.count > 1; quiet: true; tint: card.hue; say: "+" + (card.d.count - 1) + Config.t("notif.group_more"); onAct: JournalState.show() }
            }
            Item {                              // the answer: Enter sends it, Escape gives up
                visible: card.replying; width: parent.width; height: Theme.cfs(20) + 5
                Rectangle {
                    anchors { fill: parent; topMargin: 5 } radius: Theme.radiusSm; color: Theme.tint(Theme.void_, 0.6); border.color: card.hue; border.width: 1
                    TextInput {
                        id: answer
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                        onAccepted: if (text.trim() !== "") { card.home.answer(card.key, text); text = "" }
                        Keys.onEscapePressed: { text = ""; card.home.replyTo = "" }
                        Text { textFormat: Text.PlainText; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: answer.text === ""; elide: Text.ElideRight
                               text: card.d.hint || Config.t("notif.replyHint"); color: Theme.textSecondary; font: answer.font }
                    }
                }
            }
        }
    }
}
