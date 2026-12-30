import "."
import ".."
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick

// PolkitDialog — Selene itself asks for the password when a program wants the rights of the super user (pkexec, GParted, mounting,
// updates). Quickshell's PolkitAgent speaks with polkitd as long as the shell runs, one request at a time. Enter sends, Esc says no;
// a wrong password shakes the window and polkit asks again.
PanelWindow {
    id: root
    visible: panel.there
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:polkit"

    PolkitAgent { id: agent }
    readonly property var flow: agent.flow
    readonly property bool shown: flow !== null && !flow.isCompleted
    onShownChanged: if (shown) pass.take()

    // What the request says is written down here: the words stay while the window goes, and by then the request itself is gone
    property string message: ""
    property string action: ""
    property string who: ""
    property bool many: false
    property string prompt: ""
    property bool open: false        // the answer may be seen: a code from the phone, not a password
    property string note: ""
    property bool bad: false
    function read(fresh) {
        var f = flow; if (!f) return
        message = f.message.trim(); action = f.actionId; many = f.identities.length > 1; who = f.selectedIdentity ? f.selectedIdentity.displayName || f.selectedIdentity.string : ""
        if (f.isResponseRequired || fresh) prompt = f.inputPrompt.replace(/\s*:\s*$/, "")
        open = f.responseVisible
        var said = f.supplementaryMessage.trim(), no = f.failed && !(said && f.supplementaryIsError)
        note = (no ? Config.t("polkit.failed") : "") + (no && said ? "\n" : "") + said; bad = f.failed || f.supplementaryIsError
    }
    PageTurn { id: turn; onSwap: root.read(true) }
    onFlowChanged: {
        if (!flow) return                                               // over: the window goes as it stands
        hold.begin(); early = false; busy = false; pass.text = ""; pickOwnIdentity()
        if (panel.there) turn.go(1, 0); else { turn.now(); read(true) }      // the next request comes at once: its words take the place of the old ones
    }

    // polkit lists every admin identity (all of `wheel`) and preselects the FIRST one — on a
    // machine with several admins that can be someone else, and failed/cancelled attempts
    // then count against THAT account's faillock. Prefer the person who is logged in.
    readonly property string me: Quickshell.env("USER") || ""
    function pickOwnIdentity() {
        var ids = flow.identities || []
        for (var i = 0; i < ids.length; i++) if (ids[i] && !ids[i].isGroup && ids[i].string === me) {
            if (flow.selectedIdentity !== ids[i]) flow.selectedIdentity = ids[i]
            return
        }
    }
    function nextIdentity(d) {
        if (!flow || !many) return
        var ids = flow.identities, at = 0
        for (var i = 0; i < ids.length; i++) if (ids[i] === flow.selectedIdentity) at = i
        early = false; busy = false; pass.text = ""; pass.take(); flow.selectedIdentity = ids[(at + d + ids.length) % ids.length]
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() { root.early = false; root.busy = false; root.read(); if (Motion.on) shake.restart() }      // the field was emptied when it was sent: what is in it now was typed since
        function onIsResponseRequiredChanged() {
            if (!root.flow || !root.flow.isResponseRequired) return
            root.busy = false; if (!turn.leaving) root.read(); pass.take()
            if (root.flow.responseVisible) { root.early = false; pass.text = "" }
            else if (root.early) { root.early = false; root.submit() }
        }
        function onSelectedIdentityChanged() { if (!turn.leaving) root.read() }
        function onSupplementaryMessageChanged() { if (!turn.leaving) root.read() }
    }

    // a fingerprint reader is asked first and can take ten seconds: a password typed meanwhile
    // waits for its question (never sent to one whose answer would be shown in clear)
    property bool early: false
    property bool busy: false        // sent, no answer yet
    property int sent: 0             // the dots stay until it comes
    onBusyChanged: if (busy) wait.restart(); else { wait.stop(); slow = false }
    property bool slow: false
    Timer { id: wait; interval: 350; onTriggered: root.slow = root.shown }
    function submit() {
        if (!flow || busy) return
        if (!flow.isResponseRequired) { early = pass.text !== ""; return }
        if (!pass.text && !flow.responseVisible) return          // an empty password would only count as a failed login
        sent = pass.text.length; busy = true; flow.submit(pass.text); pass.text = ""; open = false
    }
    function cancel() { if (flow) flow.cancelAuthenticationRequest() }
    // The window takes the keyboard while somebody types elsewhere: for half a second from then on Enter sends nothing, nor does one held down since
    Pause { id: hold; interval: 550 }        // it may ring 35 ms early

    Rectangle {
        anchors.fill: parent
        color: Theme.tint(Theme.void_, 0.55)
        opacity: panel.p
        MouseArea { anchors.fill: parent }   // a click beside is no answer
    }

    component Grow: Behavior { enabled: panel.calm; NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }      // the parts grow, and the frame with them
    component Words: Text { textFormat: Text.PlainText; wrapMode: Text.Wrap; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }

    Sheet {
        id: panel
        shown: root.shown
        readonly property int pad: 24
        property real shakeX: 0
        width: Math.min(root.width - 80, Theme.cfs(430)); height: reply.y + reply.tall + 14 + acts.height + 18; radius: Theme.radius
        x: Math.round((parent.width - width) / 2) + shakeX; y: Math.round((parent.height - height) / 2)
        readonly property bool calm: Motion.on && root.shown && p === 1
        SequentialAnimation {
            id: shake
            NumberAnimation { target: panel; property: "shakeX"; to: -14; duration: 50 }
            NumberAnimation { target: panel; property: "shakeX"; to: 12; duration: 70 }
            NumberAnimation { target: panel; property: "shakeX"; to: -7; duration: 60 }
            NumberAnimation { target: panel; property: "shakeX"; to: 0; duration: 60 }
        }

        Row { id: head
            x: panel.pad; y: 18; spacing: 8
            Glint { visible: Ornaments.engraved; size: 8; seed: 61; anchors.verticalCenter: parent.verticalCenter }
            Text { text: Config.t("polkit.title"); textFormat: Text.PlainText; color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textPanel; font.weight: Theme.serifTitleWeight }
        }
        Flickable { id: page
            x: panel.pad; y: head.y + head.height + 12; width: panel.width - 2 * panel.pad; height: Math.min(contentHeight, Math.round(root.height * 0.45)); contentHeight: words.height
            clip: true; interactive: contentHeight > height; boundsBehavior: Flickable.StopAtBounds; opacity: turn.light; transform: Translate { x: turn.dx }
            Grow on height {}
            Column { id: words
                width: parent.width; spacing: 6
                Words { width: parent.width; text: root.message; color: Theme.moonstone; font.pixelSize: Theme.textMD }
                Words { width: parent.width; text: root.action; visible: text !== ""; font.family: Theme.fontMono; font.pixelSize: Theme.textXS }
            }
        }
        SoftEdges { view: page }
        ScrollMark { id: bar; view: page }

        Item { id: ask
            x: panel.pad; y: page.y + page.height + 16; width: page.width; height: Math.max(asked.height, name.height)
            Grow on height {}
            Words { id: asked; anchors.bottom: parent.bottom; width: parent.width - name.width - 16; text: root.prompt || Config.t("polkit.password") }
            Words { id: name; anchors { right: parent.right; bottom: parent.bottom } width: Math.min(implicitWidth, page.width * 0.5); wrapMode: Text.NoWrap; elide: Text.ElideRight
                text: root.who === "" ? "" : Config.t("polkit.as") + " " + root.who + (root.many ? "  ⇄" : ""); color: other.containsMouse ? Theme.gold : Theme.textSecondary
                Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } }
                MouseArea { id: other; anchors.fill: parent; enabled: root.many; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.nextIdentity(1) } }
        }
        SelField { id: pass
            x: panel.pad; y: ask.y + ask.height + 6; width: page.width; height: Theme.cfs(36)
            input.echoMode: root.open ? TextInput.Normal : TextInput.Password
            input.color: root.open ? Theme.moonstone : "transparent"
            input.cursorDelegate: root.open ? null : none
            input.onActiveFocusChanged: if (input.activeFocus) hold.begin()
            opacity: root.flow && !root.flow.isResponseRequired && !text && !root.busy ? 0.55 : 1; Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 140 } }
            Component { id: none; Item {} }
            onKeys: function(e) {
                var k = e.key
                e.accepted = true
                if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (!hold.on && !e.isAutoRepeat) root.submit() }
                else if (k === Qt.Key_Escape) root.cancel()
                else if (k === Qt.Key_U && (e.modifiers & Qt.ControlModifier)) text = ""
                else if (k === Qt.Key_Tab) root.nextIdentity(1)
                else if (k === Qt.Key_Backtab) root.nextIdentity(-1)
                else if (page.interactive && (k === Qt.Key_Down || k === Qt.Key_PageDown)) bar.by(page.height * 0.6)
                else if (page.interactive && (k === Qt.Key_Up || k === Qt.Key_PageUp)) bar.by(page.height * -0.6)
                else e.accepted = false
            }
            // the gold dots of the lock screen, and where the next one goes
            Repeater { id: dots
                readonly property int n: root.open ? 0 : pass.text.length || (root.busy ? root.sent : 0)
                model: Math.max(1, Math.floor((pass.width - 30) / 16))
                Rectangle { id: dot
                    required property int index
                    x: 12 + index * 16; anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17; radius: 8.5; color: "transparent"; border.color: Theme.tint(Theme.gold, 0.35); border.width: 1
                    opacity: index < dots.n ? root.busy && !pass.text ? 0.5 : 1 : 0; Behavior on opacity { enabled: panel.calm; NumberAnimation { duration: 90 } }
                    Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: Theme.gold }
                }
            }
            Rectangle { x: 14 + Math.min(dots.n, dots.model) * 16; anchors.verticalCenter: parent.verticalCenter; width: 1; height: Theme.cfs(15); color: Theme.moonstone; visible: !root.open && !root.busy && pass.input.activeFocus
                SequentialAnimation on opacity { running: root.shown && Motion.on; loops: Animation.Infinite; PropertyAction { value: 1 } PauseAnimation { duration: 600 } PropertyAction { value: 0 } PauseAnimation { duration: 500 } } }
        }
        // the place for an answer is always kept, so that nothing moves when one comes
        Words { id: reply
            readonly property string want: root.slow ? Config.t("polkit.checking") : root.note
            property real tall: Math.max(one.height, implicitHeight)
            Grow on tall {}
            onWantChanged: { if (want) text = want; come.stop(); if (panel.calm) { come.from = want ? 0 : opacity; come.to = want ? 1 : 0; come.start() } else opacity = want ? 1 : 0 }
            x: panel.pad; y: pass.y + pass.height + 8; width: page.width; color: root.bad && !root.slow ? Theme.rose : Theme.textSecondary; opacity: 0
            NumberAnimation { id: come; target: reply; property: "opacity"; duration: 180 }
            Words { id: one; visible: false; text: "·" }
        }
        Row { id: acts
            anchors { right: parent.right; rightMargin: panel.pad; bottom: parent.bottom; bottomMargin: 18 } spacing: 10
            SelButton { size: 26; pad: 16; label: Config.t("polkit.cancel"); onAct: root.cancel() }
            SelButton { size: 26; pad: 16; on: true; label: Config.t("polkit.authorize"); onAct: { root.submit(); pass.take() } }
        }
        Words { x: panel.pad; anchors.verticalCenter: acts.verticalCenter; visible: root.many; text: Config.t("polkit.other"); font.pixelSize: Theme.textXS }
    }
}
