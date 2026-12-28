import ".."
import "../.."
import QtQuick

// the keys of a shortcut, as keycaps
Row {
    property var mods: []; property string mainKey: ""
    readonly property var signs: ({ XF86AudioPlay: "⏯", XF86AudioPause: "⏯", XF86AudioNext: "⏭", XF86AudioPrev: "⏮", XF86AudioStop: "⏹", XF86AudioRaiseVolume: "♪+", XF86AudioLowerVolume: "♪−", XF86AudioMute: "♪✕", XF86AudioMicMute: "⊘",
                                    XF86MonBrightnessUp: "☀+", XF86MonBrightnessDown: "☀−", grave: "`", comma: ",", period: ".", semicolon: ";", minus: "−", equal: "=", slash: "/", left: "←", right: "→", up: "↑", down: "↓", return: "↵", escape: "Esc",
                                    space: Config.t("shortcuts.key-space"), mouse_down: Config.t("shortcuts.key-wheelDown"), mouse_up: Config.t("shortcuts.key-wheelUp") })
    spacing: 3
    Repeater { model: parent.mods
        delegate: Row { spacing: 3
            KeyCap { text: modelData; kind: 0 }
            Text { text:"+"; color: Theme.cyan; font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter } } }
    KeyCap { text: parent.signs[parent.mainKey] || parent.signs[parent.mainKey.toLowerCase()] || parent.mainKey; kind: parent.mods && parent.mods.length ? 1 : 2 }
}
