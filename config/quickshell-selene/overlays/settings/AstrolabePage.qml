import ".."
import "../.."
import QtQuick

// Settings · Astrolabe, the system monitor. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    required property var ctl
    spacing: 4
    Info { text: Config.t("control.astroInfo") }
    Head { text: Config.t("control.astroModules") }
    Repeater {
        model: [["cpu", Config.t("control.astroModCpu")], ["gpu", Config.t("control.astroModGpu")], ["ram", Config.t("control.astroModRam")], ["swap", Config.t("control.astroModSwap")],
                ["disk", Config.t("control.astroModDisk")], ["net", Config.t("control.astroModNet")], ["temp", Config.t("control.astroModTemp")], ["bat", Config.t("control.astroModBat")]]
        ToggleRow { required property var modelData; key: "astrolabeModules"; part: modelData[0]; usual: true; label: modelData[1] }
    }
    ToggleRow { key: "astrolabeHideBattery"; live: Config.astrolabeModules.bat !== false; label: Config.t("control.astroHideBattery") }

    Head { text: Config.t("control.astroData") }
    PickRow { key: "astrolabeRefresh"; number: true; label: Config.t("control.astroRefreshLabel"); options: [["0.5", Config.t("control.astroRefreshHalf")], ["1", "1 s"], ["2", "2 s"], ["5", "5 s"]].map(function(o) { return { key: o[0], label: o[1] } }) }
    PickRow { key: "astrolabeTempUnit"; label: Config.t("control.astroTempUnit"); options: [{ key: "celsius", label: "°C" }, { key: "fahrenheit", label: "°F" }] }
    ToggleRow { key: "astrolabeActivity"; label: Config.t("control.astroActivityLabel"); hint: Config.t("control.astroActivityHint") }
    PickRow { key: "astrolabeTopCount"; number: true; live: Config.astrolabeActivity; label: Config.t("control.astroProcShown"); options: ["3", "5", "8", "10"].map(function(k) { return { key: k, label: k } }) }
    PickRow { key: "astrolabeTopSort"; live: Config.astrolabeActivity; label: Config.t("control.astroProcSort"); options: [{ key: "cpu", label: Config.t("control.astroSortCpu") }, { key: "mem", label: Config.t("control.astroSortMem") }] }
    ToggleRow { key: "astrolabeHistory"; label: Config.t("control.astroHistoryLabel"); hint: Config.t("control.astroHistoryHint") }

    Head { text: Config.t("control.astroDecor") }
    ToggleRow { key: "astrolabeColorLoad"; label: Config.t("control.astroColorLoadLabel"); hint: Config.t("control.astroColorLoadHint") }
    // the painted clock has its own ring and no lines between the stars (Astrolabe.qml)
    ToggleRow { key: "astrolabeTickRing"; shown: Config.menuScene === "nebula"; label: Config.t("control.astroTickRingLabel"); hint: Config.t("control.astroTickRingHint") }
    ToggleRow { key: "astrolabeLinks"; shown: Config.menuScene === "nebula"; label: Config.t("control.astroLinks") }
}
