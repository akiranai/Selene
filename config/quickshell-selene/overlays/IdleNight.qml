import "."
import ".."
import QtQuick

// The screensaver in the painted look: the night of the lock screen without its login, so when the lock comes nothing is cut.
// It closes over the desktop from the moon's far side and parts again on waking (IdleScreensaver.qml: dusk, open).
Item {
    id: root
    property bool running: true
    property real shut: 0             // 0 the desktop, 1 the night
    property real late: 0             // the clock and what hangs in the tree come when the night is there
    // the low notes, for the rings on the water
    readonly property real beat: {
        var s = LunarConsoleState.spectrum; if (!LunarConsoleState.mediaPlaying || !s || s.length < 8) return 0
        var sum = 0; for (var i = 0; i < 8; i++) sum += s[i]
        return sum / 8
    }
    Component.onCompleted: { LockNature.enter(); WeatherData.fetch() }
    Component.onDestruction: LockNature.leave()

    readonly property alias ready: night.ready
    PaintedNight { id: night; anchors.fill: parent; patient: true; running: root.running; open: 1 - root.shut; sound: root.beat; life: life }
    LockLife { id: life; anchors.fill: parent; visible: !night.own; running: root.running; time: night.time; k: night.fit; moon: night.moon
               beat: night.lean ? night.heard : root.beat; music: LunarConsoleState.mediaPlaying; opacity: root.late }
    LockSlips { id: slips; anchors.fill: parent; visible: !night.own && there > 0; time: night.time; k: night.fit
                property real there: WeatherData.live ? 1 : 0      // the numbers may come or grow old meanwhile
                Behavior on there { enabled: Motion.on; NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }
                days: WeatherData.daily; phaseOf: function(n) { var d = new Date(); d.setDate(d.getDate() + n); d.setHours(12, 0, 0, 0); return clock.age(d) }
                family: clock.family; opacity: root.late * there }
    NightClock {
        id: clock
        x: Math.max(24, root.width * 0.04); y: root.height - height - Math.max(28, root.height * 0.055) + 14 * (1 - root.late)
        wide: root.width; high: root.height; running: root.running; days: !slips.visible; opacity: root.late
    }
}
