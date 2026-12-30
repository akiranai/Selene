import ".."
import "../.."
import Quickshell
import QtQuick

// Settings · Automation: apps reopened at login, commands on events, chips, extensions (OrbitState). One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    Head { text: Config.t("control.orbitSession") }
    ToggleRow { label: Config.t("control.orbitRestore"); hint: Config.t("control.orbitRestoreHint"); value: OrbitState.restore; onChanged: function(v) { OrbitState.setRestore(v) } }
    ToggleRow { live: OrbitState.restore; label: Config.t("orbit.fixed"); hint: Config.t("orbit.fixedHint"); value: OrbitState.sessionFixed; onChanged: function(v) { OrbitState.setFixed(v) } }
    Repeater { model: OrbitState.restore ? OrbitState.places : []
        Item { id: place; required property var modelData; width: page.width; height: Math.max(30, apps.height)
            Text { textFormat: Text.PlainText; y: 6; width: 30; text: place.modelData.ws; color: Theme.gold; font.family: Theme.fontSerif; font.pixelSize: Theme.textLG }
            Flow { id: apps; x: 34; width: parent.width - 34; spacing: 6
                Repeater { model: place.modelData.ids
                    SelButton { required property string modelData; label: OrbitState.appName(modelData) + "  ✕"; onAct: OrbitState.dropApp(place.modelData.ws, modelData) } } } } }
    // add one: which workspace, then a few letters of its name
    Row { visible: OrbitState.restore; spacing: 8; topPadding: 4
        SelButton { label: "−"; live: adder.ws > 1; onAct: adder.ws-- }
        Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; width: Theme.cfs(110); horizontalAlignment: Text.AlignHCenter; text: Config.t("orbit.workspace").replace("%1", adder.ws); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
        SelButton { label: "+"; live: adder.ws < 30; onAct: adder.ws++ }
        Field { id: adder; property int ws: 1; add: true; width: Theme.cfs(210); place: Config.t("orbit.addApp"); property string first: ""; clean: function(t) { first = found.model.length ? found.model[0].id : ""; return first ? t : null }        // the list is empty again when it is handed over
                onGiven: OrbitState.addApp(ws, first) } }
    Flow { visible: OrbitState.restore && adder.input.text !== ""; width: parent.width; spacing: 6
        Repeater { id: found
            model: { var q = adder.input.text.trim().toLowerCase(); if (!q) return []
                     return DesktopEntries.applications.values.filter(function(e) { return !e.noDisplay && ("" + e.name).toLowerCase().indexOf(q) >= 0 }).slice(0, 8).map(function(e) { return { id: "" + e.id, name: "" + e.name } }) }
            SelButton { required property var modelData; quiet: true; label: "+ " + modelData.name; onAct: { OrbitState.addApp(adder.ws, modelData.id); adder.input.text = "" } } } }

    Head { text: Config.t("control.orbitEvents") }
    Info { text: Config.t("control.orbitEventsInfo") }
    Repeater { model: [["locked", Config.t("orbit.ev-locked")], ["unlocked", Config.t("orbit.ev-unlocked")], ["palette", Config.t("orbit.ev-palette")], ["sky", Config.t("orbit.ev-sky")],
                       ["game-start", Config.t("orbit.ev-game-start")], ["game-end", Config.t("orbit.ev-game-end")], ["recording-start", Config.t("orbit.ev-recording-start")], ["recording-end", Config.t("orbit.ev-recording-end")]]
        SetRow { id: when; required property var modelData; label: modelData[1]; holds: true; side: cmd.width + 14; implicitHeight: Math.max(cmd.height + 6, wordsEnd + 8); words.y: (height - wordsEnd) / 2
            Field { id: cmd; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: parent.width * 0.6; mono: true; place: Config.t("orbit.evNone"); value: OrbitState.events[when.modelData[0]] || ""; onGiven: function(t) { OrbitState.setEvent(when.modelData[0], t) } } } }

    Head { text: Config.t("control.orbitChips") }
    Info { text: Config.t("control.orbitChipsInfo") + "\nqs ipc -c selene call chip set backup cloud_sync \"3 files\" gold" }

    Head { text: Config.t("control.orbitExtensions") }
    Info { text: Config.t("control.orbitExtInfo") }
    Repeater { model: OrbitState.found
        ToggleRow { required property string modelData; label: modelData; hint: OrbitState.problems[modelData] || ""; value: OrbitState.wanted.indexOf(modelData) >= 0; onChanged: function(v) { OrbitState.setExtension(modelData, v) } } }
}
