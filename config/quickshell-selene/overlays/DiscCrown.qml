import "."
import ".."   // shell-root module — Config / Motion from any subdir
import Quickshell
import QtQuick
import QtQuick.Window

// DiscCrown — the clock of a disc, child of the menu's DiscVeil and below the things on it. On the lake: the painted clock (DialFace)
// and the little moon standing at this menu's hour, launcher at 12 o'clock and every next one 40° further (9 menus = one turn of the
// night). In the nebula: the engraved outer ring (dial-ring-outer, the same baked art as DialRings) and the moon. Decor packs override
// either slot by file name. The launcher puts its own rings, sun and moon in here (`four`).
Item {
    id: root
    property var host                        // the menu's DiscVeil: its name, size, how far it is open, whether one menu changes into another
    property real discSize: 520
    property real open: prog                 // how far the clock is open, if not as far as the menu
    readonly property real prog: host.prog
    readonly property real zoom: host.zoom

    readonly property bool lake: Config.menuScene !== "nebula"
    property real choice: -1                 // degrees from the top, clockwise; < 0 nothing chosen
    property real hub: 46
    property real plate: 0
    property real wheels: 1
    property bool clockHand: true
    property bool marks: true
    property bool four: false
    property bool jewel: false               // tonight's moon in the middle
    property int letters: 0
    property real lettersUp: 1               // 0 while other words take their place
    readonly property real size: face.size
    readonly property real lamp: face.lamp
    readonly property bool holds: face.holds
    default property alias extra: more.data

    anchors.centerIn: parent
    width: discSize; height: discSize
    opacity: Math.max(0, Math.min(1, prog)) * host.dial
    // opening it settles gently, closing it falls together; while menus change it holds still (Dial has its size)
    readonly property real shrink: Dial.on && (CarouselManager.styled || !host.closing) ? 1 : (0.94 + prog * 0.06) * Motion.grow(prog, host.closing)
    scale: zoom * shrink
    transform: [
        Translate { x: Dial.leanX * root.zoom; y: Dial.leanY * root.zoom },
        Rotation { origin.x: root.width / 2; origin.y: root.height / 2; axis { x: 0; y: 1; z: 0 } angle: CarouselManager.lake ? 0 : root.host.tilt }
    ]

    DialFace {
        id: face
        visible: root.lake; menu: root.host.menu; discSize: root.discSize; zoom: root.zoom; shrink: root.shrink; dpr: root.Window.window ? root.Screen.devicePixelRatio : 1
        open: Math.min(1, root.open * 1.02); choice: root.choice; hub: root.plate > 0 ? 0 : root.hub; plate: root.plate; wheels: root.wheels
        clockHand: root.clockHand; marks: root.marks; jewel: root.jewel; letters: root.letters; lettersUp: root.lettersUp; four: root.four; moon: root.four ? 1 : 0.8
        running: root.host.shown
    }

    // the moons of the clock wax while it is drawn: they are ready when the light runs out from the middle
    readonly property real wax: { var t = Math.max(0, Math.min(1, (face.intro - 0.03) / 0.55)); return !root.lake || !Motion.on ? 1 : t * t * (3 - 2 * t) }
    readonly property real u: size / 520
    readonly property real orbitR: (258 + 50) * u
    readonly property real angle: (lamp - 90) * Math.PI / 180
    readonly property real fade: { var t = Math.max(0, Math.min(1, prog / 0.45)); return t * t * (3 - 2 * t) }

    function slot(name) { return Config.decorUrl(name) || Config.assetUrl("ui/" + name + ".png") }
    function bundled(name) { return "file://" + Quickshell.shellPath("assets/ui/" + name + ".png") }
    Connections {
        target: Config
        function onAssetVersionChanged() { ring.useBundled = false; moon.useBundled = false }
        function onDecorFilesChanged()   { ring.useBundled = false; moon.useBundled = false }
    }

    Image {
        id: ring
        anchors.centerIn: parent
        width: 580 * root.u; height: width
        property bool useBundled: false
        source: root.lake || root.four ? "" : useBundled ? root.bundled("dial-ring-outer") : root.slot("dial-ring-outer")
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(1160, 1160)
        smooth: true; mipmap: true; asynchronous: true
        visible: !root.lake && !root.four
        opacity: root.fade
    }
    Image {
        id: moon
        visible: !root.four && !small.visible
        width: 96 * root.u * (Dial.on ? Dial.moon : 0.8); height: width
        x: root.width / 2 + Math.cos(root.angle) * root.orbitR - width / 2
        y: root.height / 2 + Math.sin(root.angle) * root.orbitR - height / 2
        property bool useBundled: false
        source: useBundled ? root.bundled("glyph-moon") : root.slot("glyph-moon")
        onStatusChanged: if (status === Image.Error && !useBundled) useBundled = true
        sourceSize: Qt.size(192, 192)
        smooth: true; mipmap: true; asynchronous: true
        opacity: face.holds ? root.fade : 0
    }
    MoonWidget {      // while menus change it stays, if both have it
        readonly property real on: Dial.on ? Dial.jewel : root.jewel ? 1 : 0
        visible: on > 0; opacity: on; bezel: 1; glow: false; size: 89 * root.u; anchors.centerIn: parent; rise: root.wax
    }
    ShaderEffect {    // silver dust goes round it. Its clock is the menus' own, so it goes on from one menu to the next
        readonly property real on: Dial.on ? Dial.jewel : root.jewel ? 1 : 0
        visible: root.lake && on > 0 && Motion.on; opacity: on; anchors.fill: parent
        mesh: GridMesh { resolution: Qt.size(448, 1) }
        vertexShader: Quickshell.shellPath("shaders/moon-dust.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/moon-dust.frag.qsb")
        property real way: 47 * root.u
        property real there: Math.max(0, Math.min(1, (face.intro - 0.55) / 0.45))
        property real phase: Painted.moon
        property real time: Motion.clockTime
        property real cols: 448
        property point mid: Qt.point(width / 2, height / 2)
        property color ink: Painted.ink
        property color light: Painted.tones[2]
    }
    MoonWidget {
        id: small
        visible: root.lake && !root.four && !Config.decorUrl("glyph-moon"); bezel: 2; glow: false
        size: 31.2 * root.u * (Dial.on ? Dial.moon : 0.8) / 0.8
        x: root.width / 2 + Math.cos(root.angle) * root.orbitR - size / 2
        y: root.height / 2 + Math.sin(root.angle) * root.orbitR - size / 2
        opacity: face.holds ? root.fade : 0; rise: root.wax
    }
    Item { id: more; anchors.fill: parent }
}
