import ".."
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Whoever types right after calling a menu: the menu's window has the keyboard only a tenth of a second later, and until then the
// letters went into the program beneath (in a chat, that sends them). The bar is always there, so it takes the keyboard meanwhile
// (the grab below) and hands what is typed to the menu (ModalState.typed). The menu's window takes the keyboard from it.
Item {
    id: ear
    property var screen
    property bool on: false
    // these bring a window that takes the keyboard; Win+Tab has its own way, the journal only takes it when it is clicked
    function wanted(name) { return CarouselManager.indexOf(name) >= 0 || ["clipboard", "sigils", "notebook", "shortcuts", "vision"].indexOf(name) >= 0 }
    property string before: ""
    Connections { target: ModalState; function onActiveChanged() {
        var name = ModalState.active, fresh = ear.before === ""; ear.before = name
        ear.on = fresh && ear.wanted(name) && !!Hyprland.focusedMonitor && !!ear.screen && Hyprland.focusedMonitor.name === ear.screen.name
        if (!ear.on) { enough.stop(); return }
        ear.forceActiveFocus()          // now: Qt calls the bar's window active only after a round trip, by then the menu has the keyboard and the letters would be lost
        enough.restart()
    } }
    Timer { id: enough; interval: 700; onTriggered: ear.on = false }
    // a grab, not keyboardFocus: that counts only with the bar's next picture, and the menu's window is built before that (up to 0.25 s on a busy PC).
    // Not both: Hyprland ends the grab when the bar asks as well, a small window on its way out got the keyboard back, and after it nobody had it
    HyprlandFocusGrab { windows: [ear.QsWindow.window]; active: ear.on }
    // while a small window of the shell is open, Qt gives the focus to nobody else, and letters for a window without a focus are thrown away: so it is taken before
    Connections { target: Application; function onStateChanged() { if (Application.state !== Qt.ApplicationActive) ear.forceActiveFocus() } }
    Keys.onPressed: function(e) {
        e.accepted = true
        var c = e.text === "" ? 0 : e.text.charCodeAt(0)
        if (on && c >= 32 && c !== 127 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) ModalState.typed(e.text)
    }
}
