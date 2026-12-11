pragma Singleton
import QtQuick

// Idle / screensaver state (§4.14). hypridle calls `qs ipc -c selene call idle enter`
// after the idle timeout and `idle exit` on resume (see shell.qml IpcHandler). Any input
// over the screensaver also exits immediately. The per-monitor IdleScreensaver scene binds
// its visibility to `active`.
QtObject {
    property bool active: false
    // preview: entered from the Settings test pill — mouse MOTION does not exit
    // (click / wheel still do), so the user can look around the scene
    property bool preview: false
    function enter()        { active = true }
    function enterPreview() { preview = true; active = true }
    function exit()         { active = false; preview = false }
}
