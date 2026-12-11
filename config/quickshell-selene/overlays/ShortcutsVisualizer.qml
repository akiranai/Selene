import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Shortcuts Visualizer — "Carte des Raccourcis" (shortcuts-visualizer/). Read-only cheat
// sheet: modifier constellation header + live search + three columns of keycap rows, sourced
// from BindingModel (parsed hyprland.lua). Toggled via `shortcuts` IPC (SUPER+H — the latched
// variant, since GlobalShortcut/SUPER-hold dispatch is broken on this build). Esc closes.
PanelWindow {
    id: root
    visible: BindingModel.open
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1   // span under the bar's 30px zone so the blur covers the full screen (no sharp top strip)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: BindingModel.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:shortcuts"
    // ext-background-effect: the whole sheet frosts (formerly a layer rule)
    BackgroundEffect.blurRegion: Region { item: root.contentItem }

    IpcHandler {
        target: "shortcuts"
        function toggle(): void { BindingModel.open ? root.close() : root.openViz() }
    }
    Connections {
        target: ModalState
        function onActiveChanged() {
            if (ModalState.active !== "" && ModalState.active !== "shortcuts" && BindingModel.open) root.close()
        }
    }
    // the hour it borrows: taken BEFORE requestOpen closes the disc underneath (the carousel sky
    // leaves with it), so opening over Console shows Console's hour; from the desktop, midnight
    property var skyHour: SkyHours.hour("calendar")
    function openViz() { root.skyHour = SkyHours.carouselActive ? SkyHours.settled(SkyHours.current) : SkyHours.hour("calendar")
                         ModalState.requestOpen("shortcuts"); BindingModel.query = ""; BindingModel.open = true; focusItem.forceActiveFocus() }
    function close()   { ModalState.released("shortcuts"); BindingModel.open = false }

    function keyLabel(k) {
        var map = {
            "XF86AudioPlay":"⏯","XF86AudioPause":"⏯","XF86AudioNext":"⏭","XF86AudioPrev":"⏮",
            "XF86AudioStop":"⏹","XF86AudioRaiseVolume":"♪+","XF86AudioLowerVolume":"♪−",
            "XF86AudioMute":"♪✕","XF86AudioMicMute":"⊘","XF86MonBrightnessUp":"☀+",
            "XF86MonBrightnessDown":"☀−","Print":"Prt","grave":"`","comma":",",
            "Space":Config.t("shortcuts.key-space"),"Tab":"Tab","Return":"↵","Escape":"Esc","mouse_down":Config.t("shortcuts.key-wheelDown"),"mouse_up":Config.t("shortcuts.key-wheelUp")
        }
        return map[k] || k
    }
    readonly property var modNodes: [
        { id: "",      label: "—",     accent: Theme.cyan },
        { id: "SHIFT", label: "SHIFT", accent: Theme.starlight },
        { id: "SUPER", label: "SUPER", accent: Theme.gold },
        { id: "ALT",   label: "ALT",   accent: Theme.aurora },
        { id: "CTRL",  label: "CTRL",  accent: Theme.magenta }
    ]
    readonly property var cols: [
        ["WINDOWS", "WORKSPACES"],
        ["SELENE SURFACES", "MEDIA"],
        ["SYSTEM", "PROGRAMS", "PERSONAL"]
    ]

    // ── keycap ───────────────────────────────────────────────────────────
    component KeyCap: Rectangle {
        property string text: ""
        property int kind: 0    // 0=modifier, 1=main key, 2=no-mod dash
        height: 18; radius: 4
        width: Math.max(20, kcLabel.implicitWidth + 12)
        color: kind === 0 ? Theme.void_ : kind === 2 ? Qt.rgba(0.08,0.11,0.27,0.6) : Theme.indigo
        border.width: 1
        border.color: kind === 0 ? Theme.tint(Theme.gold, 0.78)
                    : kind === 2 ? Theme.tint(Theme.cyan, 0.51) : Theme.crystal
        Text {
            id: kcLabel; anchors.centerIn: parent; text: parent.text
            font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Bold
            color: parent.kind === 0 ? Theme.gold : parent.kind === 2 ? Theme.tint(Theme.cyan, 0.78) : Theme.starlight
        }
    }
    // a full combo (mods + key)
    component Combo: Row {
        property var mods: []
        property string mainKey: ""
        spacing: 3
        Repeater {
            model: parent.mods
            delegate: Row {
                spacing: 3
                KeyCap { text: modelData; kind: 0 }
                Text { text: "+"; color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        KeyCap { text: (parent.mods && parent.mods.length === 0) ? "—" : root.keyLabel(parent.mainKey)
                 kind: (parent.mods && parent.mods.length === 0) ? 2 : 1 }
    }
    // a category section (header + filtered rows)
    component Section: Column {
        property string cat: ""
        readonly property var rows: { BindingModel.query; BindingModel.bindings; return BindingModel.inCategory(cat) }
        spacing: 3
        visible: rows.length > 0
        width: parent ? parent.width : 300
        Item { width: 1; height: 4 }
        Row {
            spacing: 6
            Text { text: Config.t("shortcuts.cat-" + cat); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 0.5 }
        }
        Rectangle { width: parent.width; height: 1; color: Theme.tint(Theme.gold, 0.35) }
        Item { width: 1; height: 2 }
        Repeater {
            model: parent.rows
            delegate: Row {
                id: kbRow
                spacing: 10; height: 22
                // rows rebuild on every query change → brief staggered slide-in
                opacity: 0
                transform: Translate { id: kbTr; x: -6 }
                Component.onCompleted: if (Motion.on) kbRise.restart(); else { opacity = 1; kbTr.x = 0 }
                SequentialAnimation {
                    id: kbRise
                    PauseAnimation { duration: Math.min(index, 12) * 18 }
                    ParallelAnimation {
                        NumberAnimation { target: kbRow; property: "opacity"; to: 1; duration: 140; easing.type: Easing.OutCubic }
                        NumberAnimation { target: kbTr; property: "x"; to: 0; duration: 140; easing.type: Easing.OutCubic }
                    }
                }
                Combo { mods: modelData.mods; mainKey: modelData.key; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: BindingModel.label(modelData); color: Theme.tint(Theme.cyan, 0.86)
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    anchors.verticalCenter: parent.verticalCenter
                    width: 260; elide: Text.ElideRight
                }
            }
        }
    }

    FocusScope {
        id: focusItem
        anchors.fill: parent
        Keys.onPressed: function(e) {
            if (e.key === Qt.Key_Escape) {
                if (BindingModel.query !== "") BindingModel.query = ""
                else root.close()
                e.accepted = true
            } else if (e.key === Qt.Key_Backspace) {
                BindingModel.query = BindingModel.query.slice(0, -1); e.accepted = true
            } else if (e.text && e.text.length === 1 && e.text >= " ") {
                BindingModel.query += e.text; e.accepted = true
            }
        }

        SpaceBackdrop {
            tintPrimary: Theme.crystal; tintAccent: Theme.starlight
            // borrows the carousel's hour when opened over a disc, else midnight
            hour: root.skyHour
        }
        Rectangle { anchors.fill: parent; color: Qt.rgba(0.024,0.031,0.094,0.35) }   // heavier scrim
        MouseArea { anchors.fill: parent; onClicked: root.close() }

        // ── codex card ─────────────────────────────────────────────────
        Rectangle {
            anchors.centerIn: parent
            width: 1560; height: 980; radius: 12   // sized so all ~55 binds fit unscrolled (worst column ≈660px)
            scale: Theme.menuScale("shortcuts"); transformOrigin: Item.Center
            color: Qt.rgba(0.031,0.047,0.13,0.93)
            border.color: Theme.gold; border.width: 2
            MouseArea { anchors.fill: parent }   // swallow clicks
            Rectangle { anchors.fill: parent; anchors.margins: 5; radius: 8; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.51); border.width: 1 }

            // title
            Text {
                id: title
                anchors { top: parent.top; topMargin: 18; horizontalCenter: parent.horizontalCenter }
                text: Config.t("shortcuts.title")
                font.family: Theme.fontSerif; font.pixelSize: 26; color: Theme.moonstone
            }
            Text {
                anchors { top: title.bottom; topMargin: 1; horizontalCenter: parent.horizontalCenter }
                text: (BindingModel.query !== "" ? BindingModel.visibleCount() + Config.t("shortcuts.resultsSuffix") : BindingModel.bindings.length + Config.t("shortcuts.bindingsSuffix")) + Config.t("shortcuts.syncSuffix")
                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; color: Theme.cyan; font.letterSpacing: 1
            }

            // ── modifier constellation ──
            Row {
                id: constellation
                anchors { top: parent.top; topMargin: 72; horizontalCenter: parent.horizontalCenter }   // 72: clear of the count subtitle
                spacing: 0
                Repeater {
                    model: root.modNodes
                    delegate: Row {
                        spacing: 0
                        // connector line (not before the first node)
                        Rectangle { visible: index > 0; width: 46; height: 1; color: Theme.tint(Theme.cyan, 0.31); anchors.verticalCenter: parent.verticalCenter
                            Rectangle { anchors.centerIn: parent; width: 3; height: 3; radius: 1.5; color: Theme.starlight } }
                        Column {
                            spacing: 3
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: modelData.id === "SUPER" ? 56 : 44
                                height: modelData.id === "SUPER" ? 24 : 19
                                radius: 5
                                color: Theme.void_
                                border.color: modelData.accent
                                border.width: modelData.id === "SUPER" ? 2 : 1
                                Rectangle {
                                    id: superRing
                                    visible: modelData.id === "SUPER"; anchors.centerIn: parent
                                    width: parent.width+10; height: parent.height+10; radius: 8
                                    color: "transparent"; border.color: Theme.tint(Theme.gold, 0.3); border.width: 2; z: -1
                                    // breathes while searching — the results are SUPER combos
                                    SequentialAnimation on scale {
                                        running: BindingModel.query !== "" && Motion.on && BindingModel.open
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) superRing.scale = 1
                                        NumberAnimation { to: 1.12; duration: 700; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 1.0;  duration: 700; easing.type: Easing.InOutSine }
                                    }
                                }
                                Text { anchors.centerIn: parent; text: modelData.label; color: modelData.accent; font.family: Theme.fontMono; font.pixelSize: modelData.id==="SUPER"?11:9; font.weight: Font.Bold }
                            }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: BindingModel.countByMod(modelData.id) + Config.t("shortcuts.bindingsSuffix"); color: modelData.accent; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold }
                        }
                    }
                }
            }

            // ── search ──
            Rectangle {
                id: search
                anchors { top: parent.top; topMargin: 132; left: parent.left; right: parent.right; leftMargin: 26; rightMargin: 26 }
                height: 26; radius: 7
                color: Qt.rgba(0.08,0.11,0.27,0.6); border.color: Theme.tint(Theme.gold, 0.47); border.width: 1
                Text { anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                       text: "⌕  " + (BindingModel.query !== "" ? BindingModel.query : Config.t("shortcuts.searchPlaceholder"))
                       color: BindingModel.query !== "" ? Theme.moonstone : Qt.rgba(0.7,0.75,0.9,0.6); font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
                Text { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                       text: "↹ " + Config.t("shortcuts.tabBrowse"); color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
            }

            // ── three columns ──
            Row {
                anchors { top: search.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 26; rightMargin: 26; bottomMargin: 36 }
                spacing: 18
                clip: true
                Repeater {
                    model: root.cols
                    delegate: Column {
                        width: (parent.width - 36) / 3
                        spacing: 2
                        Repeater {
                            model: modelData
                            delegate: Section { cat: modelData; width: parent.width }
                        }
                    }
                }
            }

            // ── footer ──
            Text {
                anchors { left: parent.left; leftMargin: 26; bottom: parent.bottom; bottomMargin: 14 }
                text: Config.t("shortcuts.footerHold")
                color: Qt.rgba(0.7,0.75,0.9,0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
            }
            Text {
                anchors { right: parent.right; rightMargin: 26; bottom: parent.bottom; bottomMargin: 14 }
                text: "✎ " + Config.t("shortcuts.footerEdit")
                color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.close(); Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call settings toggle"]) } }
            }
        }
    }
}
