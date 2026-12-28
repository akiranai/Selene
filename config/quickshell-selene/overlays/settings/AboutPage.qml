import ".."
import "../.."
import Quickshell
import QtQuick

// Settings · Profiles and about. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    function keep(name) {
        var n = Config.profileName(name)
        if (!n) ctl.showToast(Config.t("control.profilesBadName"))
        else if (Config.profileList.indexOf(n) >= 0) ctl.ask(Config.t("control.profilesReplace").replace("%1", n), function() { Config.saveProfile(n) })
        else Config.saveProfile(n)
    }
    Head { text: Config.t("control.profilesTitle") }
    Info { text: Config.t("control.profilesInfo") }
    Repeater { model: Config.profileList
        Item { id: one; required property string modelData; width: page.width; height: load.height + 6
            Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; width: parent.width - does.width - 12; elide: Text.ElideRight; text: one.modelData; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(13) }
            Row { id: does; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8
                SelButton { id: load; label: Config.t("control.profilesLoad"); onAct: ctl.ask(Config.t("control.profilesLoadAsk").replace("%1", one.modelData), function() { Config.loadProfile(one.modelData) }) }
                SelButton { label: Config.t("control.profilesExport"); onAct: Config.exportProfile(one.modelData) }
                SelButton { label: "✕"; tint: Theme.rose; onAct: ctl.ask(Config.t("control.profilesDrop").replace("%1", one.modelData), function() { Config.deleteProfile(one.modelData) }) } } } }
    Row { spacing: 8; topPadding: 4
        Field { id: name; add: true; width: Theme.cfs(200); place: Config.t("control.profilesNamePlaceholder"); onGiven: function(t) { page.keep(t) } }
        SelButton { anchors.verticalCenter: name.verticalCenter; live: name.input.text.trim() !== ""; label: Config.t("control.profilesSave"); onAct: { page.keep(name.input.text); name.input.text = "" } }
        SelButton { anchors.verticalCenter: name.verticalCenter; label: Config.t("control.profilesImport"); onAct: Config.importProfiles() } }

    Head { text: Config.t("control.originalTitle") }
    Info { text: Config.t("control.originalInfo") }

    Head { text: "Selene" }
    Info { text: Config.t("control.aboutVersion") }
    SelButton { label: Config.t("control.welcomeOpen"); onAct: Quickshell.execDetached(["qs", "-c", "selene", "ipc", "call", "welcome", "open"]) }

    // what Selene uses when it is there: gold found, rose missing
    Head { text: Config.t("control.toolsTitle") }
    Info { text: Config.t("control.toolsHint") }
    Flow { width: parent.width; spacing: 6
        Repeater { model: Config.toolList
            Row { id: tool; required property string modelData; readonly property bool found: (Config.toolScan, Config.has(modelData)); spacing: 4
                Text { textFormat: Text.PlainText; text: tool.found ? "●" : "○"; color: tool.found ? Theme.gold : Theme.rose; font.pixelSize: Theme.cfs(10); anchors.verticalCenter: parent.verticalCenter }
                Text { textFormat: Text.PlainText; text: tool.modelData.replace("font:", ""); rightPadding: 8; color: tool.found ? Theme.moonstone : Theme.tint(Theme.rose, 0.85); font.family: Theme.fontMono; font.pixelSize: Theme.cfs(11); anchors.verticalCenter: parent.verticalCenter } } } }

    Head { text: Config.t("control.aboutSecSystem") }
    Info { text: "Hyprland " + (ctl.sysHyprland || "…") + " · Quickshell " + (ctl.sysQuickshell || "…") }
    Info { text: Config.t("control.aboutTheme") }
    Head { text: Config.t("control.aboutSecPaths") }
    Info { text: Config.t("control.aboutConfig") }
    Head { text: Config.t("control.aboutSecLicense") }
    Info { text: Config.t("control.aboutLicense") }
}
