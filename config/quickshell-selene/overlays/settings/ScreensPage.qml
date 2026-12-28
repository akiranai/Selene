import ".."
import "../.."
import QtQuick

// Settings · Screens: place and size (ScreensPanel), brightness, night light, colour filter, recording. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    readonly property var s: LunarConsoleState
    readonly property bool records: Config.has("gpu-screen-recorder")
    readonly property bool trying: desk.secs > 0
    function answer(keep) { desk.run(keep ? "keep" : "revert") }
    ScreensPanel { id: desk; width: parent.width; shown: page.visible && ctl.visible }
    PickRow { opt: "misc:vrr"; number: true; label: Config.t("hypr.vrr"); hint: Config.t("hypr.vrrHint"); options: [0, 1, 2, 3].map(function(k) { return { key: "" + k, label: Config.t("hypr.vrr" + k) } }) }

    Head { text: Config.t("control.brightTitle") }
    Info { visible: !s.canBright; text: Config.t("control.brightUnavailable") }
    ToggleRow { key: "brightAuto"; live: s.canBright; label: Config.t("control.brightAuto"); hint: Config.t("control.brightAutoHint"); onChanged: function(v) { if (v) { Config.put("brightPart", ""); s.reconcileBright() } } }
    SliderRow { key: "brightDay"; live: s.canBright && Config.brightAuto; label: Config.t("control.brightDay"); from: 5; to: 100; step: 1; suffix: " %" }
    SliderRow { key: "brightNight"; live: s.canBright && Config.brightAuto; label: Config.t("control.brightNight"); from: 5; to: 100; step: 1; suffix: " %" }
    // the level of now counts at once, also when it goes back to the original value
    Connections { target: Config
        function onBrightDayChanged() { if (Config.brightAuto && Config.brightPart === "day") s.setBrightness(Config.brightDay) }
        function onBrightNightChanged() { if (Config.brightAuto && Config.brightPart === "night") s.setBrightness(Config.brightNight) } }
    Info { visible: each.count > 0; text: Config.t("control.brightEach") }
    Repeater { id: each; model: s.brightScreens.length > 1 ? s.brightScreens : []
        SliderRow { required property string modelData; label: ctl.screenName(modelData); from: 1; to: 100; step: 1; suffix: " %"; value: s.screenLevel(modelData); onMoved: function(v) { s.setScreenLevel(modelData, v) } } }

    Head { text: Config.t("control.nightTitle") }
    PickRow { key: "nightMode"; live: s.nightAvailable; label: Config.t("control.nightMode"); hint: Config.t(s.nightAvailable ? "control.nightInfo" : "control.nightUnavailable")
              options: [{ key: "off", label: Config.t("control.nightModeOff") }, { key: "manual", label: Config.t("control.nightModeManual") }, { key: "auto", label: Config.t("control.nightModeAuto") }, { key: "custom", label: Config.t("control.nightModeCustom") }] }
    TimeRow { shown: Config.nightMode === "custom"; keys: ["nightStart", "nightEnd"]; live: s.nightAvailable; label: Config.t("control.nightTimes") }
    SliderRow { key: "nightTemp"; live: s.nightAvailable && Config.nightMode !== "off"; label: Config.t("control.nightTemp"); hint: Config.t("control.nightTempHint"); from: 2500; to: 6000; step: 100; suffix: " K" }

    Head { text: Config.t("filter.title") }
    PickRow { key: "screenFilter"; label: Config.t("filter.pick"); hint: Config.t("filter.info"); options: [{ key: "", label: Config.t("filter.off") }].concat(ScreenFilter.names.map(function(k) { return { key: k, label: Config.t("filter." + k) } })) }

    Head { text: Config.t("control.recordTitle") }
    Info { text: Config.t(page.records ? "control.recordInfo" : "control.recordMissing") }
    PickRow { key: "recordTarget"; live: page.records; label: Config.t("control.recordTarget"); options: [{ key: "focused", label: Config.t("control.recordTargetFocused") }, { key: "all", label: Config.t("control.recordTargetAll") }, { key: "region", label: Config.t("control.recordTargetRegion") }] }
    PickRow { key: "recordFps"; number: true; live: page.records; label: Config.t("control.recordFps"); options: [{ key: "30", label: "30" }, { key: "60", label: "60" }, { key: "120", label: "120" }] }
    ToggleRow { key: "recordAudio"; live: page.records; label: Config.t("control.recordAudioLabel") }
    ToggleRow { key: "recordMic"; live: page.records; label: Config.t("control.recordMic"); hint: Config.t("control.recordMicHint") }
    ToggleRow { key: "replayOn"; live: page.records; label: Config.t("control.replayOn"); hint: Config.t("control.replayOnHint") }
    PickRow { key: "replaySeconds"; number: true; live: page.records && Config.replayOn; label: Config.t("control.replaySeconds"); options: [{ key: "15", label: "15 s" }, { key: "30", label: "30 s" }, { key: "60", label: "1 min" }, { key: "120", label: "2 min" }] }
}
