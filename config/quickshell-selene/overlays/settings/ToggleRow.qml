import ".."
import QtQuick

// a switch; the words can be pressed too
SetRow {
    id: tr
    property bool value: !!now
    signal changed(bool v)
    function put(v) { give(v); changed(v) }
    function press() { put(!value) }
    function nudge(d) { if (value !== d > 0) put(d > 0) }
    side: 70
    implicitHeight: Math.max(44, wordsEnd + 12)
    words.y: (height - wordsEnd) / 2
    MouseArea { z: -1; anchors.fill: parent; enabled: tr.live; cursorShape: Qt.PointingHandCursor; onClicked: tr.press() }
    MoonToggle { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                 live: tr.live; value: tr.value; onToggled: function(v) { tr.put(v) } }
}
