import ".."
import "../.."
import QtQuick

// Settings · Wallpaper: painted, own and live ones, favourites, changing by itself. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 8
    readonly property string on: ctl.wpFor(ctl.wpScreen)                          // the wallpaper there now
    readonly property bool lwe: ctl.lweInstalled && Config.liveWallpaperEnabled
    function lw(k) { return ctl.lwSetting(ctl.wpScreen, k) }
    function lwPut(k, v) { ctl.lwSet(ctl.wpScreen, k, v) }
    component Plus: Rectangle {
        id: plus
        property string label: ""
        property bool stop: true
        signal act()
        function press() { act() }
        width: 104; height: 60; radius: 8; color: at.containsMouse ? Theme.tint(Theme.gold, 0.14) : Theme.indigo; border.width: 1; border.color: at.containsMouse ? Theme.tint(Theme.gold, 0.6) : Theme.panelBorder
        Text { textFormat: Text.PlainText; anchors.centerIn: parent; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: "+ " + plus.label; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
        MouseArea { id: at; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: plus.act() }
    }

    PickRow { shown: ctl.screenOpts.length > 1; label: Config.t("control.screenLabel"); hint: Config.t("control.wallpaperMultiScreen"); options: ctl.screenOpts; value: ctl.wpScreen; onPicked: function(k) { ctl.wpScreen = k } }

    Head { text: Config.t("control.wallPainted") }
    Info { text: Config.t("control.wallPaintedInfo") }
    Flow { width: parent.width; spacing: 10
        Repeater { model: WallpaperState.paintedOnes
            WallThumb { required property string modelData; path: modelData; caption: Config.t("control.wall-" + modelData.slice(7)); sel: page.on === path; onAct: WallpaperState.apply(path, ctl.wpScreen) } } }
    SliderRow { key: "liveWallpaperFps"; live: WallpaperState.painted(page.on); label: Config.t("control.wallPaintedFps"); hint: Config.t("control.wallPaintedFpsHint"); from: 15; to: 60; step: 5; suffix: " fps" }

    Head { text: Config.t("control.wallpaperTitle") }
    Info { visible: ctl.wallpapers.length === 0; text: Config.t("control.wallpaperEmpty") }
    Flow { width: parent.width; spacing: 10
        Repeater { model: ctl.wallpapers
            WallThumb { required property string modelData; path: ctl.wpDir + modelData; sel: page.on === path; onAct: WallpaperState.apply(path, ctl.wpScreen) } }
        Plus { label: Config.t("control.wallpaperImport"); onAct: ctl.importWallpaper(ctl.wpScreen) } }

    Head { text: Config.t("control.wallFavs") }
    Info { text: Config.t("control.wallFavsInfo") }
    Flow { width: parent.width; spacing: 10
        Repeater { model: WallpaperState.favourites
            WallThumb { required property var modelData; known: ctl.liveWallpapers; keepable: true; path: modelData.path; caption: modelData.palette || Config.t("control.wallNoPalette"); sel: page.on === path
                        onAct: WallpaperState.wear(modelData, ctl.wpScreen); onDrop: WallpaperState.drop(path) } }
        Plus { label: Config.t("control.wallKeep"); onAct: WallpaperState.keep(page.on) } }

    Head { text: Config.t("control.wallAutoTitle") }
    PickRow { key: "wallAuto"; label: Config.t("control.wallAuto"); hint: Config.wallAuto === "hours" ? Config.t("control.wallHoursInfo") : Config.wallAuto === "turn" ? Config.t("control.wallTurnInfo") : ""
              options: [{ key: "off", label: Config.t("control.wallOff") }, { key: "hours", label: Config.t("control.wallHours") }, { key: "turn", label: Config.t("control.wallTurn") }] }
    Flow { visible: Config.wallAuto === "hours"; width: parent.width; spacing: 10
        Repeater { model: ["dawn", "day", "dusk", "night"]
            WallThumb { required property string modelData; known: ctl.liveWallpapers; keepable: true; path: (Config.wallHours || ({}))[modelData] || ""; caption: Config.t("control.wall-" + modelData)
                        onAct: WallpaperState.setHour(modelData, page.on); onDrop: WallpaperState.setHour(modelData, "") } } }
    PickRow { key: "wallEvery"; number: true; shown: Config.wallAuto === "turn"; label: Config.t("control.wallEvery"); options: [{ key: "30", label: "30 min" }, { key: "60", label: "1 h" }, { key: "180", label: "3 h" }, { key: "1440", label: Config.t("control.wallDaily") }] }
    PickRow { key: "wallTransition"; label: Config.t("control.wallTransition"); options: ["moonrise", "aurora", "stardust", "comet", "surprise", "fade"].map(function(k) { return { key: k, label: Config.t("control.wallWay-" + k) } }) }

    // ── live wallpapers (Wallpaper Engine), per the screen chosen above ──
    Head { text: Config.t("control.liveWallpaperTitle") }
    ToggleRow { key: "liveWallpaperEnabled"; live: ctl.lweInstalled; label: Config.t("control.liveWallpaperEnableLabel"); hint: Config.t(ctl.lweInstalled ? "control.liveWallpaperEnableHint" : "control.liveWallpaperNotInstalled") }
    Info { visible: page.lwe && ctl.liveWallpapers.length === 0; text: Config.t("control.liveWallpaperEmpty") }
    Flow { visible: page.lwe; width: parent.width; spacing: 10
        Repeater { model: ctl.liveWallpapers
            WallThumb { required property var modelData; known: ctl.liveWallpapers; path: "we:" + modelData.id; caption: modelData.title; sel: page.on === path; onAct: WallpaperState.apply(path, ctl.wpScreen) } } }
    Fold { visible: page.lwe; label: Config.t("control.liveWallpaperMore"); hint: Config.t(ctl.screenOpts.length > 1 ? "control.liveWallpaperPerScreen" : "control.liveWallpaperMoreHint")
        ToggleRow { label: Config.t("control.liveWallpaperAudioLabel"); hint: Config.t("control.liveWallpaperAudioHint"); value: page.lw("audio"); own: value !== ctl.lwCommon("audio"); function undo() { page.lwPut("audio") } onChanged: function(v) { page.lwPut("audio", v) } }
        SliderRow { live: page.lw("audio") === true; label: Config.t("control.lweVolume"); to: 100; step: 5; suffix: " %"; value: page.lw("volume"); own: value !== ctl.lwCommon("volume"); function undo() { page.lwPut("volume") } onMoved: function(v) { page.lwPut("volume", v) } }
        PickRow { label: Config.t("control.lwePause"); options: [{ key: "always", label: Config.t("control.lwePauseAlways") }, { key: "active", label: Config.t("control.lwePauseActive") }, { key: "never", label: Config.t("control.lwePauseNever") }]
                  value: page.lw("pause"); own: value !== ctl.lwCommon("pause"); function undo() { page.lwPut("pause") } onPicked: function(k) { page.lwPut("pause", k) } }
        SliderRow { label: Config.t("control.liveWallpaperFpsLabel"); from: 15; to: 60; step: 5; suffix: " fps"; value: page.lw("fps"); own: value !== ctl.lwCommon("fps"); function undo() { page.lwPut("fps") } onMoved: function(v) { page.lwPut("fps", v) } }
        PickRow { label: Config.t("control.liveWallpaperScaleLabel"); options: [{ key: "default", label: Config.t("control.liveScaleDefault") }, { key: "fill", label: Config.t("control.liveScaleFill") }, { key: "fit", label: Config.t("control.liveScaleFit") }, { key: "stretch", label: Config.t("control.liveScaleStretch") }]
                  value: page.lw("scale"); own: value !== ctl.lwCommon("scale"); function undo() { page.lwPut("scale") } onPicked: function(k) { page.lwPut("scale", k) } }
        ToggleRow { label: Config.t("control.lweMouse"); hint: Config.t("control.lweMouseHint"); value: page.lw("mouse"); own: value !== ctl.lwCommon("mouse"); function undo() { page.lwPut("mouse") } onChanged: function(v) { page.lwPut("mouse", v) } }
        ToggleRow { label: Config.t("control.lweParallax"); value: page.lw("parallax"); own: value !== ctl.lwCommon("parallax"); function undo() { page.lwPut("parallax") } onChanged: function(v) { page.lwPut("parallax", v) } }
        ToggleRow { label: Config.t("control.lweParticles"); value: page.lw("particles"); own: value !== ctl.lwCommon("particles"); function undo() { page.lwPut("particles") } onChanged: function(v) { page.lwPut("particles", v) } }
    }
    // what the wallpaper itself lets one change
    Fold { visible: page.lwe && ctl.weActiveId(ctl.wpScreen) !== ""; label: Config.t("control.lweProps"); onOpenChanged: if (open) ctl.loadWeProps(ctl.weActiveId(ctl.wpScreen))
        Info { visible: ctl.wePropsLoading || ctl.weProps.length === 0; text: Config.t(ctl.wePropsLoading ? "control.lwePropsLoading" : "control.lwePropsEmpty") }
        Repeater { model: ctl.weProps
            Loader { id: prop; required property var modelData; width: parent.width; sourceComponent: modelData.type === "boolean" ? yes : modelData.type === "slider" ? number : colour
                Component { id: yes; ToggleRow { label: prop.modelData.label; value: ["1", "true"].indexOf(ctl.weProp(prop.modelData)) >= 0; own: ctl.weOwn(prop.modelData.name) !== undefined; function undo() { ctl.setWeProp(prop.modelData.name) } onChanged: function(v) { ctl.setWeProp(prop.modelData.name, v ? "1" : "0") } } }
                Component { id: number; SliderRow { label: prop.modelData.label; from: prop.modelData.min; to: prop.modelData.max; step: prop.modelData.step > 0 ? prop.modelData.step : 0.1; value: parseFloat(ctl.weProp(prop.modelData)) || 0; own: ctl.weOwn(prop.modelData.name) !== undefined; function undo() { ctl.setWeProp(prop.modelData.name) } onMoved: function(v) { ctl.setWeProp(prop.modelData.name, "" + v) } } }
                Component { id: colour; ColorPick { label: prop.modelData.label; value: ctl.weColorToHex(ctl.weProp(prop.modelData)); own: ctl.weOwn(prop.modelData.name) !== undefined; function undo() { ctl.setWeProp(prop.modelData.name) } onPicked: function(c) { ctl.setWeProp(prop.modelData.name, ctl.hexToWeColor(c)) } } } } }
        SelButton { visible: !ctl.wePropsLoading && ctl.weProps.length > 0; label: Config.t("control.lwePropsReset"); onAct: ctl.resetWeProps(ctl.weActiveId(ctl.wpScreen)) }
    }
}
