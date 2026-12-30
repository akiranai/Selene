import ".."
import "../.."
import Quickshell
import QtQuick

// Settings · Menus: what is behind them, launcher, console, window switcher, sizes, the nebula. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 8
    readonly property bool lake: Config.menuScene !== "nebula"
    readonly property bool pictured: Config.cosmicBackdrop && (!Config.switcherPainted || Config.skyImage("disc") !== "" || Config.skyImage("lock") !== "")      // some sky shows a picture
    function folders() { var h = Quickshell.env("HOME"); return [{ key: h, label: Config.t("control.fileRootHome") }, { key: h + "/Documents", label: Config.t("control.fileRootDocuments") }, { key: h + "/.config", label: Config.t("control.fileRootConfig") }] }

    Head { text: Config.t("control.cosmicTitle") }
    PickRow { key: "menuScene"; label: Config.t("control.menuScene"); hint: Config.t(page.lake ? "control.menuSceneLakeHint" : "control.menuSceneNebulaHint")
              options: [{ key: "lake", label: Config.t("control.menuSceneLake") }, { key: "nebula", label: Config.t("control.menuSceneNebula") }] }
    ToggleRow { key: "cosmicBackdrop"; label: Config.t("control.cosmicNebulaLabel"); hint: Config.t("control.cosmicNebulaHint") }
    PickRow { key: "clockOpening"; shown: page.lake; label: Config.t("control.clockOpening"); hint: Config.t("control.clockOpeningHint")
              options: [{ key: "both", label: Config.t("control.clockOpeningBoth") }, { key: "starlight", label: Config.t("control.clockOpeningStarlight") }, { key: "eclipse", label: Config.t("control.clockOpeningEclipse") }] }

    Head { text: Config.t("carousel.launcher") }
    Info { text: Config.t("control.cmdInfo") }
    PickRow { key: "menuIcons"; shown: page.lake; label: Config.t("control.menuIcons"); hint: Config.t("control.menuIconsHint"); options: [{ key: "colour", label: Config.t("control.menuIconsColour") }, { key: "silver", label: Config.t("control.menuIconsSilver") }] }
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
    ToggleRow { key: "switcherPainted"; label: Config.t("control.switcherPainted"); hint: Config.t("control.switcherPaintedHint") }
    ToggleRow { key: "switcherShow"; live: Config.switcherPainted; label: Config.t("control.switcherShow"); hint: Config.t("control.switcherShowHint") }

    Head { text: Config.t("control.sizesTitle") }
    Fold { label: Config.t("control.scalesMenuSize"); hint: Config.t("control.scalesHint")
        Repeater {
            model: [["launcher", Config.t("control.sizeLauncher")], ["console", Config.t("control.sizeConsole")], ["calendar", Config.t("control.sizeCalendar")], ["workspaces", Config.t("control.sizeWorkspaces")],
                    ["meteore", Config.t("control.sizeMeteore")], ["skychart", Config.t("control.sizeSkychart")], ["astrolabe", Config.t("control.sizeAstrolabe")], ["power", Config.t("control.sizePower")],
                    ["switcher", Config.t("control.sizeSwitcher")], ["journal", Config.t("control.sizeJournal")], ["shortcuts", Config.t("control.sizeShortcuts")], ["settings", Config.t("control.sizeSettings")]]
            SliderRow { required property var modelData; key: "menuScales"; part: modelData[0]; usual: 1; label: modelData[1]; from: 0.5; to: 2; suffix: "×"; late: part === "settings" }
        }
    }

    // ── the earlier sky: behind the windows of the screen saver, and wherever the nebula is chosen ──
    Head { text: Config.t("control.nebulaTitle") }
    Info { text: Config.t("control.nebulaHint") }
    Fold { label: Config.t("control.nebulaLook"); hint: Config.t("control.nebulaLookHint")
        Repeater {
            model: [["cosmicIntensity", Config.t("control.cosmicIntensity"), 0, 1], ["cosmicVibrance", Config.t("control.cosmicVibrance"), 0, 2], ["cosmicDetail", Config.t("control.cosmicDetail"), 0.5, 2],
                    ["cosmicHeart", Config.t("control.cosmicHeart"), 0, 1], ["cosmicVignette", Config.t("control.cosmicVignette"), 0, 1], ["cosmicDrift", Config.t("control.cosmicDrift"), 0, 2],
                    ["cosmicAurora", Config.t("control.cosmicAurora"), 0, 2], ["cosmicAuroraSpeed", Config.t("control.cosmicAuroraSpeed"), 0, 2]]
            SliderRow { required property var modelData; key: modelData[0]; label: modelData[1]; from: modelData[2]; to: modelData[3]; suffix: "×"; live: Config.cosmicBackdrop && (modelData[0] !== "cosmicAuroraSpeed" || Config.cosmicAurora > 0) }
        }
        ToggleRow { key: "cosmicStars"; live: Config.cosmicBackdrop; label: Config.t("control.cosmicStars") }
        SliderRow { key: "cosmicStarDensity"; live: Config.cosmicBackdrop && Config.cosmicStars; label: Config.t("control.cosmicStarDensity"); to: 2; suffix: "×" }
        SliderRow { key: "cosmicMeteors"; live: Config.cosmicBackdrop; label: Config.t("control.cosmicMeteors"); to: 2; suffix: "×" }
        SliderRow { key: "cosmicMeteorBright"; live: Config.cosmicBackdrop && Config.cosmicMeteors > 0; label: Config.t("control.cosmicMeteorBright"); to: 2; suffix: "×" }
        SliderRow { key: "cosmicMeteorTrail"; live: Config.cosmicBackdrop && Config.cosmicMeteors > 0; label: Config.t("control.cosmicMeteorTrail"); to: 2; suffix: "×" }
        ToggleRow { key: "weatherReactive"; live: Config.cosmicBackdrop; label: Config.t("control.weatherReactive"); hint: Config.t("control.weatherReactiveHint") }
    }
    PickRow { key: "cosmicAuroraColor"; label: Config.t("control.cosmicAuroraColor"); hint: Config.t("control.cosmicAuroraColorHint")
              options: [{ key: "#7fdcb0", label: Config.t("control.hueAurora") }, { key: "#8fd0ff", label: Config.t("control.hueCyan") }, { key: "#9d5bd2", label: Config.t("control.hueMagenta") }, { key: "#d4899a", label: Config.t("control.hueRose") }, { key: "#e2b96a", label: Config.t("control.hueGold") }] }
    Fold { label: Config.t("control.skyTitle"); hint: Config.t("control.skyTitleHint")
        Repeater {
            model: [["disc", Config.t("control.discSky"), Config.t("control.discSkyHint")], ["switcher", Config.t("control.switcherSky"), Config.t("control.switcherSkyHint")], ["lock", Config.t("control.lockSky"), Config.t("control.lockSkyHint")]]
            Column {
                id: sky
                required property var modelData
                readonly property string kind: modelData[0]
                readonly property string path: Config[kind + "Sky"]
                visible: kind !== "switcher" || !Config.switcherPainted
                width: parent.width; spacing: 8
                PathRow { ctl: page.ctl; keys: [sky.kind + "Sky", sky.kind + "SkyMoon", sky.kind + "SkyMoonFor"]; kind: sky.kind; label: sky.modelData[1]; hint: sky.modelData[2]; value: sky.path; shows: Config.skyImage(sky.kind); place: Config.t("control.skyDefault")
                          onGiven: function(t) { ctl.applySkyPick(sky.kind, t) } }
                Flow { width: parent.width; spacing: 6
                    SelButton { visible: ctl.currentWallpaperPath() !== ""; label: Config.t("control.skyUseWallpaper"); onAct: ctl.applySkyPick(sky.kind, ctl.currentWallpaperPath()) }
                    Repeater { model: ctl.wallpapers
                        WallThumb { required property string modelData; path: ctl.wpDir + modelData; sel: path === sky.path; onAct: ctl.applySkyPick(sky.kind, path) } } }
                SliderRow { key: sky.kind + "SkyTintAmount"; label: Config.t("control.skyTintAmount"); shows: 100; suffix: " %" }
                ColorPick { shown: Config[sky.kind + "SkyTintAmount"] > 0; key: sky.kind + "SkyTint"; label: Config.t("control.skyTintColor") }
                SliderRow { key: sky.kind + "SkyBlur"; label: Config.t("control.skyBlur"); shows: 100; suffix: " %" }
            }
        }
        ToggleRow { key: "skyDrift"; live: page.pictured; label: Config.t("control.skyDrift"); hint: Config.t("control.skyDriftHint") }
        SliderRow { key: "cosmicOverlayStrength"; live: page.pictured; label: Config.t("control.cosmicOverlayStrength"); to: 2; suffix: "×" }
    }
    // a pack's pictures: the person's own folder goes before the one that comes with Selene
    component Piece: Image {
        property string pack: ""; property string file: ""; property bool own: true
        source: pack ? "file://" + (own ? Quickshell.env("HOME") + "/.config/selene/decor/" : Quickshell.shellPath("assets/decor/")) + pack + "/" + file + ".png" : ""
        onStatusChanged: if (status === Image.Error && own) own = false
        width: 36; height: 36; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true
    }
    Fold { label: Config.t("control.decorTitle"); hint: Config.t("control.decorInfo")
        Flow { width: parent.width; spacing: 8
            Repeater { model: [""].concat(ctl.decorPacks)
                Rectangle { id: pack; required property string modelData; readonly property bool on: Config.decorPack === modelData; property bool stop: true
                    function press() { Config.put("decorPack", modelData) }
                    width: 110; height: 84; radius: 8; color: on ? Theme.tint(Theme.gold, 0.10) : Theme.tint(Theme.indigo, 0.5); border.width: 1; border.color: on ? Theme.gold : Theme.tint(Theme.crystal, near.hovered ? 0.7 : 0.3)
                    HoverHandler { id: near }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pack.press() }
                    Column { anchors.centerIn: parent; spacing: 5
                        Row { visible: pack.modelData !== ""; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8; Piece { pack: pack.modelData; file: "moon-cradle" } Piece { pack: pack.modelData; file: "rune-ring" } }
                        Text { visible: !pack.modelData; anchors.horizontalCenter: parent.horizontalCenter; text: "∅"; color: Theme.textSecondary; font.pixelSize: 24 }
                        Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; width: pack.width - 10; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: pack.modelData || Config.t("control.decorNone"); color: pack.on ? Theme.gold : Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS } } } } }
    }
}
