import ".."
import "../.."
import Quickshell
import QtQuick
import "../../paint-logic.js" as Paint

// Settings · Appearance: colours, palettes, text, language. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 8
    readonly property var have: Qt.fontFamilies().map(function(n) { return n.replace(/ \[.*\]$/, "") })      // "Name [Foundry]" when it is there twice
    function fonts(l) { return l.filter(function(n) { return have.indexOf(n) >= 0 }).map(function(n) { return { key: n, label: n } }) }

    Head { text: Config.t("control.coloursTitle") }
    ColorPick { key: "accent"; label: Config.t("control.accentColor"); hint: Config.t("control.accentHint"); wells: ["gold", "cyan", "magenta", "aurora", "rose", "crystal", "teal", "starlight"]; onPicked: ctl.ownAccent()
                keys: []; own: !Config.lunaison && !Qt.colorEqual(Config.accent, Config.paletteAccent); function undo() { Config.put("accent", Config.paletteAccent) } }      // the original one is that of the palette in use
    ToggleRow { key: "lunaison"; label: Config.t("control.lunaison"); hint: Config.t("control.lunaisonHint") }

    Head { text: Config.t("control.palettesTitle") }
    Info { text: Config.t("control.paletteInfo") }
    // its name; "" for Selene's own colours, "?" for others that are in no palette
    readonly property string inUse: (Config.palettes || []).some(function(p) { return p && p.name === Config.activePalette }) ? Config.activePalette : Object.keys(Config.paletteTokens || {}).length ? "?" : ""
    component Card: Rectangle {
        id: card
        property var pal: null                     // null: Selene's own colours
        readonly property bool on: page.inUse === (pal ? pal.name : "")
        property bool stop: true
        property bool marked: false
        function press() { if (pal) Config.applyPalette(pal); else Config.resetPalette() }
        function erase() { if (!pal) return; var n = pal.name; ctl.ask(Config.t("control.paletteDrop").replace("%1", n), function() { Config.deletePaletteEntry(n) }) }
        width: 168; height: 50; radius: 8; color: Theme.indigo; border.width: on ? 2 : 1; border.color: on ? Theme.accent : over.hovered ? Theme.tint(Theme.gold, 0.6) : Theme.panelBorder
        HoverHandler { id: over }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.press() }
        Text { textFormat: Text.PlainText; x: 8; y: 6; width: parent.width - 16 - mode.width - (card.pal ? 18 : 0); elide: Text.ElideRight; text: card.pal ? card.pal.name || Config.t("control.paletteFallbackName") : Config.t("control.paletteDefault")
               color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11); font.weight: Font.Bold }
        Text { id: mode; textFormat: Text.PlainText; anchors { right: parent.right; rightMargin: card.pal ? 24 : 8 } y: 6; text: Config.t(!card.pal || card.pal.mode === "theme" ? "control.paletteModeTheme" : "control.paletteModeAccent"); color: Theme.tint(Theme.cyan, 0.75); font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
        Row { x: 8; anchors { bottom: parent.bottom; bottomMargin: 7 } spacing: 3
            Repeater { model: card.pal && (card.pal.swatches || []).length ? card.pal.swatches.slice(0, 8) : Paint.swatches(card.pal)
                Rectangle { required property var modelData; width: 16; height: 16; radius: 3; color: modelData; border.width: 1; border.color: Qt.colorEqual(Config.accent, color) || dab.containsMouse ? Theme.moonstone : Theme.tint(Theme.void_, 0.3)
                    MouseArea { id: dab; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Config.put("accent", "" + parent.color); ctl.ownAccent() } } } } }
        Text { visible: !!card.pal && (over.hovered || card.marked); anchors { top: parent.top; right: parent.right; margins: 5 } text: "✕"; font.pixelSize: Theme.textSM; color: gone.containsMouse ? Theme.rose : Theme.tint(Theme.moonstone, 0.6)
               MouseArea { id: gone; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.erase() } }
    }
    Flow { width: parent.width; spacing: 8
        Card {}
        Repeater { model: Config.palettes || []; Card { required property var modelData; pal: modelData } }
    }
    Flow { width: parent.width; spacing: 8
        Text { textFormat: Text.PlainText; height: gpl.height; verticalAlignment: Text.AlignVCenter; text: Config.t("control.paletteNew"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(12) }
        SelButton { label: Config.t("control.palImportWallpaper"); onAct: ctl.importPalette("wallpaper") }
        SelButton { id: gpl; label: Config.t("control.palImportGpl"); onAct: ctl.importPalette("gpl") }
        SelButton { label: Config.t("control.palImportBase16"); onAct: ctl.importPalette("base16") }
        SelButton { label: Config.t("control.paletteVision"); onAct: Quickshell.execDetached(["qs", "-c", "selene", "ipc", "call", "vision", "open"]) }
    }

    Head { text: Config.t("control.fontTitle") }
    SliderRow { key: "fontScale"; label: Config.t("control.textSize"); hint: Config.t("control.textSizeInfo"); from: 0.85; to: 1.6; step: 0.01; suffix: "×" }
    PickRow { key: "fontSerif"; label: Config.t("control.fontSerifLabel"); options: page.fonts(["DM Serif Display", "Cormorant", "Lora"]) }
    PickRow { key: "fontSans"; label: Config.t("control.fontSansLabel"); options: page.fonts(["DM Sans", "Inter", "Fira Sans"]) }
    PickRow { key: "fontMono"; label: Config.t("control.fontMonoLabel"); options: page.fonts(["Space Grotesk", "JetBrains Mono"]) }
    PickRow { key: "uiLocale"; label: Config.t("control.language"); hint: Config.t("control.languageInfo"); options: ctl.localeOpts }
}
