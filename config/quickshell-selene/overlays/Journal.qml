import "."
import ".."   // shell-root module — resolves the Motion singleton from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Journal des quêtes (§4.11) — notification history. Slide-from-right panel listing
// everything JournalState stored, newest first, with filter chips + mark-read + clear-all.
PanelWindow {
    id: root
    // stay visible through the close so the slide-out Behavior can actually play
    // (visible: JournalState.open alone popped the window off instantly)
    property bool closing: false
    visible: JournalState.open || closing
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: JournalState.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:journal"

    IpcHandler { target: "journal"; function toggle(): void { JournalState.toggle() } }

    property string filter: "all"   // all | unread | today
    property string search: ""
    // reveal clock — rows cascade in behind the sliding panel
    property real rev: 1
    NumberAnimation { id: revAnim; target: root; property: "rev"; from: 0; to: 1; duration: Motion.summonDur + Motion.beat * 8; easing.type: Easing.Linear }
    Connections {
        target: JournalState
        function onOpenChanged() {
            if (JournalState.open) {
                closeHold.stop(); root.closing = false
                root.filter = "all"; root.search = ""; keySink.forceActiveFocus()
                if (Motion.on) revAnim.restart()
            } else {
                revAnim.stop(); root.rev = 1            // rows hold steady while the panel slides out
                root.closing = true; closeHold.restart()
            }
        }
    }
    Timer { id: closeHold; interval: 360; onTriggered: root.closing = false }   // outlives the 320ms slide

    function matches(read, time, txt) {
        if (filter === "unread" && read) return false
        if (filter === "today" && new Date(time).toDateString() !== new Date().toDateString()) return false
        if (search !== "" && (txt || "").toLowerCase().indexOf(search.toLowerCase()) === -1) return false
        return true
    }
    function ageText(ms) {
        var s = Math.max(0, Math.floor((Date.now() - ms) / 1000))
        if (s < 60) return Config.t("journal.ago_prefix") + s + "s"
        if (s < 3600) return Config.t("journal.ago_prefix") + Math.floor(s / 60) + Config.t("journal.minutes_suffix")
        var d = new Date(ms); var hh = (d.getHours()<10?"0":"")+d.getHours(); var mm = (d.getMinutes()<10?"0":"")+d.getMinutes()
        return (s < 86400 ? "" : Config.t("journal.yesterday_prefix")) + hh + ":" + mm
    }

    // click-away (left of the panel) closes
    MouseArea { anchors.fill: parent; onClicked: JournalState.hide() }
    Item { id: keySink; focus: true; Keys.onPressed: function(e){ if (e.key === Qt.Key_Escape) { JournalState.hide(); e.accepted = true } } }

    // ── panel ─────────────────────────────────────────────────────────────
    Rectangle {
        id: panel
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
        width: Math.min(560, Math.max(380, root.width / 3))   // cap so ultrawides don't get a 1100px sheet
        scale: Theme.menuScale("journal"); transformOrigin: Item.Right
        color: Theme.tint(Theme.midnight, 0.86)   // <1 so the selene:journal blur frosts through
        border.color: Theme.panelBorder; border.width: 1

        transform: Translate { x: JournalState.open ? 0 : panel.width; Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }

        MouseArea { anchors.fill: parent }   // swallow clicks inside the panel
        PanelDecor { anchors.fill: parent; z: 5; cornerSize: 46 }   // decor pack corner filigrees (smaller so they clear the header text)

        // header
        Item {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 72
            Row {
                anchors { left: parent.left; leftMargin: 50; verticalCenter: parent.verticalCenter }
                spacing: 10
                Text {
                    id: headerStar
                    text: String.fromCharCode(0x2726); color: Theme.gold; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter
                    // glints when a notification lands while the journal is open
                    Connections {
                        target: JournalState.model
                        function onRowsInserted() { if (JournalState.open && Motion.on) headerGlint.restart() }
                    }
                    SequentialAnimation { id: headerGlint
                        NumberAnimation { target: headerStar; property: "scale"; to: 1.5; duration: 120; easing.type: Easing.OutCubic }
                        NumberAnimation { target: headerStar; property: "scale"; to: 1.0; duration: 320; easing.type: Easing.OutBack }
                    }
                }
                Text { text: Config.t("journal.title"); color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 18; font.weight: Theme.serifTitleWeight; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                anchors { right: parent.right; rightMargin: 50; verticalCenter: parent.verticalCenter }
                spacing: 14
                Text {
                    text: Config.t("journal.mark_all_read"); color: JournalState.unread > 0 ? Theme.cyan : Qt.rgba(0.75,0.82,1,0.35)
                    font.family: Theme.fontSans; font.pixelSize: Theme.textSM; anchors.verticalCenter: parent.verticalCenter
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: JournalState.markAllRead() }
                }
                Text {
                    text: Config.t("journal.clear_all"); color: JournalState.model.count > 0 ? Theme.rose : Qt.rgba(0.75,0.82,1,0.35)
                    font.family: Theme.fontSans; font.pixelSize: Theme.textSM; anchors.verticalCenter: parent.verticalCenter
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: JournalState.clearAll() }
                }
            }
            DecorDivider { anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16 } hairline: Theme.tint(Theme.gold, 0.22) }
        }

        // filter chips
        Row {
            id: chips
            anchors { top: header.bottom; topMargin: 12; left: parent.left; leftMargin: 20 }
            spacing: 8
            Repeater {
                model: [{ k: "all", l: Config.t("journal.filter_all") }, { k: "unread", l: Config.t("journal.filter_unread") }, { k: "today", l: Config.t("journal.filter_today") }]
                Rectangle {
                    height: 26; width: chipL.implicitWidth + 22; radius: 13
                    property bool on: root.filter === modelData.k
                    color: on ? Theme.tint(Theme.gold, 0.20) : "transparent"
                    border.color: on ? Theme.gold : Theme.tint(Theme.crystal, 0.3); border.width: 1
                    Text { id: chipL; anchors.centerIn: parent; text: modelData.l; color: on ? Theme.gold : Theme.starlight; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.filter = modelData.k }
                }
            }
        }

        // search field
        Rectangle {
            id: searchBox
            anchors { top: chips.bottom; topMargin: 12; left: parent.left; right: parent.right; leftMargin: 20; rightMargin: 20 }
            height: 32; radius: 8
            color: Theme.tint(Theme.indigo, 0.8); border.color: Theme.tint(Theme.crystal, 0.3); border.width: 1
            Text {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: String.fromCharCode(0xe8b6)   // search
                font.family: "Material Symbols Outlined"; font.pixelSize: 14; color: Theme.textSecondary
            }
            TextInput {
                id: searchInput
                anchors { left: parent.left; leftMargin: 34; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                onTextChanged: root.search = text
                Text {
                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                    visible: searchInput.text === ""
                    text: Config.t("journal.search_placeholder"); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12
                }
            }
        }

        // empty state
        Text {
            anchors.centerIn: parent
            visible: JournalState.model.count === 0
            text: Config.t("journal.empty")
            color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD
        }

        // list
        ListView {
            anchors { top: searchBox.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 14; bottomMargin: 14 }
            clip: true; spacing: 0
            model: JournalState.model
            section.property: (root.filter === "all" && root.search === "") ? "appName" : ""
            section.delegate: Item {
                width: ListView.view ? ListView.view.width : 0
                height: 26
                Text {
                    anchors { left: parent.left; leftMargin: 4; bottom: parent.bottom; bottomMargin: 4 }
                    text: (section || "").toUpperCase()
                    color: Theme.tint(Theme.gold, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 1
                }
            }
            delegate: Item {
                width: ListView.view ? ListView.view.width : 0
                property bool show: root.matches(model.read, model.time, (model.appName || "") + " " + (model.summary || "") + " " + (model.body || ""))
                height: show ? 70 : 0
                visible: show
                clip: true
                // cascade: each row rises on its beat as the panel opens (capped past row 10)
                property real rp: { var t = Math.max(0, Math.min(1, (root.rev - Math.min(index, 10) * 0.06) / 0.35)); return 1 - Math.pow(1 - t, 3) }
                opacity: show ? rp : 0
                transform: Translate { x: 36 * (1 - rp) }

                Rectangle {
                    id: jcard
                    anchors.fill: parent; anchors.bottomMargin: 8
                    radius: 8
                    property bool hov: jhov.hovered
                    color: model.read ? Theme.tint(Theme.indigo, hov ? 0.6 : 0.45) : Theme.tint(Theme.indigo, hov ? 1.0 : 0.9)
                    border.color: Qt.rgba(model.accent.r, model.accent.g, model.accent.b, model.read ? (hov ? 0.3 : 0.18) : (hov ? 0.55 : 0.4)); border.width: 1
                    scale: hov ? 1.01 : 1.0
                    // "Tout lire" ripples instead of snapping every row at once
                    Behavior on color        { enabled: Motion.on; ColorAnimation { duration: 220 } }
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 220 } }
                    Behavior on scale        { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    HoverHandler { id: jhov }

                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 6 }
                        width: 3; radius: 1.5; color: model.accent
                    }

                    Rectangle {
                        id: jmed
                        x: 14; anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26; radius: 13; color: Theme.indigo
                        border.color: model.accent; border.width: 1
                        clip: true
                        Image {
                            anchors.fill: parent; anchors.margins: 2
                            source: model.image || ""
                            fillMode: Image.PreserveAspectCrop
                            visible: (model.image || "") !== "" && status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: (model.image || "") === "" || parent.children[0].status !== Image.Ready
                            text: String.fromCharCode(model.glyphCp); color: model.accent; font.pixelSize: Theme.textMD; font.family: Theme.fontSans; font.weight: Font.Bold
                        }
                    }
                    Item {
                        anchors { left: jmed.right; leftMargin: 10; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 9; bottom: parent.bottom; bottomMargin: 9 }
                        Text {
                            id: jslug; anchors.left: parent.left; anchors.top: parent.top
                            text: (model.appName || "").toUpperCase()
                            color: model.accent; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; font.letterSpacing: 0.5
                            width: parent.width - 70; elide: Text.ElideRight
                        }
                        Text {
                            id: jage
                            anchors.right: parent.right; anchors.top: parent.top
                            text: root.ageText(model.time)
                            color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                        }
                        // unread marker — at-a-glance dot beside the timestamp
                        Rectangle {
                            visible: !model.read
                            width: 6; height: 6; radius: 3; color: Theme.cyan
                            anchors { right: jage.left; rightMargin: 6; verticalCenter: jage.verticalCenter }
                        }
                        Text {
                            id: jtitle; anchors.left: parent.left; anchors.right: parent.right; anchors.top: jslug.bottom; anchors.topMargin: 2
                            text: model.summary || ""; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideRight
                        }
                        Text {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: jtitle.bottom; anchors.topMargin: 1
                            text: model.body || ""; color: Theme.tint(Theme.cyan, 0.78); font.family: Theme.fontSans; font.pixelSize: Theme.textXS; elide: Text.ElideRight; maximumLineCount: 1
                        }
                    }
                }
            }
        }
    }
}
