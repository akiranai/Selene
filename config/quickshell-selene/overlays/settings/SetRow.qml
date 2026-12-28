import ".."
import "../.."
import QtQuick

// SetRow — what every row of the settings has: its words, and `key` (its name in selene.json) or `opt` (an
// option of Hyprland). The value, the saving and the way back to the original value come by themselves.
// SeleneControl walks with the keys from `stop` to `stop`: press() is Enter, nudge(-1 or 1) the arrows.
Item {
    id: row
    property string key: ""
    property string part: ""                       // `key` is a map: the entry this row changes …
    property var usual                             // … and what counts while the map has none
    property string opt: ""
    property string label: ""
    property string hint: ""
    property bool shown: true
    property bool live: true                       // false: greyed, nothing can be pressed
    property real side: 0                          // room at the right end of the words
    property bool stop: live
    property bool holds: false                     // the stops are inside
    property bool marked: false                    // the keyboard stands here
    property var keys: key && !part ? [key] : []   // what the way back puts back
    readonly property var had: opt ? HyprOptions.all[opt] || null : null
    readonly property var now: opt ? (had ? HyprOptions.get(opt, had.v) : undefined) : part ? ((Config[key] || {})[part] === undefined ? usual : Config[key][part]) : key ? Config[key] : undefined
    property bool own: opt ? !!had && now !== had.was : part ? now !== usual : keys.some(function(k) { return Config.changed(k) })
    property alias words: words
    readonly property real wordsEnd: words.height
    function give(v) {
        if (opt) HyprOptions.set(opt, v)
        else if (part) { var m = Object.assign({}, Config[key] || ({})); if (v === usual) delete m[part]; else m[part] = v; Config.put(key, m) }
        else if (key) Config.put(key, v)
    }
    function undo() { if (opt) HyprOptions.set(opt, null); else if (part) give(usual); else if (keys.length) Config.putBack(keys) }

    visible: shown && (!opt || !!had)
    width: parent ? parent.width : 360
    opacity: live ? 1 : 0.4
    HoverHandler { id: over }
    Column {
        id: words
        width: parent.width - row.side
        Item { width: parent.width; height: name.implicitHeight; visible: row.label !== ""
            Text { id: name; textFormat: Text.PlainText; width: Math.min(implicitWidth, parent.width - (way.visible ? way.width + 12 : 0)); elide: Text.ElideRight; text: row.label
                   color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.cfs(14) }
            SelButton { id: way; property bool stop: false; x: name.width + 12; anchors.verticalCenter: parent.verticalCenter; quiet: true; size: 20; label: Config.t("hypr.own"); onAct: row.undo()
                        live: row.own && row.live && (over.hovered || row.marked); opacity: live ? 1 : 0; visible: opacity > 0.01
                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } } } }
        Text { textFormat: Text.PlainText; width: parent.width; wrapMode: Text.WordWrap; text: row.hint; visible: text !== ""; color: Theme.tint(Theme.mist, 0.7); font.family: Theme.fontSans; font.pixelSize: Theme.cfs(11) }
    }
}
