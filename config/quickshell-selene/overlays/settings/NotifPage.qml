import ".."
import "../.."
import QtQuick

// Settings · Notifications: quiet times, how messages show, history, each program, focus sessions. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    readonly property var s: LunarConsoleState
    readonly property var spelt: ({})        // the names of the apps as first seen: a rule has them in small letters only, and another name would close its rows
    function until(t) { return Config.t("control.dndUntilActive").replace("%1", t) }
    // minutes from now to the end of the quiet hours
    function toMorning() { var p = Config.dndEnd.split(":"), n = new Date(), m = new Date(n); m.setHours(+p[0], +p[1], 0, 0); if (m <= n) m.setDate(m.getDate() + 1); return Math.round((m - n) / 60000) }

    Head { text: Config.t("control.dndTitle") }
    ToggleRow { label: Config.t("control.dnd"); hint: s.dndUntilActive ? page.until(Config.hm(Config.dndUntil)) : s.dndScheduled ? page.until(Config.hm(Config.dndEnd)) : ""; value: s.dnd || s.dndUntilActive; onChanged: s.toggleDnd() }
    PickRow { holds: true; label: Config.t("control.dndUntil"); options: [{ key: "30", label: "30 min" }, { key: "60", label: "1 h" }, { key: "0", label: Config.t("control.dndUntilMorning").replace("%1", Config.hm(Config.dndEnd)) }]; onPicked: function(k) { s.dndFor(+k || page.toMorning()) } }
    ToggleRow { key: "dndSchedule"; label: Config.t("control.dndScheduleLabel"); hint: Config.t("control.dndScheduleHint") }
    TimeRow { keys: ["dndStart", "dndEnd"]; live: Config.dndSchedule; label: Config.t("control.dndScheduleTimes") }

    Head { text: Config.t("control.notifTitle") }
    SliderRow { key: "notifScale"; label: Config.t("control.notifScale"); hint: Config.t("control.notifInfo"); from: 0.5; to: 4; told: function(v) { return Math.round(6 * v) + "–" + Math.round(12 * v) + " s" } }      // 6 s for a small one, 12 s for a message (NotificationLayer)
    ToggleRow { key: "notifGroup"; label: Config.t("control.notifGroup"); hint: Config.t("control.notifGroupHint") }
    PickRow { key: "notifHistoryDays"; number: true; label: Config.t("control.notifHistoryTitle"); hint: Config.t("control.notifHistoryInfo"); options: [{ key: "0", label: Config.t("control.notifHistoryNone") }, { key: "1", label: Config.t("control.notifHistoryDay") }, { key: "7", label: Config.t("control.notifHistoryWeek") }] }

    Head { text: Config.t("control.focusTitle") }
    SliderRow { key: "focusMin"; label: Config.t("control.focusMin"); hint: Config.t("control.focusHint"); from: 5; to: 90; step: 5; suffix: " min" }
    SliderRow { key: "focusBreakMin"; label: Config.t("control.focusBreakMin"); from: 1; to: 30; step: 1; suffix: " min" }
    ToggleRow { key: "focusQuiet"; label: Config.t("control.focusQuiet"); hint: Config.t("control.focusQuietHint") }

    Head { text: Config.t("control.notifAppsTitle") }
    Info { text: Config.t(apps.count ? "control.notifAppsInfo" : "control.notifAppsNone") }
    Repeater {
        id: apps
        // looked up again when a rule changes, a message comes or the page opens
        model: { Config.notifRules; JournalState.model.count; return page.visible ? JournalState.knownApps().map(function(n) { var k = n.toLowerCase(); return page.spelt[k] = page.spelt[k] || n }) : [] }
        Fold {
            id: app
            required property string modelData
            readonly property var rule: { Config.notifRules; return JournalState.rule(modelData) }
            readonly property var modes: [{ key: "", label: Config.t("control.notifModeNormal") }, { key: "quiet", label: Config.t("control.notifModeQuiet") }, { key: "always", label: Config.t("control.notifModeAlways") }]
            label: modelData
            hint: [rule.mode ? modes.find(function(m) { return m.key === rule.mode }).label : "", rule.secs ? rule.secs + " s" : "", rule.keep ? "" : Config.t("control.notifNotKept")].filter(function(x) { return x }).join(" · ")
            PickRow { options: app.modes; value: app.rule.mode; onPicked: function(k) { JournalState.setRule(app.modelData, "mode", k) } }
            PickRow { live: app.rule.mode !== "quiet"; label: Config.t("control.notifSecs"); options: [{ key: "0", label: Config.t("control.notifSecsUsual") }, { key: "3", label: "3 s" }, { key: "10", label: "10 s" }, { key: "30", label: "30 s" }]; value: "" + app.rule.secs; onPicked: function(k) { JournalState.setRule(app.modelData, "secs", +k) } }
            ToggleRow { label: Config.t("control.notifKeep"); value: app.rule.keep; onChanged: function(v) { JournalState.setRule(app.modelData, "keep", v) } }
        }
    }
}
