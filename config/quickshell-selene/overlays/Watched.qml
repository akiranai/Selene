import QtQuick

// Does anybody see this window? For a dark screen the compositor asks for no more pictures, and Qt then drives all animations by a timer instead: on a locked
// desktop the whole night, for nobody. So every five seconds this wants one picture; if it has not come five seconds later, none will. The next picture that is
// drawn, whenever that is, opens the eyes again.
//   Watched { id: eyes }      running: ... && eyes.open
Item {
    id: root
    property bool open: true
    property bool _asked: false
    Timer {
        interval: 5000; repeat: true; running: true
        onTriggered: { if (root._asked) root.open = false; root._asked = true; if (root.Window.window) root.Window.window.update() }
    }
    Connections { target: root.Window.window; enabled: root._asked; function onAfterAnimating() { root._asked = false; root.open = true } }
}
