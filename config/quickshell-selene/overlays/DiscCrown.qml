import "."
import ".."   // shell-root module — Config / Motion from any subdir
import Quickshell
import QtQuick
import QtQuick.Window

// DiscCrown — the clock of a menu, child of its DiscVeil and below the things on it: the painted clock (DialFace) and the little moon
// standing at this menu's hour, launcher at 12 o'clock and every next one 40° further (9 menus = one turn of the night). The launcher puts
// a sun and a moon of its own in here (`four`, SunMoon).
Item {
    id: root
    property var host                        // the menu's DiscVeil: its name, size, how far it is open, whether one menu changes into another
    property real discSize: 520
    property real open: prog                 // how far the clock is open, if not as far as the menu
    readonly property real prog: host.prog
    readonly property real zoom: host.zoom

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
    transform: Translate { x: Dial.leanX * root.zoom; y: Dial.leanY * root.zoom }

    DialFace {
        id: face
        menu: root.host.menu; discSize: root.discSize; zoom: root.zoom; shrink: root.shrink; dpr: root.Window.window ? root.Screen.devicePixelRatio : 1
        open: Math.min(1, root.open * 1.02); choice: root.choice; hub: root.plate > 0 ? 0 : root.hub; plate: root.plate; wheels: root.wheels
        clockHand: root.clockHand; marks: root.marks; jewel: root.jewel; letters: root.letters; lettersUp: root.lettersUp; four: root.four; moon: root.four ? 1 : 0.8
        running: root.host.shown
    }

    // the moons of the clock wax while it is drawn: they are ready when the light runs out from the middle
    readonly property real wax: { var t = Math.max(0, Math.min(1, (face.intro - 0.03) / 0.55)); return !Motion.on ? 1 : t * t * (3 - 2 * t) }
    readonly property real u: size / 520
    readonly property real orbitR: (258 + 50) * u
    readonly property real angle: (lamp - 90) * Math.PI / 180
    readonly property real fade: { var t = Math.max(0, Math.min(1, prog / 0.45)); return t * t * (3 - 2 * t) }

    MoonWidget {      // while menus change it stays, if both have it
        readonly property real on: Dial.on ? Dial.jewel : root.jewel ? 1 : 0
        visible: on > 0; opacity: on; bezel: 1; glow: false; size: 89 * root.u; anchors.centerIn: parent; rise: root.wax
    }
    ShaderEffect {    // silver dust goes round it. Its clock is the menus' own, so it goes on from one menu to the next
        readonly property real on: Dial.on ? Dial.jewel : root.jewel ? 1 : 0
        visible: on > 0 && Motion.on; opacity: on; anchors.fill: parent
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
        visible: !root.four; bezel: 2; glow: false
        size: 31.2 * root.u * (Dial.on ? Dial.moon : 0.8) / 0.8
        x: root.width / 2 + Math.cos(root.angle) * root.orbitR - size / 2
        y: root.height / 2 + Math.sin(root.angle) * root.orbitR - size / 2
        opacity: face.holds ? root.fade : 0; rise: root.wax
    }
    Item { id: more; anchors.fill: parent }
}
