import ".."
import "../.."
import Quickshell
import QtQuick

// Settings · Lock and sleep. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 6
    readonly property bool tree: Config.lockScene === "tree"
    Head { text: Config.t("control.idleTitle") }
    ToggleRow { key: "screensaver"; label: Config.t("control.screensaver") }
    PickRow { key: "saverScene"; live: Config.screensaver; label: Config.t("control.saverScene"); hint: Config.t(Config.saverScene === "night" ? "control.saverSceneNightHint" : "control.saverSceneWindowsHint")
              options: [{ key: "windows", label: Config.t("control.saverSceneWindows") }, { key: "night", label: Config.t("control.saverSceneNight") }] }
    SliderRow { key: "idleScreensaverMin"; live: Config.screensaver; label: Config.t("control.idleScreensaverDelay"); hint: Config.idleScreensaverMin >= Config.idleLockMin ? Config.t("control.idleScreensaverLate") : ""; from: 1; to: 30; step: 1; suffix: " min" }
    SliderRow { key: "idleLockMin"; label: Config.t("control.idleLockDelay"); from: 1; to: 60; step: 1; suffix: " min" }
    SliderRow { key: "idleDpmsMin"; label: Config.t("control.idleDpmsDelay"); from: 1; to: 60; step: 1; suffix: " min" }
    ToggleRow { key: "idleGameHold"; label: Config.t("control.idleGame"); hint: Config.t("control.idleGameHint") }
    PickRow { key: "idleSuspendMin"; number: true; label: Config.t("control.idleSuspend"); hint: Config.idleSuspendMin > 0 && Config.idleSuspendMin <= Config.idleLockMin ? Config.t("control.idleSuspendLate") : ""; options: [{ key: "0", label: Config.t("control.idleSuspendNever") }, { key: "20", label: "20 min" }, { key: "45", label: "45 min" }, { key: "90", label: "1 h 30" }] }
    ToggleRow { label: Config.t("control.keepAwakeLabel"); hint: LunarConsoleState.keepAwakeText ? Config.t("control.keepAwakeLeft").replace("%1", LunarConsoleState.keepAwakeText) : Config.t("control.keepAwakeHint"); value: LunarConsoleState.keepAwake; onChanged: function(v) { LunarConsoleState.keepAwake = v } }
    PickRow { holds: true; label: Config.t("control.keepAwakeFor"); options: [{ key: "30", label: "30 min" }, { key: "60", label: "1 h" }, { key: "120", label: "2 h" }, { key: "240", label: "4 h" }]; onPicked: function(k) { LunarConsoleState.keepAwakeFor(+k) } }

    Head { text: Config.t("control.lockTitle") }
    PickRow { key: "lockScene"; label: Config.t("control.lockScene"); hint: Config.t(page.tree ? "control.lockSceneTreeHint" : Config.lockScene === "picture" ? "control.lockScenePictureHint" : "control.lockSceneNebulaHint")
              options: [{ key: "tree", label: Config.t("control.lockSceneTree") }, { key: "picture", label: Config.t("control.lockScenePicture") }, { key: "nebula", label: Config.t("control.lockSceneNebula") }] }
    PickRow { key: "lockSeason"; shown: page.tree; label: Config.t("control.lockSeason"); options: [{ key: "turn", label: Config.t("control.lockSeasonTurn") }, { key: "year", label: Config.t("control.lockSeasonYear") }, { key: "blossom", label: Config.t("control.lockSeasonBlossom") }] }
    ToggleRow { key: "lockWeather"; shown: page.tree; label: Config.t("control.lockWeather"); hint: Config.t("control.lockWeatherHint") }
    ToggleRow { key: "lockFireflies"; shown: page.tree; label: Config.t("control.lockFireflies"); hint: Config.t("control.lockFirefliesHint") }
    ToggleRow { key: "lockSurprises"; shown: page.tree; label: Config.t("control.lockSurprises"); hint: Config.t("control.lockSurprisesHint") }
    PathRow { key: "lockPicture"; ctl: page.ctl; shown: Config.lockScene === "picture"; label: Config.t("control.lockPicture") }
    Flow { visible: Config.lockScene === "picture"; width: parent.width; spacing: 6
        Repeater { model: ctl.wallpapers; WallThumb { required property string modelData; path: ctl.wpDir + modelData; sel: path === Config.lockPicture; onAct: Config.put("lockPicture", path) } } }
    SliderRow { key: "lockBackdropBright"; label: Config.t("control.lockBright"); from: 0.4; to: 1.6; suffix: "×" }
    PathRow { key: "lockChibi"; ctl: page.ctl; label: Config.t("control.lockChibi"); hint: Config.t("control.lockChibiHint") }
    ToggleRow { key: "lockFingerprint"; live: Config.has("fprintd-list"); label: Config.t("control.lockFingerprint"); hint: Config.t(live ? "control.lockFingerprintHint" : "control.lockFingerprintMissing") }

    Head { text: Config.t("control.previewTitle") }
    Info { text: Config.t("control.previewHint") }
    Row { spacing: 8
        SelButton { label: Config.t("control.lockTest"); onAct: Quickshell.execDetached(["qs", "ipc", "-c", "selene", "call", "lockpreview", "toggle"]) }
        SelButton { label: Config.t("control.idleTest"); live: Config.screensaver; onAct: { ctl.close(); ctl.testIdleSoon() } } }
}
