import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// System-tray context menu (the app's own DBus menu — Ouvrir / Fermer / Quitter …).
// Rendered Selene-themed from a QsMenuOpener; opened by the bar on right-clicking a tray
// icon. Click an entry → it triggers the app action; click-away / Esc closes.
PanelWindow {
    id: root
    visible: TrayMenuState.open
    color: "transparent"
    screen: TrayMenuState.screen
    anchors { top: true; left: true; right: true; bottom: true }
    // 0 (not unset): honor the bar's exclusive zone so the surface origin sits just below
    // the bar — the box's y:8 assumes it. Unset, the surface spanned under the bar and the
    // menu rendered ~barHeight too high, overlapping the bar (same fix as NotificationLayer).
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:traymenu"

    QsMenuOpener { id: opener; menu: TrayMenuState.handle }

    // return keyboard focus to the previously focused window when the menu closes
    // (OnDemand alone strands focus on the dying layer surface); also closes on
    // clicks that land on other surfaces
    HyprlandFocusGrab { windows: [root]; active: root.visible; onCleared: TrayMenuState.close() }

    // armed shortly after opening so the opening click's release can't immediately close it
    property bool armed: false
    onVisibleChanged: { if (visible) { armed = false; armTimer.restart(); keySink.forceActiveFocus() } }
    Timer { id: armTimer; interval: 250; onTriggered: root.armed = true }

    MouseArea { anchors.fill: parent; onClicked: if (root.armed) TrayMenuState.close() }
    Item { id: keySink; focus: true; Keys.onPressed: function(e){ if (e.key === Qt.Key_Escape) { TrayMenuState.close(); e.accepted = true } } }

    Rectangle {
        id: box
        x: Math.max(8, Math.min(root.width - width - 8, TrayMenuState.anchorX - width / 2))
        y: 8   // the surface already starts below the bar's exclusive zone
        width: 220
        height: col.implicitHeight + 40
        radius: 10
        color: Theme.tint(Theme.midnight, 0.96)
        border.color: Theme.panelBorder; border.width: 1
        // summon: settle in from a touch small (drops straight in with motion off)
        transformOrigin: Item.Top
        scale: root.visible ? 1.0 : 0.92
        opacity: root.visible ? 1.0 : 0.0
        Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Motion.easeSummon } }
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }   // swallow clicks inside
        PanelFrame { anchors.fill: parent; z: 4; frameOpacity: 0.8; radius: 10 }   // ornate nine-patch frame

        // pointer tail toward the icon
        Rectangle {
            width: 12; height: 12; rotation: 45
            color: Theme.tint(Theme.midnight, 0.96); border.color: Theme.panelBorder; border.width: 1
            x: Math.max(10, Math.min(box.width - 22, TrayMenuState.anchorX - box.x - 6)); y: -5
        }

        Column {
            id: col
            // generous insets: the PanelFrame corner curls draw ABOVE the entries and reach
            // ~22px in from the box edges at row heights — 12px sides + 20px top keep the
            // entry text clear of them (box height carries the +40)
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 20 }
            spacing: 0

            Repeater {
                model: opener.children
                delegate: Item {
                    id: trayEntry
                    width: col.width
                    height: modelData.isSeparator ? 7 : 28
                    visible: (modelData.text || "").length > 0 || modelData.isSeparator
                    // menus rebuild per open → brief staggered slide-in
                    opacity: 0
                    transform: Translate { id: teTr; x: -6 }
                    Component.onCompleted: if (Motion.on) teRise.restart(); else { opacity = 1; teTr.x = 0 }
                    SequentialAnimation {
                        id: teRise
                        PauseAnimation { duration: Math.min(index, 10) * 22 }
                        ParallelAnimation {
                            NumberAnimation { target: trayEntry; property: "opacity"; to: 1; duration: 130; easing.type: Easing.OutCubic }
                            NumberAnimation { target: teTr; property: "x"; to: 0; duration: 130; easing.type: Easing.OutCubic }
                        }
                    }

                    // separator
                    Rectangle {
                        visible: modelData.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        anchors { left: parent.left; right: parent.right; leftMargin: 6; rightMargin: 6 }
                        height: 1; color: Theme.tint(Theme.gold, 0.2)
                    }
                    // entry
                    Rectangle {
                        visible: !modelData.isSeparator
                        anchors.fill: parent; radius: 6
                        color: hover.hovered && modelData.enabled ? Theme.tint(Theme.crystal, 0.16) : "transparent"
                        border.color: Theme.tint(Theme.gold, hover.hovered && modelData.enabled ? 0.30 : 0)
                        border.width: 1
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                        Row {
                            anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 8
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16
                                source: modelData.icon || ""
                                visible: (modelData.icon || "") !== "" && status === Image.Ready
                                fillMode: Image.PreserveAspectFit
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: (modelData.text || "").replace("&", "")
                                color: modelData.enabled ? Theme.moonstone : Qt.rgba(0.75,0.82,1,0.35)
                                font.family: Theme.fontSans; font.pixelSize: 12
                                width: col.width - 36; elide: Text.ElideRight
                            }
                        }
                        HoverHandler { id: hover; enabled: modelData.enabled }
                        MouseArea {
                            anchors.fill: parent
                            enabled: modelData.enabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { modelData.triggered(); TrayMenuState.close() }
                        }
                    }
                }
            }
        }
    }
}
