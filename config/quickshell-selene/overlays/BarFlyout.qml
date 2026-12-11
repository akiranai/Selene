import "."
import Quickshell
import Quickshell.Wayland
import QtQuick

// Bar slider-flyout surface — renders the single BarSlider that FlyoutManager names,
// under the right bar icon, wired to the native bindings (Pipewire volume/mic, ddcutil
// brightness via LunarConsoleState). A separate Top surface (like StatusPopovers) so the
// load-bearing bar isn't resized; masked to just the slider so the rest stays click-through.
PanelWindow {
    id: root
    // hold the window through the slider's fade-out (visible bound to the manager
    // alone hard-popped the flyout off before its retreat animation played)
    readonly property bool wanted: FlyoutManager.active !== ""
    property bool closing: false
    visible: wanted || closing
    onWantedChanged: { if (wanted) { closeHold.stop(); closing = false } else { closing = true; closeHold.restart() } }
    Timer { id: closeHold; interval: 240; onTriggered: root.closing = false }
    color: "transparent"
    screen: FlyoutManager.screen
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:barflyout"

    // only the slider receives input → desktop under the rest stays clickable
    mask: Region { item: slider }

    // hold the channel through the fade-out so the slider doesn't morph mid-retreat
    property string ch: ""
    Connections {
        target: FlyoutManager
        function onActiveChanged() { if (FlyoutManager.active !== "") root.ch = FlyoutManager.active }
    }
    onChChanged: if (ch === "bright") LunarConsoleState.readBrightness()

    // close when a fullscreen modal opens
    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "") FlyoutManager.closeNow() }
    }

    BarSlider {
        id: slider
        open: root.wanted
        manualX: Math.max(8, Math.min(root.width - flyoutWidth - 8, FlyoutManager.anchorX - flyoutWidth / 2))
        manualY: 8   // the surface already starts below the bar's exclusive zone

        label:       root.ch === "vol" ? Config.t("bar.sliderVol") : root.ch === "mic" ? Config.t("bar.sliderMic") : Config.t("bar.sliderLux")
        accentColor: root.ch === "vol" ? Theme.cyan : root.ch === "mic" ? Theme.rose : Theme.gold
        mutable:     root.ch !== "bright"
        iconActive:  root.ch === "mic" ? 0xe029 : 0xe050   // mic / volume_up
        iconMuted:   root.ch === "mic" ? 0xe02b : 0xe04f   // mic_off / volume_off (e04f = crossed speaker; e04d is volume_down)
        value:  root.ch === "vol" ? LunarConsoleState.volume
              : root.ch === "mic" ? LunarConsoleState.micLevel
              : LunarConsoleState.brightness / 100
        muted:  root.ch === "vol" ? LunarConsoleState.muted
              : root.ch === "mic" ? LunarConsoleState.micMuted
              : false

        onValueRequested: function(v) {
            if (root.ch === "vol")        LunarConsoleState.setVolume(v)
            else if (root.ch === "mic")   LunarConsoleState.setMic(v)
            else                          LunarConsoleState.setBrightness(v * 100)
        }
        onMuteToggled: {
            if (root.ch === "vol")      LunarConsoleState.toggleMute()
            else if (root.ch === "mic") LunarConsoleState.toggleMic()
        }

        // keep open while the cursor is on the flyout; close shortly after it leaves
        onHoveredChanged: hovered ? FlyoutManager.cancelClose() : FlyoutManager.requestClose()
    }
}
