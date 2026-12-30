import "."
import ".."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The wallpapers Selene paints itself (WallpaperState.paintedOnes), one window behind everything on each
// screen that wears one. Moon gate: an old cherry tree grown round a stone ring, the moon in it. Open lake: the same
// water without them, a large moon and a branch hanging in. Same shader, tonight's moon, the palette,
// season and weather as on the lock screen. It moves in few, small steps and rests when nobody can see it.
Variants {
    model: Quickshell.screens
    LazyLoader {
        id: slot
        required property var modelData
        readonly property string chosen: WallpaperState.current(modelData.name)
        // a still picture on its way in rises over it: it stays until that one covers the screen. Then (or at once when nothing rises: a plain fade, a live
        // one) it fades away, and only a clear window goes: Hyprland draws a closing one once more, on top of the others
        readonly property bool waits: { var r = WallpaperState.rising[modelData.name]; return !!r && WallpaperState.risen[modelData.name] !== r }
        property bool fading: false
        property string shown: ""
        function look() { if (WallpaperState.painted(chosen)) { fading = false; shown = chosen } else fading = shown !== "" && !waits }
        function gone() { if (fading) shown = "" }
        onChosenChanged: look()
        onWaitsChanged: look()
        Component.onCompleted: look()
        active: shown !== ""
        PanelWindow {
            id: win
            screen: slot.modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "selene:wallpaper"

            readonly property var monitor: Hyprland.monitorFor(win.screen)
            readonly property bool hidden: (Motion.covered && !IdleState.coming) || Painted.hides(win.screen.name) || !!(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
            // (while the lock closes a picture of the desktop lies over it, and Hyprland takes that away for some frames: both must show the same)
            readonly property bool still: hidden || Painted.closing || !Motion.on || Motion.light || Effects.gamesActive
            // a tiled window leaves only the gaps of the lake to be seen: fewer steps are enough there (with 30 on two large screens the card drew 40 W more)
            readonly property bool behind: !!(monitor && monitor.activeWorkspace) && monitor.activeWorkspace.toplevels.values.some(function(t) { return !(t.lastIpcObject && t.lastIpcObject.floating) })
            readonly property int steps: Math.max(15, Math.min(behind ? 15 : 60, Config.liveWallpaperFps || 30))      // a second
            Connections { target: Hyprland; enabled: !win.still; function onRawEvent(e) { if (/^(openwindow|changefloatingmode)$/.test(e.name)) Hyprland.refreshToplevels() } }      // nobody else asks which windows float
            property double wall: Date.now()       // for season and wind, which the lock screen reads at the same clock
            property real time: 0
            Component.onCompleted: { time = Painted.lakeTime(); worn = Config.activePalette; wear() }
            // the mist is a small picture of its own: 15 steps were 23 pictures. Not while a scene comes or goes, or new colours are on their way
            StepOnly { id: once; panel: win; on: pace.running && pane.opacity === 1 && !hues.busy && scenes.count === 1 && !!scenes.itemAt(0) && scenes.itemAt(0).opacity === 1 }
            Timer {
                id: pace
                property double last: 0
                interval: Math.round(1000 / win.steps); repeat: true; running: !win.still
                onRunningChanged: { last = 0; if (running) win.wall = Date.now() }      // after a long rest: the season it is now, from the first picture on
                onTriggered: { var n = Date.now(); win.time += last ? Math.min(0.2, (n - last) / 1000) : interval / 1000; last = n; win.wall = n; once.step() }
            }
            // the shader counts in 32 bits: after a few days without a restart its steps would grow to jerks. Back it goes while nobody can see it
            Timer { interval: 5000; running: Motion.covered && win.time > 100000; onTriggered: win.time %= 36000 }
            // the palette in use; when another is taken, its light spreads out from the moon. While Vision only tries colours, the lake follows them quietly.
            LightTurn { id: hues; gentle: !win.still; Component.onCompleted: be(Painted.night) }
            property string worn: ""               // its name; a plain value, no binding: dye() compares
            Connections { target: Painted; function onNightChanged() { Qt.callLater(win.dye) } }
            function dye() { if (worn !== Config.activePalette) hues.to(Painted.night); else hues.follow(Painted.night); worn = Config.activePalette }
            // the one worn, and for a moment the one before it: each fades in over what was there, only then that goes
            ListModel { id: lakes }
            function wear() { if (slot.shown !== "" && (!lakes.count || lakes.get(lakes.count - 1).lake !== slot.shown)) lakes.append({ lake: slot.shown }) }
            Connections { target: slot; function onShownChanged() { win.wear() } }
            Item {
                id: pane
                anchors.fill: parent
                opacity: slot.fading ? 0 : 1
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: WallpaperState.rising[win.screen.name] ? 300 : 1000; easing.type: Easing.InOutSine } }      // short under the one that covers it
                onOpacityChanged: if (opacity === 0) Qt.callLater(slot.gone)
                Repeater {
                    id: scenes
                    model: lakes
                    PaintedLake {
                        id: scene
                        required property int index
                        required property string lake
                        anchors.fill: parent
                        opacity: 0
                        place: lake === "selene:open-lake" ? "lake" : "gate"
                        time: win.time; wall: win.wall; turn: hues
                        onReadyChanged: come()
                        Component.onCompleted: come()
                        function come() { if (ready && opacity === 0) arrive.start() }      // not before its pictures are there
                        NumberAnimation { id: arrive; target: scene; property: "opacity"; to: 1; duration: Motion.on ? 1600 : 0; easing.type: Easing.InOutSine
                                          onFinished: { if (scene.index > 0) lakes.remove(0, scene.index); WallpaperState.clearLive(win.screen.name) } }
                    }
                }
            }
        }
    }
}
