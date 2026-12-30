//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick
// Only Later.qml needs these three. But the library of a module is woken on the main thread, and whoever reads Later.qml would have to wait for that
// until the bar is built.
import QtQuick.Window
import Qt5Compat.GraphicalEffects
import Qt5Compat.GraphicalEffects.private

// The shell starts in two steps. First what one sees of it: the wallpaper and the bar. Everything that waits for a call (menus, lock,
// settings ...) stands in Later.qml. A thread of its own reads that while the bar is built, about half a second, and then it is built too.
ShellRoot {
    id: root
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Item {
                required property var modelData
                // BarBackdrop before Bar → same Top layer, stacks behind the Bar content.
                BarBackdrop { screen: modelData; bar: topBar }
                Bar         { id: topBar; screen: modelData }
            }
        }
    }

    property Component panes: Component { BarPanes {} }      // never built here: a Loader in Bar.qml fetches it. Named, it is read along with the bar and need not wait behind Later.qml
    PaintedWallpapers {}     // the ones Selene paints itself
    NotificationLayer {}     // from the first moment: what is sent while nobody takes it is lost, or it wakes another program (mako), which then keeps getting all of them

    // ── live-wallpaper lifecycle: hotplug re-apply + crash/orphan watchdog ──────────────────
    readonly property string wpScriptsDir: Quickshell.env("HOME") + "/.config/hypr/scripts/"
    // monitor added/removed → re-apply (awww needs a beat to register the new output) + reconcile
    Connections {
        target: Quickshell
        function onScreensChanged() { hotplugTimer.restart() }
    }
    Timer {
        id: hotplugTimer; interval: 1500
        onTriggered: {
            Quickshell.execDetached([wpScriptsDir +"apply-wallpapers.sh"])
            Quickshell.execDetached([wpScriptsDir +"live-wallpaper-watchdog.sh"])
        }
    }
    // periodic reconcile: restart a crashed renderer, reap orphans on disconnected outputs.
    // (A power-saver-stopped renderer is still a live process, so the watchdog won't fight it.)
    Timer {
        interval: 20000; repeat: true
        running: Config.liveWallpaperEnabled && !Effects.gamesActive && Object.values(Config.wallpapersByScreen || {}).some(WallpaperState.live)      // no screen wears one: nothing to look after
        onTriggered: Quickshell.execDetached([wpScriptsDir +"live-wallpaper-watchdog.sh"])
    }

    // bundled title face (OFL, assets/fonts/OFL.txt) — Theme.fontSerif "DM Serif Display"
    // otherwise falls back silently on systems without it installed
    FontLoader { source: Qt.resolvedUrl("assets/fonts/DMSerifDisplay-Regular.ttf") }
    FontLoader { source: Qt.resolvedUrl("assets/fonts/DMSerifDisplay-Italic.ttf") }
    FontLoader { source: Qt.resolvedUrl("assets/fonts/DMSans.ttf") }
    FontLoader { source: Qt.resolvedUrl("assets/fonts/SpaceGrotesk.ttf") }

    // A call that comes before the rest is built (a menu, or the lock) would be lost. It waits here and is made once more then. The last one
    // counts, but none takes the place of the lock.
    Variants {
        model: ["lock", "launcher", "switcher", "console", "calendar", "overview", "settings", "shortcuts", "astrolabe", "skychart", "meteore",
                "vision", "sigils", "prisme", "clipboard", "notebook", "power"]
        Scope {
            id: door
            required property string modelData
            IpcHandler {
                target: door.modelData; enabled: !later.there
                function toggle(): void { later.keep(target, "toggle") }
                function pick(): void { later.keep(target, "pick") }
                function lock(): void { later.keep(target, "lock") }
                function now(): void { later.keep(target, "now") }
            }
        }
    }

    PersistentProperties { id: kept; reloadableId: "later"; property bool again: false; onReloaded: again = true }      // there was a shell before this one, and only its files have changed

    // Last in here: Qt works out the last object first, so the thread is at work before the bar is built.
    QtObject {
        id: later
        readonly property bool start: Date.now() - Quickshell.launchTime < 10000      // else files of the shell have changed while it runs
        property bool there: false
        property var call: null
        function keep(name, what) { if (!call || call[0] !== "lock" || what === "now") call = [name, what] }
        property Component all: start ? Qt.createComponent("Later.qml", Component.Asynchronous) : null
        onAllChanged: if (all && all.status === Component.Loading) all.statusChanged.connect(build); else if (all) Qt.callLater(build)
        function build() {
            there = all.status === Component.Ready
            if (!there || !all.createObject(root)) {
                console.error("Failed to load configuration\n" + all.errorString())
                if (start && !kept.again) { Qt.exit(-1); return }      // as with a fault in this file
                Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Selene", "Later.qml", all.errorString()])      // Quickshell has only looked at this file and says that all went well
                var lock = Qt.createComponent("overlays/LockScreen.qml")      // no menu until the file is whole again, but the screen can be locked
                there = lock.status === Component.Ready; if (there) lock.createObject(root)
            }
            if (start) ModalState.dawn++      // building holds all movements for a moment, so the bar awakens only now
            if (there && call) Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call"].concat(call))
        }
    }
    // an update writes its files one after the other: not before it is through
    Timer { running: !later.start; interval: 1500; onRunningChanged: if (running) ModalState.dawn++; onTriggered: later.all = Qt.createComponent("Later.qml", Component.Asynchronous) }
}
