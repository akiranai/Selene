import ".."
import Quickshell
import QtQuick

// Which keyboard layout is on, where there is more than one: a paper tag like the slips of the weather, tied to the wreath with a thread
// (LockLogin). For another layout it turns round once on its thread and comes back with the other letters.
// Its place is the middle of the wreath. It hangs still at the lower right, where nothing that is typed or said gets to.
Item {
    id: root
    property string want             // "be", with a variant "us intl"; "" none
    property bool there: false       // the wreath is woven far enough to hang it on
    property color light             // of the wood: a refusal tints the paper too
    property string word: ""         // what stands on it
    property real turned: 0          // degrees round its thread
    readonly property string code: word.split(" ")[0].toUpperCase()
    readonly property string kind: word.split(" ").slice(1).join(" ")
    readonly property bool wide: word.length > 2       // a second size for longer names, on the same knot
    opacity: there && want !== "" ? 1 : 0; visible: opacity > 0
    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 420; easing.type: Easing.InOutSine } }
    Component.onCompleted: write()
    onWantChanged: write()
    function write() {
        if (want === "" || want === word || turn.running) return
        if (Motion.on && visible) turn.start(); else word = want
    }
    SequentialAnimation { id: turn
        NumberAnimation { target: root; property: "turned"; from: 0; to: 90; duration: 220; easing.type: Easing.InSine }
        ScriptAction { script: if (root.want !== "") root.word = root.want }      // edge on: nobody sees it change
        NumberAnimation { target: root; property: "turned"; to: 270; duration: 280 }
        NumberAnimation { target: root; property: "turned"; to: 366; duration: 240; easing.type: Easing.OutSine }
        NumberAnimation { target: root; property: "turned"; to: 360; duration: 260; easing.type: Easing.InOutSine }
        onFinished: root.write()     // changed again meanwhile
    }
    Rectangle { x: 32.4; y: 37; width: 1.2; height: 20; antialiasing: true; color: Qt.alpha(Painted.tones[2], 0.75) }
    Rectangle { x: 30.6; y: 35.4; width: 4.8; height: 3.4; radius: 1.7; antialiasing: true; color: Qt.alpha(Painted.tones[2], 0.8) }      // the knot
    Image { id: art; visible: false; source: Quickshell.shellPath("assets/painted/lock-slip.png"); mipmap: true }
    Item {
        id: tag
        x: 33 - width / 2; y: 48; width: root.wide ? 70 : 42; height: 58      // 4 of room all round: hung a little askew, its edges stay smooth
        rotation: -3; transformOrigin: Item.Top
        transform: Rotation { origin.x: tag.width / 2; axis { x: 0; y: 1; z: 0 } angle: root.turned }
        layer.enabled: true; layer.smooth: true; layer.mipmap: true; layer.textureSize: Qt.size(width * 3, height * 3)
        Rectangle { x: 6; y: 8; width: parent.width - 10; height: 46; radius: 2; color: Painted.sky[0]; opacity: 0.35 }      // its shadow on the water
        ShaderEffect {
            anchors.fill: parent; anchors.margins: 4; anchors.bottomMargin: 6
            fragmentShader: Quickshell.shellPath("shaders/lock-slip.frag.qsb")
            property var paper: art
            property real phase: 0.5
            property real turn: Math.sin(root.turned * Math.PI / 180)
            property real kind: 0
            property real inkR: 0.19
            property real inkY: 9            // no moon on this one
            property size size: Qt.size(width, height)
            property color shade: Painted.tones[0]
            property color mid: Painted.tones[1]
            property color light: Qt.tint(Painted.tones[2], Qt.alpha(root.light, 0.35))
        }
        component Ink: Text {
            textFormat: Text.PlainText; visible: root.turned < 90 || root.turned > 270      // its back is empty
            anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            color: Painted.tones[0]; font.family: Theme.fontSerif; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 9
        }
        Ink { text: root.code; width: parent.width - (root.wide ? 24 : 14); font.pixelSize: 19; y: root.kind ? 9 : 17; height: 26 }
        Ink { text: root.kind; width: parent.width - 19; font.pixelSize: 12; y: 31; height: 18 }
    }
}
