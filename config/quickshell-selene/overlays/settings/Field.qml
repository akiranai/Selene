import ".."
import "../.."
import QtQuick

// the text field of the settings. It shows `value`; Enter or leaving it hands over what `clean` makes of the
// text, or puts the old one back when that is null. `add`: for something new, empty again after Enter.
Rectangle {
    id: f
    property string value: ""
    property string place: ""                      // shown while it is empty
    property bool add: false
    property bool mono: false
    property bool path: false                      // at rest its end counts, not its beginning
    property bool live: true
    property var clean: function(t) { return t }
    property alias input: inp
    property bool stop: live
    property bool marked: false
    signal given(string t)
    function press() { inp.forceActiveFocus(); if (!add) inp.selectAll() }
    function leave(keep) {
        var t = keep ? clean(inp.text.trim()) : null
        inp.text = add ? "" : Qt.binding(function() { return f.value })
        if (t !== null && t !== value) given(t)
    }
    function hex(t) { var m = /^#?([0-9a-f]{6})$/i.exec(t); return m ? "#" + m[1].toLowerCase() : null }
    // "22:00", "22h", "9", "10:00 PM", "10pm" → "22:00" as it is saved; null when it is no time
    function time(t) {
        var m = /^(\d{1,2})(?:[:hH.](\d{2})?)?\s*(?:([ap])\.?m\.?)?$/i.exec(t), h = m ? +m[1] : 99
        if (m && m[3]) h = h < 1 || h > 12 ? 99 : h % 12 + (/p/i.test(m[3]) ? 12 : 0)
        return h < 24 && +(m[2] || 0) < 60 ? ("0" + h).slice(-2) + ":" + (m[2] || "00") : null
    }
    width: 200; height: Math.max(28, Theme.cfs(24)); radius: Theme.radiusSm; opacity: live ? 1 : 0.4
    color: Theme.indigo; border.color: inp.activeFocus ? Theme.accent : Theme.panelBorder; border.width: 1
    TextInput {
        id: inp
        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; enabled: f.live; maximumLength: 500
        text: f.add ? "" : f.value; opacity: activeFocus || !f.path ? 1 : 0
        color: Theme.moonstone; font.family: f.mono ? Theme.fontMono : Theme.fontSans; font.pixelSize: Theme.cfs(12); selectionColor: Theme.tint(Theme.accent, 0.35)
        onActiveFocusChanged: if (!activeFocus && !f.add) f.leave(true)
        Keys.onPressed: function(e) {
            var go = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
            if (!go && e.key !== Qt.Key_Escape) return
            e.accepted = true
            if (go && f.add && f.clean(text.trim()) === null) return
            f.leave(go && (!f.add || text.trim() !== "")); if (!go || !f.add) f.forceActiveFocus()       // out of the field, so the arrows walk on from here
        }
    }
    Text { textFormat: Text.PlainText; visible: inp.text === "" || f.path && !inp.activeFocus; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: Text.AlignVCenter; elide: inp.text === "" ? Text.ElideRight : Text.ElideLeft
           text: inp.text || f.place; color: Theme.tint(Theme.moonstone, inp.text ? 1 : 0.4); font: inp.font }
}
