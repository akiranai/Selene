import "."
import ".."
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../capture-logic.js" as Logic

// Capture — the selector. One window per screen shows the frozen picture; drag for an area, click
// for the window under the pointer, Enter for the whole screen. Right-click opens the ring of modes
// around the pointer.
Variants {
    id: root
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        readonly property string file: CaptureState.files[modelData.name] || ""
        visible: CaptureState.selecting && file !== ""
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "selene:capture"
        WlrLayershell.keyboardFocus: visible && modelData.name === CaptureState.focused ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        readonly property var area: ({ name: modelData.name, x: modelData.x, y: modelData.y, w: width, h: height, k: still.sourceSize.width > 0 && width > 0 ? still.sourceSize.width / width : 1 })
        readonly property bool colour: CaptureState.mode === "colour"
        // where the pointer is on this screen; -1: it is on another one
        property real px: -1
        property real py: -1
        property var drag: null
        readonly property var target: colour || ring.shown || px < 0 && !drag ? null
            : drag && Logic.isDrag(drag) ? drag : Logic.clickTarget(CaptureState.mode, px, py, area, CaptureState.windows)
        property real fade: 0
        onVisibleChanged: {
            drag = null; ring.shown = false; px = -1; aimed = false
            if (!visible) return
            var c = CaptureState.pointer; if (c && c.x >= modelData.x && c.x < modelData.x + modelData.width && c.y >= modelData.y && c.y < modelData.y + modelData.height) { py = c.y - modelData.y; px = c.x - modelData.x }
            if (Motion.on) fadeIn.restart(); else fade = 1
            keys.forceActiveFocus()
        }
        function at(x, y) { py = y; px = x; CaptureState.over = modelData.name }
        function whole() { CaptureState.take({ x: 0, y: 0, w: width, h: height }, area) }
        Connections { target: CaptureState; function onWhole(name) { if (name === win.modelData.name) win.whole() } }
        NumberAnimation { id: fadeIn; target: win; property: "fade"; from: 0; to: 1; duration: Theme.durFast; easing.type: Easing.OutCubic }

        Image { id: still; anchors.fill: parent; source: win.file ? "file://" + win.file : ""; cache: false; smooth: false }

        // ── what will be taken stays bright: it glides from window to window, and follows the hand at once ──
        property bool aimed: false
        property real hx: 0
        property real hy: 0
        property real hw: 0
        property real hh: 0
        property bool gliding: false
        onTargetChanged: {
            if (!target) { aimed = false; return }
            gliding = Motion.on && aimed && !drag && fade === 1; aimed = true
            hx = target.x; hy = target.y; hw = target.w; hh = target.h
        }
        component Glide: NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        Behavior on hx { enabled: win.gliding; Glide {} }
        Behavior on hy { enabled: win.gliding; Glide {} }
        Behavior on hw { enabled: win.gliding; Glide {} }
        Behavior on hh { enabled: win.gliding; Glide {} }
        property real aim: aimed ? 1 : 0
        Behavior on aim { enabled: Motion.on; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        component Shade: Rectangle { color: Theme.tint(Theme.void_, 0.52); opacity: win.colour && !ring.shown ? 0 : win.fade; Behavior on opacity { enabled: Motion.on && win.fade === 1; NumberAnimation { duration: 120 } } }
        Shade { width: parent.width; height: win.hy }
        Shade { y: win.hy; width: win.hx; height: win.hh }
        Shade { x: win.hx + win.hw; y: win.hy; width: parent.width - x; height: win.hh }
        Shade { y: win.hy + win.hh; width: parent.width; height: parent.height - y }
        Item { x: win.hx; y: win.hy; width: win.hw; height: win.hh; opacity: 1 - win.aim; visible: opacity > 0; Shade { anchors.fill: parent } }

        // a fine line round it, a dark hair outside: it is seen on white pages too
        Item {
            id: frame
            x: win.hx; y: win.hy; width: win.hw; height: win.hh
            opacity: win.fade * win.aim; visible: opacity > 0
            Rectangle { anchors { fill: parent; margins: -1 } color: "transparent"; border.color: Theme.tint(Theme.void_, 0.55); border.width: 1 }
            Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.gold; border.width: 1.5; antialiasing: true }
            Repeater {
                model: 4
                Rectangle { required property int index; x: (index % 2) * frame.width - 3.5; y: (index > 1 ? 1 : 0) * frame.height - 3.5; width: 7; height: 7; radius: 3.5; color: Theme.gold; border.color: Theme.tint(Theme.void_, 0.75); border.width: 1 }
            }
        }
        component Label: Rectangle {              // words on somebody else's picture need a ground of their own
            radius: height / 2; antialiasing: true; color: Theme.panelFill; border.color: Theme.tint(Theme.gold, 0.25); border.width: 1
        }
        // its size in real pixels, inside the frame when there is no room below, and never under the words at the foot
        Label {
            readonly property var p: Logic.pixels({ x: win.hx, y: win.hy, w: win.hw, h: win.hh }, win.area.k)
            readonly property real below: frame.y + frame.height + height + 16 < parent.height ? frame.y + frame.height + 10 : frame.y + frame.height - height - 12
            readonly property bool hidden: x < hint.x + hint.width + 12 && x + width > hint.x - 12 && below + height > hint.y - 8
            opacity: frame.opacity; visible: frame.visible
            width: sizeText.implicitWidth + 20; height: sizeText.implicitHeight + 8
            x: Math.round(Math.max(6, Math.min(parent.width - width - 6, frame.x + frame.width / 2 - width / 2)))
            y: Math.round(hidden ? hint.y - height - 10 : below)
            Text { textFormat: Text.PlainText; id: sizeText; anchors.centerIn: parent; text: parent.p.w + " × " + parent.p.h; color: Theme.moonstone; font.family: Theme.fontMono; font.features: ({ "tnum": 1 }); font.pixelSize: Theme.textSM }
        }

        // colour: the pixels under the pointer, enlarged
        Item {
            id: lens
            readonly property int cell: 12
            visible: win.colour && win.px >= 0 && !ring.shown; opacity: win.fade
            width: 11 * cell; height: width
            x: win.px + 24 + width > parent.width ? win.px - width - 24 : win.px + 24
            y: win.py + 24 + height > parent.height ? win.py - height - 24 : win.py + 24
            ClippingRectangle {
                anchors.fill: parent; radius: width / 2; color: Theme.void_
                ShaderEffectSource {
                    anchors.fill: parent; smooth: false; hideSource: false
                    sourceItem: still
                    sourceRect: Qt.rect(Math.floor(win.px) - 5, Math.floor(win.py) - 5, 11, 11)
                    textureSize: Qt.size(Math.round(11 * win.area.k), Math.round(11 * win.area.k))
                }
            }
            Rectangle { anchors.centerIn: parent; width: lens.cell + 2; height: width; color: "transparent"; border.color: Theme.tint(Theme.void_, 0.8); border.width: 1 }
            Rectangle { anchors.centerIn: parent; width: lens.cell; height: width; color: "transparent"; border.color: Theme.gold; border.width: 1.5 }
            Rectangle { anchors { fill: parent; margins: -3 } radius: width / 2; antialiasing: true; color: "transparent"; border.color: Theme.panelFill; border.width: 4 }
            Rectangle { anchors.fill: parent; radius: width / 2; antialiasing: true; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.8); border.width: 1 }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: ring.shown ? Qt.ArrowCursor : Qt.CrossCursor
            property point from
            property bool taken: false            // this press closed the ring, it chooses nothing
            onExited: if (!pressed) win.px = -1
            onPressed: function(e) {
                taken = ring.shown || e.button === Qt.RightButton
                if (e.button === Qt.RightButton) { ring.toggle(e.x, e.y); return }
                if (ring.shown) { ring.shown = false; return }
                from = Qt.point(e.x, e.y); win.at(e.x, e.y)
            }
            onPositionChanged: function(e) {
                win.at(e.x, e.y)
                if (pressedButtons & Qt.LeftButton && !taken && !win.colour) win.drag = Logic.rect(from.x, from.y, e.x, e.y, win.width, win.height)
            }
            onReleased: function(e) {
                if (e.button !== Qt.LeftButton || taken) return
                if (win.colour) CaptureState.take({ x: Math.floor(e.x), y: Math.floor(e.y), w: 1, h: 1 }, win.area)
                else if (win.target) CaptureState.take(win.target, win.area)
            }
        }

        // ── the ring of modes: a round window with six seats ──
        Sheet {
            id: ring
            property real cx: 0
            property real cy: 0
            property string hot: ""               // the seat under the mouse
            shown: false; openMs: 340; closeMs: 180
            function toggle(mx, my) {
                shown = !shown; hot = ""
                if (shown) { cx = Math.round(Math.max(138, Math.min(win.width - 138, mx))); cy = Math.round(Math.max(138, Math.min(win.height - 138, my))) }
            }
            width: 252; height: 252; x: cx - 126; y: cy - 126; radius: 126; beads: Qt.vector4d(0, 0, 0, 0)
            frameOpacity: painted ? 0.9 : 0       // the older frames have corners
            Text { textFormat: Text.PlainText
                anchors.centerIn: parent; width: 88; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                text: Config.t("capture.mode-" + (ring.hot || CaptureState.mode))
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(13); font.weight: Theme.serifTitleWeight
            }
            MouseArea { anchors.centerIn: parent; width: 88; height: 64; cursorShape: Qt.BlankCursor; onClicked: ring.shown = false }      // the ring opens round the pointer, which would lie on its words
            Repeater {
                model: CaptureState.modes
                HouseMoon {
                    id: orb
                    required property var modelData
                    required property int index
                    readonly property real a: -Math.PI / 2 + index * Math.PI / 3
                    x: 126 + Math.cos(a) * 82 - width / 2; y: 126 + Math.sin(a) * 82 - height / 2
                    radius: 21; glyph: String.fromCodePoint(modelData.cp); outward: 60 * index
                    chosen: (ring.hot || CaptureState.mode) === modelData.key
                    MouseArea {
                        anchors.centerIn: parent; width: 48; height: 48; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: if (containsMouse) ring.hot = orb.modelData.key; else if (ring.hot === orb.modelData.key) ring.hot = ""
                        onClicked: { CaptureState.mode = orb.modelData.key; ring.shown = false }
                    }
                }
            }
        }

        // what one can do; it leaves when the hand comes near
        Label {
            id: hint
            readonly property bool away: win.px >= x - 40 && win.px <= x + width + 40 && win.py >= y - 40 || !!win.drag && win.drag.y + win.drag.h > y - 20
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
            width: hints.implicitWidth + 36; height: hints.implicitHeight + 16
            opacity: CaptureState.over === win.modelData.name && !away ? win.fade : 0; visible: opacity > 0
            Behavior on opacity { enabled: Motion.on && win.fade === 1; NumberAnimation { duration: 140 } }
            Row {
                id: hints
                anchors.centerIn: parent; spacing: 9
                Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: String.fromCodePoint(CaptureState.modes.find(function(m) { return m.key === CaptureState.mode }).cp); color: Theme.gold; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(14) }
                Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: Config.t("capture.mode-" + CaptureState.mode); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.DemiBold }
                Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; leftPadding: 8; text: Config.t(win.colour ? "capture.hintColour" : CaptureState.mode === "monitor" ? "capture.hintMonitor" : "capture.hint"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
            }
        }

        Item {
            id: keys
            focus: true
            function turn(d) {
                var n = CaptureState.modes.length, i = CaptureState.modes.findIndex(function(m) { return m.key === CaptureState.mode })
                CaptureState.mode = CaptureState.modes[(i + d + n) % n].key; ring.hot = ""
            }
            Keys.onPressed: function(e) {
                var k = e.key; e.accepted = true
                if (k === Qt.Key_Escape) { if (ring.shown) ring.shown = false; else CaptureState.cancel() }
                else if (k === Qt.Key_Tab || ring.shown && (k === Qt.Key_Right || k === Qt.Key_Down)) turn(1)
                else if (k === Qt.Key_Backtab || ring.shown && (k === Qt.Key_Left || k === Qt.Key_Up)) turn(-1)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (ring.shown) ring.shown = false; else if (!win.colour) CaptureState.whole(CaptureState.over) }
            }
        }
    }
}
