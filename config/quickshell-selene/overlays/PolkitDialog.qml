import "."
import ".."   // shell-root module — EclipseFlash / Theme / Config from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick

// Polkit authentication agent — Selene answers privilege prompts itself (pkexec, GParted,
// disk mounts, updaters…) with a frosted panel in the Clipboard/lock-screen family instead
// of needing a separate agent. Quickshell 0.3's PolkitAgent registers with polkitd while
// the shell runs; one AuthFlow at a time. Enter submits, Esc cancels; a wrong password
// shakes the panel and polkit asks again.
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:polkit"
    visible: shown || prog > 0

    PolkitAgent { id: agent }

    // ext-background-effect (Hyprland 0.57): frost exactly the rounded panel, not the scrim
    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

    readonly property var flow: agent.flow
    readonly property bool shown: flow !== null && !flow.isCompleted
    property real prog: shown ? 1 : 0
    Behavior on prog { NumberAnimation { duration: Theme.durMed; easing.type: Easing.OutCubic } }
    property real eclipseGlow: 0

    // polkit lists every admin identity (all of `wheel`) and preselects the FIRST one — on a
    // machine with several admins that can be someone else, and failed/cancelled attempts
    // then count against THAT account's faillock. Prefer the person who is logged in.
    readonly property string me: Quickshell.env("USER") || ""
    function pickOwnIdentity() {
        if (!flow || !flow.identities) return
        var ids = flow.identities
        for (var i = 0; i < ids.length; i++)
            if (ids[i] && !ids[i].isGroup && ids[i].string === me) {
                if (flow.selectedIdentity !== ids[i]) flow.selectedIdentity = ids[i]
                return
            }
    }
    function cycleIdentity() {
        if (!flow || !flow.identities || flow.identities.length < 2) return
        var ids = flow.identities, at = 0
        for (var i = 0; i < ids.length; i++) if (ids[i] === flow.selectedIdentity) at = i
        flow.selectedIdentity = ids[(at + 1) % ids.length]
        passInput.text = ""; passInput.forceActiveFocus()
    }
    onFlowChanged: pickOwnIdentity()

    onShownChanged: {
        if (shown) {
            passInput.text = ""
            eclipseGlow = 1; glowFade.restart()
            focusTimer.restart()
        }
    }
    // keyboard focus lands a frame after the layer surface maps
    Timer { id: focusTimer; interval: 30; onTriggered: passInput.forceActiveFocus() }
    NumberAnimation { id: glowFade; target: root; property: "eclipseGlow"; to: 0; duration: 900; easing.type: Easing.OutQuad }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() { passInput.text = ""; shake.restart() }
        function onIsResponseRequiredChanged() { if (root.flow && root.flow.isResponseRequired) passInput.forceActiveFocus() }
    }

    function submit() {
        if (!flow || !flow.isResponseRequired) return
        flow.submit(passInput.text)
        passInput.text = ""
    }
    function cancel() { if (flow) flow.cancelAuthenticationRequest() }

    // scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.024, 0.031, 0.094, 0.55)
        opacity: root.prog
        MouseArea { anchors.fill: parent }   // modal: clicks outside do nothing
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: shakeX
        property real shakeX: 0
        width: 520; height: col.implicitHeight + 44; radius: 18
        color: Theme.tint(Theme.midnight, 0.92)
        border.color: Theme.panelBorder; border.width: 1
        scale: (0.96 + 0.04 * root.prog) * (0.6 + 0.4 * Math.min(1, root.prog * 2))
        opacity: root.prog
        PanelFrame { anchors.fill: parent; z: 5; radius: 18 }
        EclipseFlash {
            anchors.centerIn: parent
            width: 640; height: 640; rim: 620
            glow: root.eclipseGlow
            discP: (0.6 + 0.4 * Math.min(1, root.prog * 2)) * root.prog
            z: 6
        }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: panel; property: "shakeX"; to: -14; duration: 50 }
            NumberAnimation { target: panel; property: "shakeX"; to: 12; duration: 70 }
            NumberAnimation { target: panel; property: "shakeX"; to: -7; duration: 60 }
            NumberAnimation { target: panel; property: "shakeX"; to: 0; duration: 60 }
        }

        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
            spacing: 12

            Row {      // engraved set: a star glint leads the title (classic keeps the ✦ glyph)
                spacing: 8
                Glint { visible: Ornaments.engraved; size: 8; seed: 61; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: (Ornaments.engraved ? "" : "✦ ") + Config.t("polkit.title")
                    color: Theme.gold; font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(20); font.weight: Theme.serifTitleWeight
                }
            }
            Text {
                width: parent.width
                text: root.flow ? root.flow.message : ""
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14)
                wrapMode: Text.Wrap
            }
            Text {
                width: parent.width
                visible: text !== ""
                text: root.flow ? root.flow.actionId : ""
                color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11)
                elide: Text.ElideMiddle
            }

            // who is authenticating — click to switch when several admins exist
            Text {
                visible: root.flow !== null && root.flow.selectedIdentity !== null
                text: Config.t("polkit.as") + " " + (root.flow && root.flow.selectedIdentity
                      ? (root.flow.selectedIdentity.displayName || root.flow.selectedIdentity.string) : "")
                      + (root.flow && root.flow.identities && root.flow.identities.length > 1 ? "  ⇄" : "")
                color: idMa.containsMouse ? Theme.gold : Theme.crystal
                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                MouseArea {
                    id: idMa; anchors.fill: parent; hoverEnabled: true
                    enabled: root.flow !== null && root.flow.identities && root.flow.identities.length > 1
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.cycleIdentity()
                }
            }

            // password field — the lock screen's gold dots
            Rectangle {
                width: parent.width; height: 44; radius: 10
                color: Qt.rgba(0.024, 0.031, 0.094, 0.6)
                border.color: passInput.activeFocus ? Theme.gold : Theme.panelBorder; border.width: 1
                opacity: root.flow && root.flow.isResponseRequired ? 1 : 0.5

                Text {
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    text: root.flow && root.flow.inputPrompt !== "" ? root.flow.inputPrompt.replace(/:\s*$/, "")
                                                                     : Config.t("polkit.password")
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13)
                }
                TextInput {
                    id: passInput
                    anchors { left: parent.left; right: parent.right; leftMargin: 140; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    echoMode: root.flow && root.flow.responseVisible ? TextInput.Normal : TextInput.Password
                    color: root.flow && root.flow.responseVisible ? Theme.moonstone : "transparent"
                    cursorVisible: false
                    horizontalAlignment: TextInput.AlignRight
                    font.family: Theme.fontSans; font.pixelSize: 15
                    clip: true
                    enabled: root.flow !== null && root.flow.isResponseRequired
                    Keys.onPressed: function(e) {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.submit(); e.accepted = true }
                        else if (e.key === Qt.Key_Escape) { root.cancel(); e.accepted = true }
                        else if (e.key === Qt.Key_U && (e.modifiers & Qt.ControlModifier)) { passInput.text = ""; e.accepted = true }
                    }
                }
                Row {
                    visible: !(root.flow && root.flow.responseVisible)
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 7
                    Repeater {
                        model: Math.min(passInput.text.length, 24)
                        delegate: Rectangle {
                            width: 9; height: 9; radius: 4.5
                            color: Theme.gold
                            Rectangle {
                                anchors.centerIn: parent; width: 17; height: 17; radius: 8.5
                                color: "transparent"; border.color: Theme.tint(Theme.gold, 0.35); border.width: 1
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                visible: text !== ""
                text: root.flow ? root.flow.supplementaryMessage : ""
                color: root.flow && root.flow.supplementaryIsError ? Theme.rose : Theme.textSecondary
                font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
                wrapMode: Text.Wrap
            }
            Text {
                visible: root.flow !== null && root.flow.failed
                text: Config.t("polkit.failed")
                color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12)
            }

            Row {
                anchors.right: parent.right
                spacing: 10
                Repeater {
                    model: [
                        { label: Config.t("polkit.cancel"), primary: false },
                        { label: Config.t("polkit.authorize"), primary: true }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: lbl.implicitWidth + 32; height: 34; radius: 9
                        color: modelData.primary ? Theme.tint(Theme.gold, ma.containsMouse ? 0.32 : 0.22)
                                                 : Theme.tint(Theme.indigo, ma.containsMouse ? 0.7 : 0.5)
                        border.color: modelData.primary ? Theme.gold : Theme.panelBorder; border.width: 1
                        Text {
                            id: lbl; anchors.centerIn: parent
                            text: modelData.label
                            color: modelData.primary ? Theme.gold : Theme.moonstone
                            font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13); font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: ma; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData.primary ? root.submit() : root.cancel()
                        }
                    }
                }
            }
        }
    }
}
