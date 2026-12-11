import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Prisme — screen colour eyedropper. `prisme pick` IPC runs slurp+grim+magick to grab a
// pixel, then shows a card with the hex / RGB / HSL + actions: copy, or set as the Selene
// accent (which cascades to every app via apply-palette.sh). Esc closes.
PanelWindow {
    id: root
    // hold the window through the fade-out (visible: shown alone hard-popped the card)
    property bool closing: false
    visible: shown || closing
    onShownChanged: { if (shown) { closeHold.stop(); closing = false } else { closing = true; closeHold.restart() } }
    Timer { id: closeHold; interval: 220; onTriggered: root.closing = false }
    property bool shown: false
    property string hex: "#000000"
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:prisme"

    IpcHandler {
        target: "prisme"
        function pick(): void { root.startPick() }       // grab a pixel then show the card
        function toggle(): void { root.shown ? root.close() : root.startPick() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "prisme" && root.shown) root.close()
        }
    }
    // surface hidden while slurp runs; needs the full grim+slurp+magick pipeline
    function startPick() { if (!shown && Config.has("grim") && Config.has("slurp") && Config.has("magick")) pickProc.running = true }
    function show() { ModalState.requestOpen("prisme"); shown = true; card.forceActiveFocus() }
    function close() { ModalState.released("prisme"); shown = false }
    function copyHex() { Quickshell.execDetached(["wl-copy", root.hex]); close() }
    function setAccent() {
        Config.accent = root.hex; Config.save()
        Quickshell.execDetached([Quickshell.shellPath("scripts/apply-palette.sh")])   // cascade
        close()
    }

    // grab a pixel: slurp point → grim 1x1 → magick → #hex
    property Process pickProc: Process {
        command: ["bash", "-c", "grim -g \"$(slurp -p)\" - | magick - txt:- 2>/dev/null | grep -m1 -oiE '#[0-9A-F]{6}'"]
        property string buf: ""
        stdout: SplitParser { onRead: function(l) { pickProc.buf += l.trim() } }
        onExited: {
            var h = pickProc.buf.trim(); pickProc.buf = ""
            if (/^#[0-9A-Fa-f]{6}$/.test(h)) { root.hex = h.toUpperCase(); root.show() }
        }
    }

    // hex → "r, g, b" and "h°, s%, l%"
    function rgbStr(h) {
        var r = parseInt(h.substr(1,2),16), g = parseInt(h.substr(3,2),16), b = parseInt(h.substr(5,2),16)
        return r + ", " + g + ", " + b
    }
    function hslStr(h) {
        var r = parseInt(h.substr(1,2),16)/255, g = parseInt(h.substr(3,2),16)/255, b = parseInt(h.substr(5,2),16)/255
        var mx = Math.max(r,g,b), mn = Math.min(r,g,b), d = mx-mn, l = (mx+mn)/2, s = 0, hh = 0
        if (d !== 0) {
            s = d / (1 - Math.abs(2*l - 1))
            if (mx === r) hh = ((g-b)/d) % 6
            else if (mx === g) hh = (b-r)/d + 2
            else hh = (r-g)/d + 4
            hh *= 60; if (hh < 0) hh += 360
        }
        return Math.round(hh) + "°, " + Math.round(s*100) + "%, " + Math.round(l*100) + "%"
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.024, 0.031, 0.094, 0.45)
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 360; height: 300; radius: 18
        color: Theme.tint(Theme.midnight, 0.95)
        border.color: Theme.panelBorder; border.width: 1
        focus: true
        scale: root.shown ? 1 : 0.94
        opacity: root.shown ? 1 : 0
        Behavior on scale   { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }
        PanelDecor { anchors.fill: parent }   // decor pack corner filigrees (was a bare rectangle)
        Keys.onPressed: function(e) {
            if (e.key === Qt.Key_Escape) { root.close(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.copyHex(); e.accepted = true }
            else if (e.key === Qt.Key_A) { root.setAccent(); e.accepted = true }
        }

        Column {
            anchors.fill: parent; anchors.margins: 20; spacing: 14

            Text { text: "◈ " + Config.t("prisme.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(18); font.weight: Theme.serifTitleWeight }

            Row {
                spacing: 14
                Rectangle {
                    id: pickSwatch
                    width: 72; height: 72; radius: 14; color: root.hex
                    border.color: Qt.rgba(1,1,1,0.25); border.width: 1
                    // the freshly-picked colour lands with a pop
                    Connections { target: root; function onShownChanged() { if (root.shown && Motion.on) swatchPop.restart() } }
                    SequentialAnimation { id: swatchPop
                        NumberAnimation { target: pickSwatch; property: "scale"; from: 0.6; to: 1.12; duration: 160; easing.type: Easing.OutCubic }
                        NumberAnimation { target: pickSwatch; property: "scale"; to: 1.0; duration: 200; easing.type: Easing.OutBack }
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Text { text: root.hex; color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(18); font.weight: Font.Bold }
                    Text { text: Config.t("prisme.rgbLabel") + root.rgbStr(root.hex); color: Theme.tint(Theme.moonstone, 0.6); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
                    Text { text: Config.t("prisme.hslLabel") + root.hslStr(root.hex); color: Theme.tint(Theme.moonstone, 0.6); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(10) }
                }
            }

            Row {
                spacing: 10
                component Btn: Rectangle {
                    property string label: ""; property bool primary: false
                    signal act()
                    width: 150; height: 40; radius: 10
                    color: primary ? Qt.rgba(Theme.accent.r,Theme.accent.g,Theme.accent.b,0.18) : Qt.rgba(0.024,0.031,0.094,0.6)
                    border.color: primary ? Theme.accent : Theme.panelBorder; border.width: 1
                    Text { anchors.centerIn: parent; text: label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.act() }
                }
                Btn { label: Config.t("prisme.copyBtn"); onAct: root.copyHex() }
                Btn { label: Config.t("prisme.accentBtn"); primary: true; onAct: root.setAccent() }
            }

            Text {
                text: Config.t("prisme.accentHint")
                color: Theme.tint(Theme.moonstone, 0.4); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(10)
            }
        }
    }
}
