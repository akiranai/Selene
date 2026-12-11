import "."
import ".."   // shell-root module — resolves the singletons from any subdir
import Quickshell
import QtQuick

// SeleneSync pill — live RGB-lighting state from the selenesync.sock bridge
// (SeleneSyncState). Shows a hue-breathing gem + the running effect name;
// click toggles play/pause, wheel nudges brightness. Collapses to zero width
// while the app is away, like the media comet, so the bar never shows a husk.
Rectangle {
    id: pill
    readonly property bool active: Config.barSync && SeleneSyncState.available

    visible: width > 1
    width: active ? syncRow.implicitWidth + 12 : 0
    height: 16; radius: 3
    clip: true
    color: Ornaments.engraved ? "transparent" : Theme.tint(Theme.gold, 0.10)   // engraved set: no chip boxes
    border.color: Theme.tint(Theme.gold, SeleneSyncState.playing ? 0.45 : 0.25)
    border.width: Ornaments.engraved ? 0 : 1
    anchors.verticalCenter: parent.verticalCenter
    Behavior on width { enabled: Motion.on; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    HoverHandler { id: syncHov }
    HoverHalo { hovered: syncHov.hovered; tint: Theme.gold; pad: 4 }

    Row {
        id: syncRow
        anchors.centerIn: parent
        spacing: 5

        // gem — slow hue waltz while playing, dim ember when paused
        Rectangle {
            id: gem
            property real hue: 0
            width: 7; height: 7; radius: 3.5
            anchors.verticalCenter: parent.verticalCenter
            color: SeleneSyncState.playing ? Qt.hsla(gem.hue, 0.75, 0.62, 1) : Theme.tint(Theme.gold, 0.5)
            border.color: Theme.tint(Theme.gold, 0.6); border.width: 0.5
            NumberAnimation on hue {
                from: 0; to: 1; duration: 12000
                loops: Animation.Infinite
                running: pill.active && SeleneSyncState.playing && Motion.on
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SeleneSyncState.effectName || Config.t("bar.syncIdle")
            color: SeleneSyncState.playing ? Theme.crystalGlow : Theme.tint(Theme.crystalGlow, 0.55)
            font.family: Theme.fontMono; font.pixelSize: Theme.textXS
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: SeleneSyncState.togglePlay()
        onWheel: function(w) {
            SeleneSyncState.setBrightness(SeleneSyncState.brightness + (w.angleDelta.y > 0 ? 5 : -5))
        }
    }

    // tooltip (below the strip, tray-tooltip style)
    Rectangle {
        visible: syncHov.hovered && pill.active
        anchors.top: parent.bottom; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
        width: syncTip.implicitWidth + 16; height: 22; radius: 6
        color: Theme.tint(Theme.midnight, 0.96); border.color: Theme.panelBorder; border.width: 1
        z: 100
        Text {
            id: syncTip; anchors.centerIn: parent
            text: (SeleneSyncState.playing ? "" : Config.t("bar.syncPaused") + " · ")
                  + "☀ " + SeleneSyncState.brightness + "% · " + Config.t("bar.syncHint")
            color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textSM
        }
    }
}
