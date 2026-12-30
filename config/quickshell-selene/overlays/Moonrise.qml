import "."
import ".."
import QtQuick
import Quickshell
import Quickshell.Wayland

// Moonrise — a new still wallpaper comes in behind the windows: it rises as a moon and opens over the
// screen, or arrives with an aurora, as stardust or behind a comet (Config.wallTransition).
// The window exists only for the change; the wallpaper daemon takes over underneath at the end.
Variants {
    model: Quickshell.screens
    LazyLoader {
        id: slot
        required property var modelData
        readonly property string path: WallpaperState.rising[modelData.name] || ""
        active: path !== ""
        PanelWindow {
            id: win
            screen: slot.modelData
            property string pic: ""
            Component.onCompleted: pic = slot.path
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "selene:moonrise"
            property real p: 0
            readonly property int kind: ["aurora", "stardust", "comet"].indexOf(WallpaperState.way)     // -1: the moon
            // another picture was chosen meanwhile: it starts over from what is shown
            Connections { target: slot; function onPathChanged() { if (slot.path && slot.path !== win.pic) { rise.stop(); over.stop(); win.p = 0; win.pic = slot.path } } }
            Image {
                id: img; anchors.fill: parent; visible: false; asynchronous: true; cache: false
                source: win.pic ? "file://" + win.pic.split("/").map(encodeURIComponent).join("/") : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(win.width * win.screen.devicePixelRatio, 0)
                onStatusChanged: { if (status === Image.Ready) rise.restart(); else if (status === Image.Error) { WallpaperState.settle(win.pic, win.screen.name, "fade"); WallpaperState.arrived(win.screen.name) } }
            }
            ShaderEffect {
                anchors.fill: parent; visible: win.p > 0
                property var source: ShaderEffectSource { sourceItem: img; hideSource: false }
                property real p: win.p
                property real aspect: width / Math.max(1, height)
                property real px: 1 / Math.max(1, height * win.screen.devicePixelRatio)
                property color glow: win.kind < 0 ? Theme.gold : Theme.starlight
                property color glow2: win.kind === 0 ? Theme.aurora : win.kind === 1 ? Theme.gold : Theme.cyan
                property real kind: win.kind
                fragmentShader: Qt.resolvedUrl(win.kind < 0 ? "../shaders/moonrise.frag.qsb" : "../shaders/wallpaper-change.frag.qsb")
            }
            NumberAnimation { id: rise; target: win; property: "p"; from: 0; to: 1; duration: Math.round(3000 / Motion._spd)
                              onFinished: { WallpaperState.settle(win.pic, win.screen.name, "none"); WallpaperState.covers(win.screen.name); over.restart() } }
            Timer { id: over; interval: 1200; onTriggered: WallpaperState.arrived(win.screen.name) }
        }
    }
}
