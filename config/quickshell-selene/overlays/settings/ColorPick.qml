import ".."
import "../.."
import QtQuick

// a colour: wells in the colours of the palette, any other as #rrggbb. With `none` (words) the setting may also
// be empty; `auto` is the colour this gives.
SetRow {
    id: cp
    property string none: ""
    property string auto: ""
    property var wells: ["gold", "starlight", "cyan", "astral", "rose", "accent"]
    property string value: "" + (now || "")
    readonly property string seen: (value || auto).toLowerCase()
    signal picked(string c)
    function put(c) { give(c); picked(c) }
    function press() { hex.press() }
    function twice(i) { var c = "" + Theme.hue(wells[i]); return wells.slice(0, i).some(function(w) { return "" + Theme.hue(w) === c }) }      // the accent may be gold as well
    function nudge(d) { var l = wells.map(function(w) { return "" + Theme.hue(w) }).filter(function(c, k) { return !twice(k) }), i = l.indexOf(seen) + d; if (i === -2) i = 0; if (i >= 0 && i < l.length) put(l[i]) }
    implicitHeight: line.y + line.height + 6
    Row { id: line; y: cp.wordsEnd + 6; spacing: 8
        SelButton { visible: cp.none !== ""; anchors.verticalCenter: parent.verticalCenter; live: cp.live; opacity: 1; label: cp.none; on: cp.value === ""; onAct: cp.put("") }
        Repeater { model: cp.wells
            Rectangle { required property string modelData; required property int index; visible: !cp.twice(index); readonly property string its: "" + Theme.hue(modelData); readonly property bool sel: cp.value !== "" && cp.seen === its
                anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; radius: 13; color: its
                border.width: sel ? 2 : 1; border.color: sel || dot.containsMouse ? Theme.moonstone : Theme.panelBorder
                MouseArea { id: dot; anchors.fill: parent; hoverEnabled: true; enabled: cp.live; cursorShape: Qt.PointingHandCursor; onClicked: cp.put(parent.its) } } }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; radius: 5; color: cp.seen || "transparent"; border.width: 1; border.color: Theme.panelBorder }      // the one in use
        Field { id: hex; anchors.verticalCenter: parent.verticalCenter; width: Theme.cfs(92); mono: true; live: cp.live; opacity: 1; value: cp.seen; clean: hex.hex; onGiven: function(t) { cp.put(t) } }
    }
}
