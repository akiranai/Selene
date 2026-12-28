import "."
import ".."   // shell-root module — resolves the singletons from any subdir
import Quickshell
import QtQuick

// SeleneSync pill — live RGB-lighting state from the selenesync.sock bridge
// (SeleneSyncState). Shows a hue-breathing gem + the running effect name; the bar
// lays the hand on it (click: play/pause, wheel: brightness) and shows its tip.
// Collapses to zero width while the app is away, like the media comet, so the bar
// never shows a husk.
Rectangle {
    id: pill
    property color ink: Theme.moonstone
    property bool nameless: false      // no room for the name: only the gem
    readonly property real nameRoom: active ? label.implicitWidth + 5 : 0
    readonly property real goal: active ? (nameless ? 7 : 12 + label.implicitWidth) + 12 : 0
    readonly property bool active: Config.barSync && SeleneSyncState.available
    readonly property string tip: (SeleneSyncState.playing ? "" : Config.t("bar.syncPaused") + " · ") + SeleneSyncState.brightness + "% · " + Config.t("bar.syncHint")

    visible: width > 1
    width: goal
    height: 16; radius: 3
    clip: true
    color: Ornaments.engraved ? "transparent" : Theme.tint(Theme.gold, 0.10)   // engraved set: no chip boxes
    border.color: Theme.tint(Theme.gold, SeleneSyncState.playing ? 0.45 : 0.25)
    border.width: Ornaments.engraved ? 0 : 1
    Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.pace(260); easing.type: Easing.OutCubic } }

    Row {
        id: syncRow
        anchors.centerIn: parent
        spacing: 5

        // gem — slow hue waltz while playing, dim ember when paused
        Rectangle {
            id: gem
            SlowPhase { id: hue; period: 12000; running: pill.active && SeleneSyncState.playing && !Motion.covered }
            width: 7; height: 7; radius: 3.5
            anchors.verticalCenter: parent.verticalCenter
            color: SeleneSyncState.playing ? Qt.hsla(hue.p, 0.75, 0.62, 1) : Theme.tint(Theme.gold, 0.5)
            border.color: Theme.tint(Theme.gold, 0.6); border.width: 0.5
        }

        Text { textFormat: Text.PlainText; id: label; visible: !pill.nameless
            anchors.verticalCenter: parent.verticalCenter
            text: SeleneSyncState.effectName || Config.t("bar.syncIdle")
            color: pill.ink; opacity: SeleneSyncState.playing ? 1 : 0.55
            font.family: Theme.fontSans; font.pixelSize: Theme.textXS
        }
    }
}
