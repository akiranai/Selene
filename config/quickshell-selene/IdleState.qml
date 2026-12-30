pragma Singleton
import QtQuick
import "."

// Idle / screensaver state (§4.14). hypridle calls `qs ipc -c selene call idle enter`
// after the idle timeout and `idle exit` on resume (see Later.qml IpcHandler). Any input
// over the screensaver also exits immediately. The per-monitor IdleScreensaver scene binds
// its visibility to `active`.
QtObject {
    id: idle
    property bool active: false
    // The first moments: the desktop is still to be seen while the scene comes over it (IdleScreensaver: 2.4 s at most), so the wallpaper
    // goes on. Told to rest at once, it stood still for a third of a second before anything came.
    property bool coming: false
    onActiveChanged: { coming = active; if (active) _come.restart(); else _come.stop() }
    property Timer _come: Timer { interval: 3000; onTriggered: idle.coming = false }
    // preview: entered from the Settings test pill — mouse MOTION does not exit
    // (click / wheel still do), so the user can look around the scene
    property bool preview: false
    // switched off in the settings: then the bar and the wallpaper do not go to sleep either
    function enter()        { if (Config.screensaver) active = true }
    function enterPreview() { if (Config.screensaver) { preview = true; active = true } }
    function exit()         { active = false; preview = false }
    property bool whole: false        // the painted night is there with everything in it: the lock takes it over as it is (Painted.same)
}
