import "."
import ".."   // shell-root module: SlowPhase
import Quickshell
import Quickshell.Wayland
import QtQuick

// Frosted backdrop for the top bar's 30px strip. A SEPARATE layer surface from Bar.qml
// so it can be fully blurred (selene:barbg) WITHOUT frosting the moon pendant's
// transparent zone below the strip (that was the old "halo bubble"). This surface is
// exactly the strip height — no transparent zone — so blurring the whole thing is safe.
//
// Stacking: same layer (Top, above windows) as Bar, but instantiated BEFORE Bar in
// shell.qml so it sits behind the Bar content. exclusiveZone = -1 → it sits at the very
// top and reserves nothing; Bar keeps the single barHeight reservation.
//
// While the bar stands on its three panes this surface is empty and lets every click through. It is
// not closed: opened again it would lie above the signs.
PanelWindow {
    id: barbg
    property var bar: null                               // its Bar
    readonly property int lift: bar ? bar.lift : 0       // so far the strip is drawn up behind the edge of the screen
    readonly property bool gone: lift >= Theme.barHeight
    // See Bar.qml — never re-declare 'screen' here; shell.qml writes PanelWindow.screen.
    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "selene:barbg"
    // ext-background-effect: the whole 30px strip frosts (formerly a selene:barbg layer rule)
    BackgroundEffect.blurRegion: gone ? null : frost
    readonly property Region frost: Region { item: strip }
    mask: gone ? nothing : null
    readonly property Region nothing: Region {}

    // Translucent fill → the selene:barbg blur rule turns this into frosted glass.
    // Tunable: Theme.barFrost.
    Rectangle {
        id: strip
        y: -barbg.lift; width: parent.width; height: parent.height; visible: !barbg.gone
        color: Theme.barFrost
    }

    // ── signature sheen — the bar as a strip of tonight's sky: faint aurora curtains rising
    // from the lower edge in the colours of the wall clock's night hour. Phase clock gated on motion; free at
    // rest and in games. Strength via Config.barSheen (0 = off). ──
    ShaderEffect {
        id: sheen
        anchors.fill: strip
        visible: strip.visible && Config.barSheen > 0.001 && !Effects.gamesActive
        property alias iTime: drift.p
        property vector2d iResolution: Qt.vector2d(width, height)
        // tonight's sky at the wall clock's hour (SkyHours.clock, re-read each minute)
        property var hour: SkyHours.clock
        property color colA: sheen.hour.hem
        property color colB: sheen.hour.tip
        property color colC: sheen.hour.veil || Theme.astral
        property real intensity: Config.barSheen
        property real speed: 1            // the clock below carries the speed: scaling a running phase would make it jump
        fragmentShader: Qt.resolvedUrl("../shaders/bar-sheen.frag.qsb")
        blending: true
        SlowPhase {
            id: drift
            calm: true
            wrap: false; rate: Math.max(0.25, Config.animSpeed) * Config.barSheenSpeed
            running: sheen.visible && !Motion.covered
        }
        Timer { interval: 5000; running: Motion.covered && drift.p > 100000; onTriggered: drift.p %= 36000 }      // for the 32 bits of the shader, as the twig (Bar.qml)
    }
}
