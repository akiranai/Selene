import "."
import ".."
import Quickshell
import QtQuick
import QtQuick.Window

// A window of the shell, however small: plate, painted frame, and the one way in which all of them open and close (shaders/sheet.frag).
// The moon on its upper edge lights up, two lights run from it round the frame, the night spreads behind them with the words in it; closing
// is the same backwards. Called or sent away half way, it goes on from there. The window that holds it stays as long as `there`.
Item {
    id: sheet
    property bool shown: true
    property bool atOnce: false                          // it makes room for another window: gone without a farewell …
    property bool waits: false                           // … as soon as that one is on the screen (Dusk.qml)
    property real radius: Theme.radiusCard
    property vector4d beads: Qt.vector4d(1, 1, 1, 1)     // PanelFrame
    property real at: 0                                  // where on the upper edge its moon stands, from the middle
    property color plate: Theme.panelFill
    property color tone: "transparent"                   // PanelFrame: another light for its frame
    property real frameOpacity: 0.9
    property real room: 24                               // what may stand out over its edge while it moves
    property real zoom: 1                                // how much bigger the menu is drawn in which it stands: so its words stay sharp while it moves
    property int openMs: Math.round(Motion.summonDur * 1.6)
    property int closeMs: Math.round(Motion.eclipseDur * 1.6)
    property real p: 0                                   // 0 away .. 1 there
    readonly property bool there: shown || p > 0
    readonly property bool painted: Config.menuScene !== "nebula"
    default property alias content: body.data
    readonly property alias body: body

    onShownChanged: go()
    onWaitsChanged: if (!waits && atOnce && !shown) p = 0
    Component.onCompleted: go()
    function go() {
        move.stop(); var to = shown ? 1 : 0
        if (shown) waits = false; else if (waits) return
        if (!Motion.on || atOnce && !shown) { p = to; return }
        move.to = to; move.duration = Math.max(1, Math.abs(to - p) * (shown ? openMs : closeMs)); move.start()
    }
    NumberAnimation { id: move; target: sheet; property: "p"; easing.type: sheet.painted ? Easing.Linear : Easing.OutCubic }

    Item {
        id: lit
        x: -sheet.room; y: -sheet.room; width: sheet.width + 2 * sheet.room; height: sheet.height + 2 * sheet.room
        visible: sheet.p > 0
        opacity: sheet.painted ? 1 : sheet.p; scale: sheet.painted ? 1 : 0.96 + 0.04 * sheet.p
        layer.enabled: sheet.painted && sheet.p < 1
        layer.textureSize: sheet.zoom === 1 ? Qt.size(0, 0) : Qt.size(Math.round(width * sheet.zoom * Screen.devicePixelRatio), Math.round(height * sheet.zoom * Screen.devicePixelRatio))
        layer.effect: ShaderEffect {
            fragmentShader: Quickshell.shellPath("shaders/sheet.frag.qsb")
            property real p: sheet.p
            property real radius: sheet.radius
            property real px: 1 / Math.max(1, Screen.devicePixelRatio * sheet.zoom)
            property real marg: sheet.room
            property real at: sheet.at
            property real bead: frame.moons && sheet.beads.x > 0 ? 1 : 0
            property size size: Qt.size(width, height)
            property color ink: Qt.tint(Painted.ink, sheet.tone)
            property color light: Painted.sky[4]
            property color glass: Painted.sky[0]
        }
        Rectangle {
            x: sheet.room; y: sheet.room; width: sheet.width; height: sheet.height
            radius: sheet.radius; color: sheet.plate; border.color: Theme.panelBorder; border.width: sheet.painted ? 0 : 1
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(w) { w.accepted = true } }      // a click on the window is not one beside it
        }
        Item { id: body; x: sheet.room; y: sheet.room; width: sheet.width; height: sheet.height }
        MouseArea { x: sheet.room; y: sheet.room; width: sheet.width; height: sheet.height; visible: !sheet.shown; acceptedButtons: Qt.AllButtons }      // nothing is pressed any more once it goes
        PanelFrame { id: frame; x: sheet.room; y: sheet.room; width: sheet.width; height: sheet.height; radius: sheet.radius; beads: sheet.beads; at: sheet.at; frameOpacity: sheet.frameOpacity; tone: sheet.tone }
    }
}
