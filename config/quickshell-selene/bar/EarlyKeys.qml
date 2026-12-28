import ".."
import Quickshell.Hyprland
import QtQuick

// Whoever types right after calling a menu: the menu's window has the keyboard only a tenth of a second later, and until then the
// letters went into the program beneath (in a chat, that sends them). The bar is always there, so it takes the keyboard meanwhile
// (Bar.qml: keyboardFocus) and hands what is typed to the menu (ModalState.typed). The menu's window takes the keyboard from it.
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
    Keys.onPressed: function(e) {
        e.accepted = true
        var c = e.text === "" ? 0 : e.text.charCodeAt(0)
        if (on && c >= 32 && c !== 127 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) ModalState.typed(e.text)
    }
}
