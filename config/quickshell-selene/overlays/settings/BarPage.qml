import ".."
import "../.."
import QtQuick

// Settings · Bar: what it shows, its clock, light and moon. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    required property var ctl
    spacing: 4
    Head { text: Config.t("control.barShows") }
    ToggleRow { key: "barTray"; label: Config.t("control.barTray"); hint: Config.t("control.barTrayHint") }
    ToggleRow { key: "barWeather"; label: Config.t("control.barWeather") }
    ToggleRow { key: "barNet"; label: Config.t("control.barNet"); hint: Config.t("control.barNetHint") }
    ToggleRow { key: "barEthernet"; label: Config.t("control.barEthernet") }
    ToggleRow { key: "deviceBattery"; shown: Devices.batteries.length > 0; label: Config.t("control.deviceBattery"); hint: Config.t("control.deviceBatteryHint") }
    ToggleRow { key: "barDrives"; label: Config.t("control.barDrives"); hint: Config.t("control.barDrivesHint") }
    ToggleRow { key: "barHidden"; label: Config.t("control.barHidden"); hint: Config.t("control.barHiddenHint") }
    ToggleRow { key: "barClaude"; label: Config.t("control.barClaude"); hint: Config.t("control.barClaudeHint") }
    ToggleRow { key: "barSync"; label: Config.t("control.barSync"); hint: Config.t("control.barSyncHint") }

    Head { text: Config.t("control.clockTitle") }
    ToggleRow { key: "barClock24"; label: Config.t("control.barClock24Label"); hint: Config.t("control.barClock24Hint") }
    ToggleRow { key: "barClockSeconds"; label: Config.t("control.barClockSeconds") }

    Head { text: Config.t("control.barLook") }
    PickRow { key: "barShape"; shown: Ornaments.engraved; label: Config.t("control.barShape"); hint: Config.t("control.barShapeHint"); options: [{ key: "line", label: Config.t("control.barShapeLine") }, { key: "panes", label: Config.t("control.barShapePanes") }] }
    SliderRow { key: "barAlpha"; label: Config.t("hypr.bar"); hint: Config.t("control.solidHint"); from: 0.1; to: 1; step: 0.01; shows: 100; suffix: " %" }
    SliderRow { key: "barSheen"; label: Config.t("control.barSheen"); shows: 100; suffix: " %" }
    SliderRow { key: "barSheenSpeed"; live: Config.barSheen > 0; label: Config.t("control.barSheenSpeed"); to: 2; suffix: "×" }

    Head { text: Config.t("control.moonTitle") }
    SliderRow { key: "moonGlow"; label: Config.t("control.moonGlow"); shows: 100; suffix: " %" }
    SliderRow { key: "moonHaloSpeed"; live: Config.moonGlow > 0; label: Config.t("control.moonHaloSpeed"); from: 0.5; to: 2; suffix: "×" }
    ToggleRow { key: "barPulse"; live: Config.has("cava"); label: Config.t("control.barPulse"); hint: Config.t("control.barPulseHint") }
    SliderRow { key: "moonPulse"; live: Config.barPulse && Config.has("cava"); label: Config.t("control.moonPulse"); to: 2; suffix: "×" }
    ColorPick { key: "moonGlowColor"; label: Config.t("control.moonGlowColor") }
    ColorPick { key: "moonMaria"; label: Config.t("control.moonMaria") }
    ColorPick { key: "moonEarthshine"; label: Config.t("control.moonEarthshine") }
}
