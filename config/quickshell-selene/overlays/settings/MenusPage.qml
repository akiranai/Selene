import ".."
import "../.."
import Quickshell
import QtQuick

// Settings · Menus: what is behind them, launcher, console, window switcher, sizes. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 8
    readonly property bool pictured: Config.cosmicBackdrop && Config.menuScene === "picture"
    function folders() { var h = Quickshell.env("HOME"); return [{ key: h, label: Config.t("control.fileRootHome") }, { key: h + "/Documents", label: Config.t("control.fileRootDocuments") }, { key: h + "/.config", label: Config.t("control.fileRootConfig") }] }

    Head { text: Config.t("control.cosmicTitle") }
    ToggleRow { key: "cosmicBackdrop"; label: Config.t("control.cosmicNebulaLabel"); hint: Config.t("control.cosmicNebulaHint") }
    PickRow { key: "menuScene"; live: Config.cosmicBackdrop; label: Config.t("control.menuScene"); hint: Config.t(Config.menuScene === "picture" ? "control.menuScenePictureHint" : "control.menuSceneLakeHint")
              options: [{ key: "lake", label: Config.t("control.menuSceneLake") }, { key: "picture", label: Config.t("control.menuScenePicture") }] }
    PathRow { key: "menuPicture"; ctl: page.ctl; shown: page.pictured; label: Config.t("control.menuPicture") }
    Flow { visible: page.pictured; width: parent.width; spacing: 6
        Repeater { model: ctl.wallpapers; WallThumb { required property string modelData; path: ctl.wpDir + modelData; sel: path === Config.menuPicture; onAct: Config.put("menuPicture", path) } } }
    SliderRow { key: "menuPictureBright"; shown: page.pictured; label: Config.t("control.lockBright"); from: 0.4; to: 1.6; suffix: "×" }
    PickRow { key: "cosmicAuroraColor"; label: Config.t("control.cosmicAuroraColor"); hint: Config.t("control.cosmicAuroraColorHint")
              options: [{ key: "#7fdcb0", label: Config.t("control.hueAurora") }, { key: "#8fd0ff", label: Config.t("control.hueCyan") }, { key: "#9d5bd2", label: Config.t("control.hueMagenta") }, { key: "#d4899a", label: Config.t("control.hueRose") }, { key: "#e2b96a", label: Config.t("control.hueGold") }] }
    PickRow { key: "clockOpening"; label: Config.t("control.clockOpening"); hint: Config.t("control.clockOpeningHint")
              options: [{ key: "both", label: Config.t("control.clockOpeningBoth") }, { key: "starlight", label: Config.t("control.clockOpeningStarlight") }, { key: "eclipse", label: Config.t("control.clockOpeningEclipse") }] }

    Head { text: Config.t("carousel.launcher") }
    Info { text: Config.t("control.cmdInfo") }
    PickRow { key: "menuIcons"; label: Config.t("control.menuIcons"); hint: Config.t("control.menuIconsHint"); options: [{ key: "colour", label: Config.t("control.menuIconsColour") }, { key: "silver", label: Config.t("control.menuIconsSilver") }] }
    PickRow { key: "paletteWebDefault"; label: Config.t("control.cmdWebDefault"); options: [{ key: "duckduckgo", label: "DuckDuckGo" }, { key: "google", label: "Google" }, { key: "brave", label: "Brave" }] }
    PickRow { key: "paletteFileRoot"; label: Config.t("control.cmdFileRoot"); options: page.folders() }
    ToggleRow { key: "fileHidden"; label: Config.t("control.fileHidden"); hint: Config.t("control.fileHiddenHint") }

    Head { text: Config.t("control.clipboardTitle") }
    ToggleRow { key: "pasteDirect"; label: Config.t("control.pasteDirect"); hint: Config.t("control.pasteDirectHint") }

    Head { text: Config.t("carousel.console") }
    ToggleRow { key: "consoleCava"; live: Config.has("cava"); label: Config.t("control.consoleCavaLabel"); hint: Config.t("control.consoleCavaHint") }
    ToggleRow { key: "consoleParticles"; live: Config.consoleCava && Config.has("cava"); label: Config.t("control.consoleParticles") }
    ToggleRow { key: "consoleAlbumArt"; label: Config.t("control.consoleAlbumArt"); hint: Config.t("control.consoleAlbumArtHint") }

    Head { text: Config.t("control.switcherTitle") }
    ToggleRow { key: "switcherShow"; label: Config.t("control.switcherShow"); hint: Config.t("control.switcherShowHint") }

    Head { text: Config.t("control.sizesTitle") }
    Fold { label: Config.t("control.scalesMenuSize"); hint: Config.t("control.scalesHint")
        Repeater {
            model: [["launcher", Config.t("control.sizeLauncher")], ["console", Config.t("control.sizeConsole")], ["calendar", Config.t("control.sizeCalendar")], ["workspaces", Config.t("control.sizeWorkspaces")],
                    ["meteore", Config.t("control.sizeMeteore")], ["skychart", Config.t("control.sizeSkychart")], ["astrolabe", Config.t("control.sizeAstrolabe")], ["power", Config.t("control.sizePower")],
                    ["switcher", Config.t("control.sizeSwitcher")], ["journal", Config.t("control.sizeJournal")], ["shortcuts", Config.t("control.sizeShortcuts")], ["settings", Config.t("control.sizeSettings")]]
            SliderRow { required property var modelData; key: "menuScales"; part: modelData[0]; usual: 1; label: modelData[1]; from: 0.5; to: 2; suffix: "×"; late: part === "settings" }
        }
    }
}
