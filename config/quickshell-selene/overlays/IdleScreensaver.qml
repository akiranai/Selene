import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import QtQuick

// The screensaver (§4.14), one window per screen, shown while IdleState.active: the night of the lock screen (IdleNight), or
// the open windows as cards of Super+Tab in a painted scene (IdleCards). Any movement of the mouse ends it at once; hypridle
// calls `idle exit` for the keyboard. `screen` is set by shell.qml.
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "selene:idle"
    exclusiveZone: -1
    readonly property bool on: IdleState.active && Config.screensaver && !Painted.locked      // behind the lock nobody sees it
    // slow dusk in, quick (but not instant) wake out. Not a Behavior: that takes the duration of the way before
    // (the window closed half way out, and from the second time on the dusk was over in a blink)
    property real dusk: 0
    visible: on || dusk > 0
    onOnChanged: {
        fade.stop()
        if (!Motion.on) { dusk = late = on ? 1 : 0; return }
        if (night && on) dusk = Math.max(dusk, 0.23)      // before that nothing is seen of the night
        comes.to = on ? 1 : 0
        comes.duration = night ? (on ? 2400 : 760) : on ? 3000 : 1660      // waking: the windows fly home first
        comes.easing.type = on ? Easing.Linear : Easing.InOutSine
        if (!on) goes.start()
        fade.start()
    }
    SequentialAnimation { id: fade
        NumberAnimation { id: comes; target: root; property: "dusk" }
        NumberAnimation { target: root; property: "late"; to: root.on ? 1 : 0; duration: root.on ? 1200 : 0; easing.type: Easing.OutCubic }
    }
    NumberAnimation { id: goes; target: root; property: "late"; to: 0; duration: 220 }
    // Settings, Lock and sleep: the painted night of the lock screen, or the open windows as cards
    readonly property bool night: Config.saverScene === "night"
    property real late: 0
    onLateChanged: IdleState.whole = night && on && late === 1
    Region { id: none }
    mask: on ? null : none            // waking: the mouse belongs to the desktop again at once
    Loader { anchors.fill: parent; active: root.visible; sourceComponent: root.night ? theNight : theWindows }
    Component { id: theNight; IdleNight { running: root.visible; shut: root.dusk; late: root.late } }
    Component { id: theWindows; IdleCards { on: root.on; running: root.visible; shut: root.dusk; late: root.late; screen: root.screen } }

    // any pointer activity wakes the desktop — set hoverEnabled so motion alone counts.
    // In preview mode (Settings test pill) motion is ignored so the user can look around;
    // click or wheel still exits.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: IdleState.preview ? Qt.ArrowCursor : Qt.BlankCursor
        acceptedButtons: Qt.AllButtons
        // the window comes up under a resting mouse, and its place is told as a first "move": nobody woke up
        property point rest
        onEntered: rest = Qt.point(mouseX, mouseY)
        onPositionChanged: if (!IdleState.preview && (mouseX !== rest.x || mouseY !== rest.y)) IdleState.exit()
        onPressed: IdleState.exit()
        onWheel: IdleState.exit()
    }
}
