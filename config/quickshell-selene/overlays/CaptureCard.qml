import "."
import ".."
import "../capture-logic.js" as Logic
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

// What the capture tool brought back: a picture, a film, a text, a code, a colourless "it did not work". A card like those of the
// notifications, at the lower right. The light round its seat is the time it still stays; it stands still while the mouse is on it. A code
// to scan stays until it is sent away. While a menu is open it waits, as they do. It never takes the keyboard.
PanelWindow {
    id: root
    readonly property var none: ({ kind: "", path: "", text: "", name: "" })
    property var d: none                          // what stands on it
    readonly property string kind: d.kind
    readonly property bool sticky: kind === "code"
    readonly property bool file: kind === "picture" || kind === "video"
    readonly property bool words: kind === "text" || kind === "qr"
    readonly property bool asked: CaptureState.result !== null && ["", "capture", "capture-editor"].indexOf(ModalState.active) >= 0
    readonly property color hue: Theme.hue(kind === "error" ? "rose" : "gold")
    property bool open: false                     // asked for, and its picture is loaded
    property bool copied: false
    visible: sheet.there || ghost.on
    onVisibleChanged: CaptureState.card = visible
    color: "transparent"
    anchors { bottom: true; right: true }
    implicitWidth: sheet.width + 48; implicitHeight: 640
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:capture-card"
    mask: Region { item: sheet }

    function say(r) { copied = r.kind === "picture" || r.kind === "text" || r.kind === "qr"; rest = 1; d = Object.assign({}, none, r) }
    function look() { open = asked && pic.status !== Image.Loading }
    onAskedChanged: look()
    Connections {
        target: CaptureState
        function onResultChanged() {
            var r = CaptureState.result; if (!r) return
            if (sheet.there && root.open && Motion.on) { turn.restart(); return }
            if (!sheet.there) { var m = Hyprland.focusedMonitor; root.screen = Quickshell.screens.find(function(s) { return m && s.name === m.name }) || Quickshell.screens[0]; hand.reset(); root.minded = false }
            turn.stop(); page.opacity = 1; page.come = 0; root.say(r); root.look()
        }
        function onClearChanged() { if (CaptureState.clear) ghost.begin() }       // a new picture is taken: it is gone before, and its window a moment later
    }
    Pause { id: ghost; interval: 150 }
    CaptureMarks {}                               // and what is being filmed just now
    SequentialAnimation {                         // another result: the old words leave, the new ones come
        id: turn
        NumberAnimation { target: page; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InOutSine }
        ScriptAction { script: { if (CaptureState.result) root.say(CaptureState.result); page.come = 14 } }
        ParallelAnimation {
            NumberAnimation { target: page; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: page; property: "come"; to: 0; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    // ── its time ──
    property real rest: 1
    property bool minded: false                   // the mouse is on it by intention
    PointerSense { id: hand }
    Timer {
        interval: 40; repeat: true; running: root.open && !root.sticky && !root.minded && !Motion.covered
        onTriggered: { root.rest -= interval / (8000 * Config.notifScale); if (root.rest <= 0) CaptureState.result = null }
    }

    function run(a) { Quickshell.execDetached(a) }
    function shut() { CaptureState.result = null }
    function copy() {
        if (words) run(["wl-copy", "--", d.text]); else if (kind === "picture") run(["bash", CaptureState.script, "file", d.path])
        else run(["wl-copy", "-t", "text/uri-list", "file://" + CaptureState.safe(d.path)])      // the film itself, to put it into a chat or a folder
        copied = true; rest = 1
    }

    Sheet {
        id: sheet
        shown: root.open; atOnce: CaptureState.clear
        width: 350; height: page.implicitHeight
        x: root.width - width - 24; y: root.height - height - 24
        radius: Theme.radiusCard; beads: Qt.vector4d(0, 0, 0, 0)
        tone: root.kind === "error" ? Theme.tint(root.hue, 0.55) : "transparent"
        Behavior on height { enabled: Motion.on && sheet.p === 1; SmoothedAnimation { duration: Motion.pace(220); velocity: -1 } }
        HoverHandler { id: hover; onHoveredChanged: if (!hovered) root.minded = false; onPointChanged: if (hovered && hand.moved(sheet, point.position.x, point.position.y)) root.minded = true }

        Item { anchors { fill: parent; margins: 6 } clip: true       // while the card grows, nothing stands out of it
        Column {
            id: page
            property real come: 0
            x: -6; y: come - 6; width: sheet.width; topPadding: 13; bottomPadding: 16; spacing: 11
            Item {
                width: parent.width; height: Math.max(58, head.implicitHeight + 10)
                HouseMoon {
                    id: seat
                    x: 12; anchors.verticalCenter: parent.verticalCenter; radius: 18; accent: Theme.tint(root.hue, 0.75); ink: Qt.tint(defaultInk, Theme.tint(root.hue, 0.45))
                    glyph: String.fromCodePoint(({ picture: 0xe3b4, video: 0xe04b, text: 0xe262, qr: 0xef6b, code: 0xe00a })[root.kind] || 0xe645)
                    NoteTime { visible: !root.sticky; radius: seat.radius; rest: root.rest; ink: seat.defaultInk; light: root.hue }
                }
                Column {
                    id: head
                    x: 80; width: parent.width - x - 16; anchors.verticalCenter: seat.verticalCenter; spacing: 2
                    Text { textFormat: Text.PlainText
                        width: parent.width - 26; elide: Text.ElideRight
                        text: root.kind === "" ? "" : Config.t("capture.done-" + root.kind).toUpperCase(); color: Qt.tint(Theme.moonstone, Theme.tint(root.hue, 0.70))
                        font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.DemiBold; font.letterSpacing: 0.8
                    }
                    Text { textFormat: Text.PlainText
                        visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: root.kind === "error" ? 4 : root.sticky ? 2 : 1; elide: root.kind === "video" ? Text.ElideMiddle : Text.ElideRight
                        text: root.kind === "error" ? root.d.text : root.sticky ? root.d.name || Config.t("capture.scan") : root.copied ? Config.t("capture.copied") : Logic.leaf(root.d.path)
                        color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: root.kind === "error" ? Font.Normal : Font.DemiBold
                    }
                    Text { textFormat: Text.PlainText
                        visible: text !== ""; width: parent.width; elide: Text.ElideMiddle
                        text: root.file && root.copied ? Logic.leaf(root.d.path) : ""
                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                    }
                }
                Text { x: parent.width - width - 16; y: head.y; text: "✕"; color: closing.containsMouse ? Theme.gold : Theme.textSecondary; font.pixelSize: Theme.cfs(12)
                       MouseArea { id: closing; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shut() } }
            }
            ClippingRectangle {                   // the picture, never larger than it is; or the code, on its white ground
                id: box
                readonly property real most: root.sticky ? width : 200
                readonly property real scaled: pic.implicitWidth > 0 ? Math.min(1, width / pic.implicitWidth, most / pic.implicitHeight) : 1
                visible: root.kind === "picture" || root.sticky
                x: 16; width: parent.width - 32; height: root.sticky ? width : Math.round(Math.max(48, Math.min(most, pic.implicitHeight * scaled)))
                radius: Theme.radiusSm; color: Theme.tint(Theme.void_, 0.7)
                Image {
                    id: pic
                    anchors.centerIn: parent; width: root.sticky ? box.width : implicitWidth * box.scaled; height: root.sticky ? box.height : implicitHeight * box.scaled
                    asynchronous: true; cache: false; smooth: !root.sticky; mipmap: !root.sticky
                    source: root.kind === "picture" || root.sticky ? "file://" + CaptureState.safe(root.d.path) : ""; sourceSize.width: root.sticky ? 0 : 640
                    onStatusChanged: if (!root.open) root.look()
                }
                Rectangle { anchors.fill: parent; radius: box.radius; color: "transparent"; border.color: Theme.gold; border.width: 1; opacity: draw.containsMouse ? 0.9 : 0; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } } }
                MouseArea { id: draw; anchors.fill: parent; enabled: root.kind === "picture"; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: root.edit() }
            }
            Text { textFormat: Text.PlainText
                visible: root.words; x: 16; width: parent.width - 32
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 9; elide: Text.ElideRight
                text: root.words ? root.d.text.replace(/\n\s*\n/g, "\n") : ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
            }
            Flow {
                visible: root.file || root.words; x: 16; width: parent.width - 32; spacing: 6
                id: acts
                component Act: SelButton { size: 22 }
                readonly property string url: root.kind === "qr" ? Logic.link(root.d.text) : ""
                Act { visible: acts.url !== ""; on: true; label: Config.t("capture.openLink"); onAct: { root.run(["xdg-open", acts.url]); root.shut() } }
                Act { label: Config.t("capture.copy"); onAct: root.copy() }
                Act { visible: root.kind === "picture"; label: Config.t("capture.edit"); onAct: root.edit() }
                Act { visible: root.file; label: Config.t("capture.show"); onAct: { root.run(["xdg-open", root.d.path.replace(/\/[^\/]*$/, "")]); root.shut() } }
                Act { visible: root.words; label: Config.t("capture.toCode"); onAct: CaptureState.share(root.d.text) }
                Act { visible: root.file; tint: Theme.rose; label: Config.t("capture.delete"); onAct: { root.run(["gio", "trash", "--", root.d.path]); root.shut() } }
            }
        }
        }
    }
    function edit() { CaptureState.edit(d.path); shut() }
}
