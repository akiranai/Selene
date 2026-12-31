import "."
import ".."   // shell-root module: resolves the Painted singleton
import Quickshell
import Quickshell.Wayland
import QtQuick

// The scene behind the menus. One window over the whole screen (on the Overlay layer, under the menus, above bar and desktop) that stays
// while one menu follows another, so nothing in it starts anew between them: the lake seen from above (MenuLake), or a picture of one's own
// (MenuPicture). It also keeps the HOUR of the night (SkyHours): every menu lives at one, and a change turns the light on to the next (half
// a second, going on from whatever is on the screen).
PanelWindow {
    id: win
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: -1
    // Overlay (not Top): the bar (BarBackdrop/Bar, on Top) would otherwise lie ABOVE it, a frosted strip across the top of every menu.
    // Made first among the windows of this layer (Later.qml), it stays below the menus. Only there while one is open; the empty
    // mask lets every click through.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:backdrop"
    mask: Region {}

    // the menu it is for (during a change already the one that comes)
    readonly property int idxActive: CarouselManager.transitioning
        ? CarouselManager.toIdx
        : CarouselManager.indexOf(ModalState.active)
    // the others that lie on it: Win+Tab, Welcome, and the map of shortcuts, which leaves the hour as it finds it
    readonly property bool auxActive: ["switcher", "welcome", "extension", "shortcuts"].indexOf(ModalState.active) >= 0
    readonly property bool active: idxActive >= 0 || CarouselManager.transitioning || auxActive

    // ── the pointer: a change of menu takes parX/parY from one window to the other and through 0, though the hand never moved. The last
    // values are held until it is over; the coming menu has by then written about the same ones again.
    property real heldParX: 0
    property real heldParY: 0
    // nightfall (the launcher's story, dusk → night): follows it live; during a change it is held. On the way TO the launcher it is night
    // at once (no dusk again), on the way out the value stays while the hour turns on.
    readonly property int launcherIdx: CarouselManager.indexOf("launcher")
    readonly property bool launcherOwns: launcherIdx >= 0 && idxActive === launcherIdx
    property real heldNightfall: 0
    function syncNightfall() {
        if (!CarouselManager.transitioning) heldNightfall = ModalState.nightfall
        else if (launcherOwns) heldNightfall = 1
    }
    onLauncherOwnsChanged: syncNightfall()
    Connections {
        target: ModalState
        function onNightfallChanged() { win.syncNightfall() }
        function onParXChanged() { if (!CarouselManager.transitioning) win.heldParX = ModalState.parX }
        function onParYChanged() { if (!CarouselManager.transitioning) win.heldParY = ModalState.parY }
    }
    Connections {
        target: CarouselManager
        function onTransitioningChanged() { if (!CarouselManager.transitioning) { win.heldParX = ModalState.parX; win.heldParY = ModalState.parY; win.syncNightfall() } }
    }

    // ── the hours of the night (SkyHours) ──
    readonly property string hourName: idxActive >= 0 ? CarouselManager.surfaces[idxActive].name
                                     : auxActive && ModalState.active !== "shortcuts" ? "switcher" : ""
    readonly property var launcherHour: SkyHours.blend(SkyHours.hour("launcher-dusk"), SkyHours.hour("launcher"), heldNightfall)
    property string hourToName: ""
    property var hourFrom: SkyHours.hour("calendar")   // what was on the screen when the turn began
    property real hourMix: 1
    readonly property var hourTo: hourToName === "" ? hourFrom : hourToName === "launcher" ? launcherHour : SkyHours.hour(hourToName)
    readonly property var hourNow: SkyHours.blend(hourFrom, hourTo, hourMix)
    NumberAnimation {
        id: hourAnim
        target: win; property: "hourMix"; from: 0; to: 1
        duration: CarouselManager.reduced ? 220 : 500
        easing.type: Easing.InOutSine            // even: OutCubic puts a quarter of the change into ~50 ms (a snap from teal to rose)
    }
    function turnTo(name) {
        if (name === "" || name === hourToName) return
        var fresh = !visible || op < 0.02
        hourFrom = hourNow
        hourToName = name
        hourAnim.stop()
        if (fresh) { hourMix = 1; return }               // opening shows the hour at once
        hourMix = 0
        hourAnim.start()
    }
    onHourNameChanged: { turnTo(hourName); if (hourName !== "") sizeOf = hourName === "overview" ? "workspaces" : hourName === "switcher" ? "power" : hourName }      // Welcome is as large as the power menu
    Component.onCompleted: turnTo(hourName)

    // ── coming and going (it stays through a change, because `active` does) ──
    property real op: active ? 1.0 : 0.0
    // the launcher's dusk is over soon: opened from nothing, the ground is there faster
    readonly property bool launcherFresh: ModalState.active === "launcher" && !CarouselManager.transitioning
    Behavior on op { enabled: Motion.on; NumberAnimation { duration: (win.active && win.launcherFresh) ? 120 : 320; easing.type: Easing.OutCubic } }
    // It stays until every menu's closing is over: gone first and called back in the middle of it, the window would come up ABOVE the menu
    // that is still there (same layer, the newest lies on top) and hide it.
    property bool lingering: false
    onActiveChanged: if (!active) lingerTimer.restart(); else lingerTimer.stop()
    Timer { id: lingerTimer; interval: Motion.on ? Motion.shutDur + Math.max(150, Motion.tail + 20) : 1; onRunningChanged: win.lingering = running }
    visible: !ModalState.torn && (active || Motion.on && (op > 0.01 || lingering || (scene && flood > 0.005)))       // without animations it goes in the same moment as the menu

    property string sizeOf: "launcher"            // the menu whose clock it is; kept while closing
    // whose scene it is, held while that one closes
    property string lastScene: ""
    readonly property string sceneOf: idxActive >= 0 || auxActive ? ModalState.active : lastScene
    onSceneOfChanged: lastScene = sceneOf
    readonly property bool bare: sceneOf === "switcher"                          // Win+Tab brings its own
    readonly property bool scene: Config.cosmicBackdrop && !bare                 // Settings, Menus: switched off it is a plain dark ground
    readonly property bool own: scene && !!picture.item && !picture.item.lost    // a picture that is gone or cannot be read: the lake
    property real flood: active ? 1 : 0
    Behavior on flood { enabled: Motion.on; NumberAnimation { duration: Motion.pace(win.active ? 950 : 640); easing.type: win.active ? Easing.OutSine : Easing.InOutSine } }
    Binding { target: Painted; property: "overMenu"; value: win.scene && win.active && win.flood >= 1 && win.screen ? win.screen.name : "" }

    property real leanX: heldParX
    property real leanY: heldParY
    Behavior on leanX { enabled: Motion.on; NumberAnimation { duration: 700; easing.type: Easing.OutSine } }
    Behavior on leanY { enabled: Motion.on; NumberAnimation { duration: 700; easing.type: Easing.OutSine } }
    property real discRadius: win.height < 2 ? 0.27 : 0.5 * 580 * Theme.discScale(win.sizeOf, win.height) / win.height       // before the first opening the window has no height yet
    Behavior on discRadius { enabled: Motion.on && win.flood > 0.12; NumberAnimation { duration: CarouselManager.styleDur; easing.type: Easing.InOutSine } }      // the calm under the clock grows with it

    Rectangle {
        anchors.fill: parent
        visible: !Config.cosmicBackdrop && !win.bare
        opacity: win.op
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.void_ }
            GradientStop { position: 1; color: Theme.midnight }
        }
    }
    Loader {
        anchors.fill: parent
        active: win.scene && !win.own && win.visible
        sourceComponent: MenuLake {
            id: water
            flood: win.flood
            running: win.flood > 0.01 && !Effects.gamesActive
            hour: win.hourNow
            leanX: win.leanX; leanY: win.leanY
            discRadius: win.discRadius
            Connections { target: ModalState; function onTouched(x, y, strength) { water.touch(x, y, strength) } }
        }
    }
    // read long before it is wanted, and kept: a large picture takes a tenth of a second
    Loader {
        id: picture
        anchors.fill: parent
        active: Config.cosmicBackdrop && Painted.menuPicture !== ""
        visible: win.own
        sourceComponent: MenuPicture {
            flood: win.flood
            hour: win.hourNow
            leanX: win.leanX; leanY: win.leanY
            discRadius: win.discRadius
        }
    }
    onVisibleChanged: if (!visible && picture.item && picture.item.lost) picture.item.again()
}
