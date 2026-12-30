import "."
import ".."
import Quickshell
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// The login corner of the painted lock screen: the portrait in a wreath of twigs that weaves itself, one twig that
// grows out of it, and a blossom for every letter typed.
// It only draws. The keys go to the one hidden password field in LockContent; this knows how
// many letters there are, never which.
Item {
    id: root
    property bool lean: false        // the scene behind is in its light drawing: move with its time only
    property real beat: 0
    property bool awake: true        // false: the screen is dark
    property int letters: 0
    property string name: ""
    property url faceSource
    property string status: ""
    property bool failed: false
    property bool caps: false
    property string layout: ""       // the keyboard layout that is on ("be", "us intl"), when there is more than one

    readonly property color soft: Qt.alpha(Painted.tones[2], 0.85)
    readonly property int below: 26  // room for the tag of the layout: what hangs out of the item is missing in the picture of the farewell
    width: 430; height: 156 + below

    // one loose petal
    readonly property string petal: "M0,0 C-3,-1.8 -5.6,-5.6 -4.2,-9 C-3.2,-11.2 -1.3,-11.3 0,-9.7 C1.3,-11.3 3.2,-11.2 4.2,-9 C5.6,-5.6 3,-1.8 0,0 Z"

    // a refusal colours the wood and the words, softly like everything here
    property real blush: failed ? 1 : 0
    Behavior on blush { enabled: Motion.on; NumberAnimation { duration: 200 } }
    function flush(c) { return Qt.tint(c, Qt.alpha(Theme.rose, blush)) }

    // words that change: the old ones go, then the new ones come
    component Words: Text {
        id: words
        property string want
        property real full: 1
        property real lit: 1
        textFormat: Text.PlainText; visible: text !== ""; opacity: full * lit
        property bool there: false        // its first words simply stand there
        Component.onCompleted: { text = want; there = true }
        onWantChanged: if (!there) text = want; else if (Motion.on) turn.restart(); else { turn.stop(); text = want; lit = 1 }
        SequentialAnimation { id: turn
            NumberAnimation { target: words; property: "lit"; to: 0; duration: words.text === "" ? 0 : 90; easing.type: Easing.InOutSine }
            ScriptAction { script: words.text = words.want }
            NumberAnimation { target: words; property: "lit"; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    // one entry per letter, so that a new one leaves the others alone; a letter taken away keeps its entry, its blossom has to fade
    ListModel { id: marks }
    property int shown: 0
    function sync() {
        for (var i = shown - 1; i >= letters; i--) blooms.itemAt(i).go()
        for (i = shown; i < letters; i++) if (i < marks.count) blooms.itemAt(i).come(); else marks.append({})
        shown = letters
    }
    onLettersChanged: sync()
    Component.onCompleted: sync()

    // ── the portrait ──
    Item {
        id: portrait
        opacity: Math.min(1, branch.wound * 1.6)       // appears while its frame grows
        readonly property real d: 88
        width: d; height: d
        x: root.width - 78 - d / 2
        y: (root.height - root.below - d) / 2
        // without a picture: the first letter of the name on the night
        Rectangle { anchors.fill: parent; radius: width / 2; color: Painted.sky[1]
            Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: face.status !== Image.Ready; text: root.name.charAt(0).toUpperCase()
                   color: Painted.warm; font.family: Theme.fontSerif; font.pixelSize: portrait.d * 0.46 } }
        Image { id: face; anchors.fill: parent; source: root.faceSource; fillMode: Image.PreserveAspectCrop; smooth: true; visible: false
                sourceSize.height: Math.ceil(portrait.d * 1.5) }
        Rectangle { id: round; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
        MultiEffect { anchors.fill: parent; visible: face.status === Image.Ready; source: face; maskEnabled: true; maskSource: round; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    }

    // ── the name ──
    Text { textFormat: Text.PlainText
        id: who
        text: root.name; color: Painted.warm; font.family: Theme.fontSans; font.weight: Font.DemiBold
        font.pixelSize: Theme.cfs(22)
        x: branch.cx - 82 - width
        y: 24
    }

    // ── the wreath and the twig ──
    Item {
        id: branch
        anchors.fill: parent
        // Seen from the middle of the portrait; `wood` is the middle of the loose one, wreath end first.
        readonly property real cx: portrait.x + portrait.d / 2
        readonly property real cy: portrait.y + portrait.d / 2
        readonly property var wood: [[-13.1, 47.1], [-22.3, 45.6], [-31.7, 44.8], [-41.1, 44.2], [-50.5, 43.8], [-60.2, 46.0], [-70.0, 48.8], [-79.3, 48.6], [-88.5, 47.3], [-97.5, 43.6], [-106.6, 40.6], [-115.8, 38.5], [-125.0, 36.2], [-134.3, 34.8], [-143.6, 34.0], [-153.0, 33.0], [-162.3, 30.6], [-171.6, 26.8], [-181.0, 25.1], [-190.5, 27.4], [-199.9, 29.6], [-209.2, 31.5], [-218.6, 33.0], [-227.9, 35.0], [-237.2, 36.3], [-246.6, 35.5], [-256.0, 35.5], [-265.4, 36.1], [-274.8, 36.0], [-284.2, 35.0]]
        function at(t) { const u = Math.max(0, Math.min(0.9999, t)) * (wood.length - 1), i = Math.floor(u), f = u - i, a = wood[i], b = wood[i + 1]; return Qt.point(cx + a[0] + (b[0] - a[0]) * f, cy + a[1] + (b[1] - a[1]) * f) }
        readonly property real len: 270
        // growing: first the wreath winds itself round the portrait, then the twig runs out. Whoever types already
        // does not wait for it.
        property real wound: Motion.on ? 0 : 1
        property real grown: Motion.on ? 0 : 1
        property real sway: 0
        ParallelAnimation { id: growth; running: Motion.on && !Painted.closing
            NumberAnimation { target: branch; property: "wound"; from: 0; to: 1; duration: 2100; easing.type: Easing.InOutSine }
            SequentialAnimation {
                PauseAnimation { duration: 1250 }
                NumberAnimation { target: branch; property: "grown"; from: 0; to: 1; duration: 2700; easing.type: Easing.InOutQuad } }
        }
        ParallelAnimation { id: hurry
            NumberAnimation { target: branch; property: "wound"; to: 1; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: branch; property: "grown"; to: 1; duration: 380; easing.type: Easing.OutCubic } }
        Connections { target: root; function onLettersChanged() { if (growth.running) { growth.stop(); hurry.restart() } } }
        // a light wind, stronger towards the tip; the blossoms ride on it
        // the light drawing (PaintedNight.lean): about the same wind, read from the time of the scene
        readonly property real swing: root.lean ? 2.3 * Math.sin(root.beat * 1.32) + 0.7 * Math.sin(root.beat * 0.66 + 0.6) : sway
        SequentialAnimation on sway { running: root.visible && Motion.on && !root.lean && root.awake; loops: Animation.Infinite
            NumberAnimation { to: 3.2; duration: 2600; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1.6; duration: 2300; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.8; duration: 1900; easing.type: Easing.InOutSine }
            NumberAnimation { to: -2.6; duration: 2700; easing.type: Easing.InOutSine } }
        Timer { running: branch.grown > 0.1 && branch.grown < 0.97; interval: 90; repeat: true
            onTriggered: { const t = (branch.grown * 352 - 74) / 278; if (t > 0) { const p = branch.at(t); air.puff(p.x, p.y - 26 * (1 - t), 0, 1) } } }          // gold dust at the growing tip

        readonly property color cBark: Painted.sky[0]
        readonly property color cMid: Qt.tint(Painted.sky[1], Qt.alpha(Painted.warm, 0.42))
        readonly property color cLight: root.flush(Painted.warm)
        Image { id: blossomPicture; visible: false; source: Quickshell.shellPath("assets/painted/lock-blossom.png"); smooth: true; mipmap: true }
        Image { id: twigB; visible: false; source: Quickshell.shellPath("assets/painted/lock-twig-b.png"); smooth: true; mipmap: true }
        Image { id: twigC; visible: false; source: Quickshell.shellPath("assets/painted/lock-twig-c.png"); smooth: true; mipmap: true }
        Image { id: twigPicture; visible: false; source: Quickshell.shellPath("assets/painted/lock-twig.png"); smooth: true; mipmap: true }
        ShaderEffect {      // the portrait lies deeper than the wood
            x: branch.cx - 50; y: branch.cy - 50; width: 100; height: 100
            property real grown: branch.wound
            property color bark: branch.cBark
            fragmentShader: Quickshell.shellPath("shaders/lock-hollow.frag.qsb")
        }
        LockLayout { x: branch.cx; y: branch.cy; want: root.layout; there: branch.wound > 0.6; light: branch.cLight }
        // the wreath is nothing but these twigs: each starts somewhere else, one after the other, half of them the other
        // way round, and each first throws its shadow on the ones below
        Repeater { model: 18
            ShaderEffect {
                required property int index
                readonly property int k: index >> 1
                anchors.fill: parent
                mesh: GridMesh { resolution: Qt.size(90, 2) }
                property var source: [twigPicture, twigB, twigC][k % 3]
                property real grown: { const g = Math.max(0, Math.min(1, (branch.wound - k * 0.045) / 0.64)); return 1 - (1 - g) * (1 - g) }
                property real sway: 0
                property real shade: index % 2 ? 0 : 1
                property point middle: Qt.point(branch.cx, branch.cy)
                property vector4d weave: Qt.vector4d(0.5 + k * 2.39996, k % 2 ? -1 : 1, k * 1.7, [0.74, 0.58, 0.66, 0.50, 0.70, 0.54, 0.62, 0.46, 0.56][k])
                property color bark: branch.cBark
                property color mid: branch.cMid
                property color light: branch.cLight
                vertexShader: Quickshell.shellPath("shaders/lock-grow.vert.qsb")
                fragmentShader: Quickshell.shellPath("shaders/lock-wood.frag.qsb")
            }
        }
        // fine side shoots, when the wreath is nearly woven; the wind moves them too
        Repeater { model: 9
            ShaderEffect {
                required property int index
                visible: index !== 4 || root.layout === ""       // there hangs the tag
                anchors.fill: parent
                mesh: GridMesh { resolution: Qt.size(24, 2) }
                property var source: [twigC, twigPicture][index % 2]
                property real grown: { const g = Math.max(0, Math.min(1, (branch.wound - 0.42 - index * 0.022) / 0.38)); return 1 - (1 - g) * (1 - g) }
                property real sway: branch.swing
                property real shade: 0
                property point middle: Qt.point(branch.cx, branch.cy)
                property vector4d weave: Qt.vector4d([-1.35, -0.75, -0.1, 0.55, 1.05, 2.75, 3.35, 3.95, -1.9][index], index % 3 === 1 ? -2 : 2, index * 2.1, [0.62, 0.56, 0.54, 0.58, 0.50, 0.52, 0.56, 0.58, 0.60][index])
                property color bark: branch.cBark
                property color mid: branch.cMid
                property color light: branch.cLight
                vertexShader: Quickshell.shellPath("shaders/lock-grow.vert.qsb")
                fragmentShader: Quickshell.shellPath("shaders/lock-wood.frag.qsb")
            }
        }
        Repeater { model: 2       // the shadow it throws on the wreath, then the twig
            ShaderEffect {
                required property int index
                anchors.fill: parent
                mesh: GridMesh { resolution: Qt.size(140, 2) }
                property var source: twigPicture
                property real grown: branch.grown
                property real sway: branch.swing
                property real shade: index ? 0 : 1
                property vector4d weave
                property point middle: Qt.point(branch.cx, branch.cy)
                property color bark: branch.cBark
                property color mid: branch.cMid
                property color light: branch.cLight
                vertexShader: Quickshell.shellPath("shaders/lock-grow.vert.qsb")
                fragmentShader: Quickshell.shellPath("shaders/lock-wood.frag.qsb")
            }
        }
        Text { x: who.x + who.width - width; y: 57; opacity: root.letters || root.status !== "" || root.caps ? 0 : 1; text: Config.t("lock.placeholder")
            color: root.soft; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14)
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } } }
        Repeater {
            id: blooms
            model: marks
            Item {
                id: bloom
                required property int index
                // every letter has its own place and size and keeps them, however many follow: twelve big blossoms along
                // the wood, then smaller ones here and there in the gaps behind them, then buds further out
                readonly property int row: index < 12 ? 0 : index < 24 ? 1 : 2
                readonly property int slot: row === 0 ? index : row === 1 ? (index * 5) % 12 : (index * 7) % 17
                readonly property bool behind: row > 0
                readonly property real t: (row === 0 ? 22 + slot * 21 : row === 1 ? 32 + slot * 20.5 : 27 + slot * 14 + (index % 3) * 2) / branch.len
                readonly property real aside: row === 0 ? [-6, 5, -3, 6][index % 4]
                                            : row === 1 ? [15, -16, 17, -14][slot % 4] : [-21, 22, -24, 20, 25][slot % 5]
                readonly property real size: row === 0 ? 1 : row === 1 ? 0.70 + (slot % 3) * 0.05 : 0.46 + (slot % 4) * 0.04
                readonly property point spot: branch.at(t)
                z: -row
                x: spot.x; y: spot.y + aside + (opacity ? branch.swing * t * t : 0)
                opacity: 0
                Component.onCompleted: come()
                function come() {
                    air.puff(x, y, 2, 3)
                    if (!Motion.on) opacity = 1; else if (opacity < 0.05) { fade.stop(); opacity = 1; opens.restart() } else { fade.to = 1; fade.restart() }
                }
                // it fades while its petals blow away
                function go() { air.puff(x, y, root.letters ? 4 : 2, 1); if (Motion.on) { fade.to = 0; fade.restart() } else opacity = 0 }
                NumberAnimation { id: fade; target: bloom; property: "opacity"; duration: 180; easing.type: Easing.InOutSine }
                Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: Painted.warm; opacity: bloom.behind ? 0 : 0.08 }
                // its shadow on the ones behind it
                Rectangle { x: -width / 2 + 0.8; y: -height / 2 + 1.8; width: 25 * bloom.size; height: width; radius: width / 2; color: Painted.sky[0]; opacity: 0.30 }
                Item {
                    rotation: (bloom.index * 67) % 72; scale: (0.92 + (bloom.index * 37 % 22) / 100) * bloom.size
                    ShaderEffect {
                        x: -14.5; y: -14.5; width: 29; height: 29
                        property var source: blossomPicture
                        property color bark: Painted.tones[1]
                        property color mid: Painted.tones[2]
                        property color light: bloom.behind ? Qt.tint("white", Qt.alpha(Painted.tones[1], bloom.row === 1 ? 0.40 : 0.52)) : "white"
                        fragmentShader: Quickshell.shellPath("shaders/lock-blossom.frag.qsb")
                    }
                    Repeater { model: 5       // stamens
                        Item { required property int index; rotation: index * 72 + 36
                            Rectangle { x: -0.35; y: -4.6; width: 0.7; height: 4.6; color: Theme.gold; opacity: 0.8 }
                            Rectangle { x: -0.9; y: -5.6; width: 1.8; height: 1.8; radius: 0.9; color: Theme.gold } } }
                    Rectangle { x: -1.5; y: -1.5; width: 3; height: 3; radius: 1.5; color: Theme.gold }
                }
                ParallelAnimation { id: opens
                    NumberAnimation { target: bloom; property: "scale"; from: 0.1; to: 1; duration: 420; easing.type: Easing.OutBack }
                    NumberAnimation { target: bloom; property: "rotation"; from: -70; to: 0; duration: 520; easing.type: Easing.OutCubic } }
            }
        }
    }

    // ── in the air: petals and gold dust that let go, and a little pollen that is always there ──
    Item {
        id: air
        property int next: 0
        function puff(x, y, petals, dust) {
            if (!Motion.on || !root.visible) return
            for (var i = 0; i < petals + dust; i++) { var s = specks.itemAt(next); next = (next + 1) % specks.count; if (s) s.fly(x, y, i < petals) }
        }
        Repeater {
            id: specks
            model: 48
            Item {
                id: speck
                property real p: 1
                property bool leaf: false
                property real x0; property real y0; property real dx; property real up; property real fall; property real sway; property real spin; property real big: 1
                function fly(px, py, isPetal) {
                    leaf = isPetal; x0 = px + (Math.random() - 0.5) * 10; y0 = py + (Math.random() - 0.5) * 8
                    dx = isPetal ? -20 - Math.random() * 70 : (Math.random() - 0.5) * 60; up = 8 + Math.random() * (isPetal ? 22 : 34)
                    fall = isPetal ? 50 + Math.random() * 45 : 4; sway = 4 + Math.random() * 9; spin = (Math.random() - 0.5) * 620; big = 0.55 + Math.random() * 0.5
                    go.duration = isPetal ? 1900 + Math.random() * 1300 : 800 + Math.random() * 900; go.restart()
                }
                NumberAnimation { id: go; target: speck; property: "p"; from: 0; to: 1 }
                visible: p < 1
                x: x0 + dx * (1 - (1 - p) * (1 - p)) + sway * Math.sin(p * 7 + spin); y: y0 - up * Math.sin(Math.min(1, p * 1.6) * Math.PI / 2) + fall * p * p
                opacity: Math.min(1, p * 12) * (1 - p) * (leaf ? 1.5 : 1.3)
                Shape { visible: speck.leaf; preferredRendererType: Shape.CurveRenderer; scale: speck.big; rotation: speck.spin * speck.p; transformOrigin: Item.TopLeft
                    transform: Scale { yScale: 0.35 + 0.65 * Math.abs(Math.cos(speck.p * 6 + speck.spin)) }       // tumbling
                    ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: Theme.moonstone; PathSvg { path: root.petal } } }
                Rectangle { visible: !speck.leaf; x: -3.5; y: -3.5; width: 7; height: 7; radius: 3.5; color: Theme.gold; opacity: 0.22 }
                Rectangle { visible: !speck.leaf; x: -1.1; y: -1.1; width: 2.2; height: 2.2; radius: 1.1; color: Painted.warm }
            }
        }
        Repeater {
            model: Motion.on ? 9 : 0
            Item {
                id: mote
                required property int index
                property real p: 0
                NumberAnimation on p { running: root.visible && !root.lean && root.awake; from: 0; to: 1; duration: 5200 + mote.index * 730; loops: Animation.Infinite }
                readonly property real q: ((root.lean ? root.beat / (5.2 + index * 0.73) : p) + index * 0.37) % 1
                x: branch.cx + 40 - 330 * ((index * 0.618) % 1) + 12 * Math.sin(q * 6.283 + index); y: 122 - 62 * q + (index * 17) % 22
                opacity: 0.75 * Math.sin(q * Math.PI)
                Rectangle { x: -3; y: -3; width: 6; height: 6; radius: 3; color: Theme.gold; opacity: 0.2 }
                Rectangle { x: -0.9; y: -0.9; width: 1.8; height: 1.8; radius: 0.9; color: Painted.warm }
            }
        }
    }

    // ── messages, under it all: nothing moves for them. One line, a second one would lie on the blossoms ──
    Words {
        x: who.x + who.width - width; y: 58
        want: [root.caps ? Config.t("lock.caps") : "", root.status].filter(Boolean).join("   ·   ")
        color: root.flush(root.caps ? Theme.gold : root.soft); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
    }
}
