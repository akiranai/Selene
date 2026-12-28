import "."
import ".."   // shell-root module: FlyoutManager, Motion
import Quickshell
import Quickshell.Wayland
import QtQuick

// BarFlyout - the small slider under the volume, microphone and brightness icon of the bar while the pointer rests there (FlyoutManager
// says which): the level is a moon on a half circle (LevelMoon). Press or drag it, or turn the wheel; the button under it mutes. From one
// icon to the next it glides, and the moon goes on to the other level.
PanelWindow {
    id: root
    readonly property bool wanted: FlyoutManager.active !== ""
    visible: card.there
    color: "transparent"
    screen: FlyoutManager.screen
    anchors { top: true; left: true; right: true }
    implicitHeight: 14 + Theme.cfs(114) + 30
    exclusiveZone: 0
    mask: Region { item: root.wanted ? reach : null }       // the rest of the strip lets every click through
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:barflyout"
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "") FlyoutManager.closeNow() } }

    readonly property var levels: LunarConsoleState
    readonly property var kinds: ({
        vol:    { word: "bar.sliderVol", tint: "cyan",    v: levels.volume,           dark: levels.muted,            set: levels.setVolume, mute: levels.toggleMute, signs: ["\ue050", "\ue04f"] },
        mic:    { word: "bar.sliderMic", tint: "magenta", v: levels.micLevel,         dark: levels.micMuted,         set: levels.setMic,    mute: levels.toggleMic,  signs: ["\ue029", "\ue02b"] },
        bright: { word: "bar.sliderLux", tint: "gold",    v: levels.brightness / 100, dark: !levels.brightnessReady, set: function(v) { levels.setBrightness(v * 100) } } })
    property string now: "vol"      // the one that is wanted, or was last: the moon and the window follow it
    property string said: "vol"     // the one whose words are shown: they change while they are gone
    readonly property var is: kinds[now]
    readonly property var says: kinds[said]
    Connections {
        target: FlyoutManager
        function onActiveChanged() {
            if (!root.wanted) return
            var a = FlyoutManager.active; if (a === "bright") root.levels.readBrightness()
            if (!Motion.on || card.p === 0) { turn.stop(); words.opacity = 1; way.glide = false; root.now = root.said = a; way.glide = true }
            else { root.now = a; if (root.said !== a || turn.running) turn.restart() }
        }
    }
    SequentialAnimation {
        id: turn
        NumberAnimation { target: words; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic }
        ScriptAction { script: root.said = root.now }
        NumberAnimation { target: words; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }

    Binding { target: FlyoutManager; property: "foot"; value: root.wanted ? card.y + card.tall : 0 }
    // it stays while the hand is on it: from the bar down to the slider nothing lies in between, and a hand that drags may leave it
    readonly property bool held: over.hovered || way.pressed
    onHeldChanged: held ? FlyoutManager.cancelClose() : FlyoutManager.requestClose()
    Item {
        id: reach
        x: Math.round(Math.max(8, Math.min(root.width - width - 8, FlyoutManager.anchorX - card.half))); width: card.width; height: card.y + card.height
        Behavior on x { enabled: card.glides; NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
        HoverHandler { id: over }
        Sheet {
            id: card
            readonly property bool glides: Motion.on && p > 0
            readonly property int half: Math.round(width / 2)
            shown: root.wanted
            beads: Qt.vector4d(1, 0, 0, 0)
            openMs: Motion.summonDur; closeMs: Motion.eclipseDur
            readonly property int tall: root.is.mute ? Theme.cfs(114) : Math.max(92, Theme.cfs(86))
            width: Theme.cfs(130); height: tall
            y: 14
            at: Math.round(Math.max(28 - half, Math.min(half - 28, FlyoutManager.anchorX - reach.x - half)))
            Behavior on height { enabled: card.glides; NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }

            MouseArea { anchors.fill: parent; onWheel: function(w) { FlyoutManager.nudge(root.now, w) } }
            LevelMoon {
                id: way
                x: card.half - width / 2; y: 14; width: 2 * Math.round(Theme.cfs(50)); height: width; bend: 180; from: -90; hands: true
                value: root.is.v; dark: root.is.dark; tint: Theme.hue(root.is.tint); onMoved: function(v) { root.is.set(v) }
                Behavior on tint { enabled: card.glides; ColorAnimation { duration: 180 } }
            }
            Item {
                id: words
                readonly property int mid: way.y + way.height / 2       // the ends of the way
                anchors.fill: parent
                Row {
                    id: num
                    anchors.horizontalCenter: parent.horizontalCenter; y: words.mid - height + Theme.cfs(3); spacing: 1
                    readonly property bool known: root.said !== "bright" || !root.says.dark
                    Text { textFormat: Text.PlainText; id: figures; text: num.known ? Math.round(root.says.v * 100) : "–"; color: root.says.dark ? Theme.textSecondary : Theme.moonstone
                           font { family: Theme.fontMono; pixelSize: Theme.cfs(22); weight: Font.Bold; features: ({ "tnum": 1 }) } }
                    Text { textFormat: Text.PlainText; visible: num.known; anchors.baseline: figures.baseline; text: "%"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
                }
                Text { textFormat: Text.PlainText; anchors { top: num.bottom; topMargin: -2; horizontalCenter: parent.horizontalCenter }
                       readonly property bool off: root.says.dark && !!root.says.mute
                       text: Config.t(off ? "status.muted" : root.says.word); color: off ? Theme.rose : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                Rectangle {
                    id: mute
                    visible: !!root.says.mute
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Theme.cfs(114) - height - 14 }
                    width: Theme.cfs(34); height: Theme.cfs(20); radius: Theme.radiusTab
                    readonly property color tint: root.says.dark ? Theme.rose : Theme.hue(root.says.tint)
                    color: Theme.tint(tint, press.pressed ? 0.30 : press.containsMouse ? 0.18 : root.says.dark ? 0.12 : 0); border.color: Theme.tint(tint, press.containsMouse || root.says.dark ? 0.8 : 0.35); border.width: 1
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: root.says.mute ? root.says.signs[root.says.dark ? 1 : 0] : ""; color: root.says.dark ? Theme.rose : Theme.moonstone
                           font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(14) }
                    MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.says.mute() }
                }
            }
        }
    }
}
