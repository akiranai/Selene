import ".."
import QtQuick
import QtQuick.Window

// The desktop grows dark behind a small window, and a click there sends the window away. Where one such window follows another it stays
// dark: the new one begins with a dark desktop (fall), and the old one waits (give) until the new one has drawn its first picture.
Rectangle {
    id: dusk
    required property var sheet                  // the window in front of it (Sheet.qml)
    property real kept: 0                        // 1: the window before has already made it dark
    property bool fresh: false                   // called, and nothing drawn yet
    property bool soft: false                    // the dark goes softly: sent away before the window was whole
    readonly property var kin: ["clipboard", "sigils", "notebook", "prisme"]
    readonly property bool done: sheet.p >= 1 || !sheet.shown
    signal away()
    function fall() { fresh = Motion.on && kin.indexOf(ModalState.active) >= 0; soft = false; kept = fresh ? 1 : 0 }      // before the new one is announced
    function give() { if (Motion.on && kin.indexOf(ModalState.active) >= 0) { sheet.waits = true; late.restart() } }

    onDoneChanged: if (done) { soft = sheet.p < 1; kept = 0 }
    Behavior on kept { enabled: Motion.on && dusk.soft; NumberAnimation { duration: 160 } }
    Connections { target: dusk.fresh ? dusk.Window.window : null; function onFrameSwapped() { dusk.fresh = false; ModalState.darkened() } }
    Connections { target: ModalState; function onDarkened() { dusk.sheet.waits = false } }
    Timer { id: late; interval: 300; onTriggered: dusk.sheet.waits = false }
    anchors.fill: parent
    color: Theme.tint(Theme.void_, 0.5)
    opacity: Math.max(kept, sheet.p)
    MouseArea { anchors.fill: parent; onClicked: dusk.away() }
}
