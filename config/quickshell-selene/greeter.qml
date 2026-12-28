import "."
import "overlays"
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import QtQuick

// Selene login screen — the lock screen's nebula, chibi, clock and gold password dock, run by
// greetd (Quickshell 0.3's Greetd service) inside a minimal Hyprland (scripts/greeter/).
// Not loaded by shell.qml: started as `qs -p <selene>/greeter.qml` by the greeter session.
//   Enter logs in · Tab / Shift+Tab switch account · Esc / Ctrl+U clear.
// Env: SELENE_GREETER_USER (preselected account), SELENE_GREETER_SESSION (command, default
// start-hyprland). The greeter runs as greetd's own user: it never reads a user's home;
// install-greeter.sh gives it one of its own, with the language and the look.
ShellRoot {
    id: root

    FontLoader { source: Qt.resolvedUrl("assets/fonts/DMSerifDisplay-Regular.ttf") }
    FontLoader { source: Qt.resolvedUrl("assets/fonts/DMSans.ttf") }
    FontLoader { source: Qt.resolvedUrl("assets/fonts/SpaceGrotesk.ttf") }

    // ── accounts: regular users from /etc/passwd (uid 1000–59999 with a login shell) ──
    property var users: []
    property int userIndex: 0
    readonly property string user: users.length ? users[userIndex] : ""
    FileView {
        path: "/etc/passwd"
        onLoaded: {
            var out = []
            var lines = text().split("\n")
            for (var i = 0; i < lines.length; i++) {
                var f = lines[i].split(":")
                if (f.length < 7) continue
                var uid = parseInt(f[2])
                if (uid >= 1000 && uid < 60000 && !/(nologin|false)$/.test(f[6])) out.push(f[0])
            }
            root.users = out
            var want = Quickshell.env("SELENE_GREETER_USER") || ""
            var at = out.indexOf(want)
            root.userIndex = at >= 0 ? at : 0
        }
    }
    function cycleUser(step) {
        if (users.length < 2 || busy) return
        userIndex = (userIndex + step + users.length) % users.length
        status = ""; failed = false
    }

    // ── greetd conversation ──
    property string status: ""
    property bool failed: false
    property bool unlocking: false
    property bool busy: false
    property string _pending: ""
    signal cleared()

    // preview: run inside a normal session (no greetd socket) to look at it; Ctrl+Q quits
    readonly property bool preview: !Greetd.available

    function login(pw) {
        if (preview) { status = Config.t("greeter.preview"); failed = true; cleared(); return }
        if (busy || unlocking || user === "" || pw === "") return
        busy = true; failed = false; status = Config.t("greeter.signingIn")
        _pending = pw
        Greetd.createSession(user)
    }
    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) { Greetd.respond(root._pending); root._pending = "" }
            else { if (error) root.status = message; Greetd.respond("") }
        }
        function onAuthFailure(message) {
            root._pending = ""; root.busy = false; root.failed = true
            root.status = Config.t("lock.wrong")
            root.cleared()
        }
        function onError(error) {
            root._pending = ""; root.busy = false; root.failed = true
            root.status = error
            root.cleared()
        }
        function onReadyToLaunch() {
            root.status = ""
            root.unlocking = true          // the lock screen's dawn/unlock bloom
            launchTimer.start()
        }
    }
    Timer {
        id: launchTimer; interval: 900
        onTriggered: {
            var cmd = (Quickshell.env("SELENE_GREETER_SESSION") || "start-hyprland").split(" ")
            // what a display manager would set; without it the session has no type or desktop name
            Greetd.launch(cmd, ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=Hyprland", "XDG_SESSION_DESKTOP=Hyprland"], true)
        }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool primary: modelData === Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: Theme.void_
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "selene:greeter"
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Loader {
                id: face
                anchors.fill: parent
                Keys.onPressed: function(e) {   // keys the password field doesn't take bubble up here
                    if (root.preview && e.key === Qt.Key_Q && (e.modifiers & Qt.ControlModifier)) Qt.quit()
                }
                source: Qt.resolvedUrl("overlays/LockContent.qml")
                onLoaded: {
                    item.unlocking  = Qt.binding(function() { return root.unlocking })
                    item.status     = Qt.binding(function() { return root.status })
                    item.failed     = Qt.binding(function() { return root.failed })
                    item.userName   = Qt.binding(function() { return root.user })
                    item.faceSource = Qt.binding(function() { return "file:///var/lib/AccountsService/icons/" + root.user })
                    item.hintText   = Qt.binding(function() {
                        return root.preview ? Config.t("greeter.previewHint")
                             : root.users.length > 1 ? Config.t("greeter.hintMulti") : Config.t("lock.hint")
                    })
                    item.submitted.connect(function() { root.login(item.password) })
                    item.userCycle.connect(function(step) { root.cycleUser(step); item.clearField() })
                    if (win.primary) item.focusField()
                }
            }
            Connections {
                target: root
                function onCleared() { if (face.item) { face.item.clearField(); face.item.doShake() } }
            }
        }
    }
}
