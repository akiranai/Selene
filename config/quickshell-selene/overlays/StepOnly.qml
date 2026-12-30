import QtQuick

// For a window that moves in steps only (wallpaper, screensaver). When a small living picture in it changes (layer, ShaderEffectSource), Qt asks for the whole
// window once more and draws the same again. With this, nothing is drawn between two steps:
//   StepOnly { id: once; panel: win; on: <nothing moves now but the steps> }     and at every step, together with the change: once.step()
Item {
    id: root
    required property var panel              // the PanelWindow
    property bool on: false
    function step() { panel.updatesEnabled = true }
    onOnChanged: if (!on) step()
    Connections {
        target: root.Window.window
        function onAfterAnimating() { if (root.on) root.panel.updatesEnabled = false }      // the picture of this step is on its way
    }
}
