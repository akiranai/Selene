pragma Singleton
import "."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "watch-logic.js" as Watch

// HiddenState — windows tucked away on Hyprland's special workspaces (Super+N, Super+Shift+S).
// Follows Hyprland's own events; nothing is polled.
Singleton {
    id: hid
    readonly property var windows: Watch.hidden((Hyprland.toplevels ? Hyprland.toplevels.values : []).map(function(t) {
        return { address: String(t.address), title: t.title || "", appId: (t.wayland && t.wayland.appId) || "", ws: (t.workspace && t.workspace.name) || "" } }))
    // back to the workspace you are on, and to the front
    function bring(w) {
        var ws = Hyprland.focusedWorkspace; if (!ws || ws.id <= 0) return
        Quickshell.execDetached(["hyprctl", "--batch", 'dispatch hl.dsp.window.move({workspace="' + ws.id + '", window="address:0x' + w.address + '"}) ; ' + Workspaces.windowCall(w.address)])
    }
}
