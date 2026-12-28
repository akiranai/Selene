import "."
import ".."
import Quickshell
import QtQuick
import "../almanac-logic.js" as Almanac

// The large clock at the foot of the painted night: what plays, the time, the day, the weather in words.
Column {
    id: root
    property real wide: 0             // size of the scene it stands in
    property real high: 0
    property bool running: true
    property bool keys: false         // buttons beside the song (the lock; on the screensaver every press wakes)
    property bool days: true          // the next days in words, when no paper slips carry them
    spacing: Math.max(6, high * 0.012)

    // right from the first frame: the lock takes this place over from the screensaver
    property string hh: hours(new Date())
    property string mm: minutes(new Date())
    property string day: date(new Date())
    property string moon: phase(new Date())
    function tick() { var d = new Date(); hh = hours(d); mm = minutes(d); day = date(d); moon = phase(d) }
    function hours(d) { var h = d.getHours(); return !Config.barClock24 ? "" + (h % 12 || 12) : h < 10 ? "0" + h : "" + h }
    function minutes(d) { var m = d.getMinutes(); return m < 10 ? "0" + m : "" + m }
    function date(d) { var s = Config.t("calendar.weekday" + d.getDay()) + " " + d.getDate() + " " + Config.t("calendar.month" + d.getMonth()); return s.charAt(0).toUpperCase() + s.slice(1) }
    function phase(d) {
        return Config.t("bar." + ["moonNew", "moonWaxingCrescent", "moonFirstQuarter", "moonWaxingGibbous", "moonFull", "moonWaningGibbous", "moonLastQuarter", "moonWaningCrescent"]
                                 [Math.floor(age(d) * 8 + 0.5) % 8])
    }
    // 0 new .. 0.5 full
    function age(d) { return Almanac.phaseAt(d.getTime()) }
    Timer { interval: 1000; running: root.running; repeat: true; triggeredOnStart: true; onTriggered: root.tick() }

    readonly property alias family: serif.font.family
    FontLoader { id: serif; source: Quickshell.shellPath("assets/fonts/NotoSerif-Regular.ttf") }      // thinner than the title font: large digits over a picture
    component Line: Text { textFormat: Text.PlainText; color: Painted.tones[2]; font.family: serif.font.family; font.letterSpacing: 0.5; font.pixelSize: Math.round(Math.min(root.wide * 0.0125, 22)) }
    component Said: LockLogin.Words { color: Painted.tones[2]; font.family: serif.font.family; font.letterSpacing: 0.5; font.pixelSize: Math.round(Math.min(root.wide * 0.0125, 22)) }
    // the giant digits breathe through a change instead of snapping: the new number comes where the old one is faintest
    component Digits: Text {
        id: digits
        property string want
        property bool calm: true          // on the screen: it may take its time
        textFormat: Text.PlainText
        onWantChanged: if (Motion.on && calm && /\d/.test(text)) dip.restart(); else { dip.stop(); opacity = 1; text = want }
        SequentialAnimation { id: dip
            NumberAnimation { target: digits; property: "opacity"; to: 0.35; duration: 140 }
            ScriptAction { script: digits.text = digits.want }
            NumberAnimation { target: digits; property: "opacity"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        }
    }

    // what plays, as one quiet line over the clock
    Row {
        id: song
        visible: opacity > 0
        opacity: LunarConsoleState.mediaActive ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 300; easing.type: Easing.InOutSine } }
        spacing: Math.round(words.font.pixelSize * 0.55)
        readonly property var player: LunarConsoleState.player
        component Key: Text {
            id: key
            property bool can: true
            signal act()
            visible: root.keys; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter
            font.family: "Material Symbols Rounded"; font.pixelSize: Math.round(words.font.pixelSize * 1.15)
            font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 24 }); renderType: Text.CurveRendering      // the usual way draws the filled signs of this font with holes
            color: Painted.tones[2]; opacity: !can ? 0.25 : over.hovered ? 1 : 0.62
            Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
            HoverHandler { id: over; enabled: key.can }
            MouseArea { anchors.fill: parent; anchors.margins: -5; enabled: key.can; cursorShape: Qt.PointingHandCursor; onClicked: key.act() }
        }
        Key { text: String.fromCharCode(0xe045); can: !!song.player && song.player.canGoPrevious; onAct: song.player.previous() }
        Key { text: String.fromCharCode(LunarConsoleState.mediaPlaying ? 0xe034 : 0xe037)
              onAct: { var p = song.player; if (p) LunarConsoleState.mediaPlaying ? p.pause() : p.play() } }
        Key { text: String.fromCharCode(0xe044); can: !!song.player && song.player.canGoNext; onAct: song.player.next() }
        Said { id: words; anchors.verticalCenter: parent.verticalCenter; full: 0.86; width: Math.min(implicitWidth, root.wide * 0.32); elide: Text.ElideRight
               want: [LunarConsoleState.mediaTitle, LunarConsoleState.mediaArtist].filter(Boolean).join("  ·  ") }
    }
    Row {
        id: time
        readonly property int px: Math.round(Math.min(root.wide * 0.115, 200))
        component Big: Digits { calm: root.running; color: Painted.tones[2]; font.family: serif.font.family; font.pixelSize: time.px }
        Big { want: root.hh }
        Line { text: ":"; opacity: 0.55; font.pixelSize: time.px; font.letterSpacing: 0; font.weight: Font.Light }
        Big { want: root.mm }
    }
    Line { text: root.day; font.pixelSize: Math.round(Math.min(root.wide * 0.017, 30)); font.letterSpacing: 1 }
    Row {
        spacing: 18
        Said { full: 0.80; want: (WeatherData.live ? Math.round(WeatherData.temp) + "°  ·  " : "") + root.moon }
        Repeater {
            model: WeatherData.live && root.days ? Math.min(3, Math.max(0, WeatherData.daily.length - 1)) : 0
            Line { required property int index; readonly property var d: WeatherData.daily[index + 1]; opacity: 0.55; text: d.dow + " " + d.high + "° " + d.low + "°" }
        }
    }
}
