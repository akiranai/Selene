import QtQuick

// A short text that changes: the old one grows faint, the new one comes up from there. (To put the new one there first and
// dim it afterwards looks like a flicker.) `words` is what it should say.
Text {
    id: t
    property string words: ""
    property real low: 0.4             // how faint it becomes
    property int down: 80
    property int up: 200
    property bool calm: true           // false: it changes at once
    property bool leaving: false       // the old one is on its way out: whatever is said meanwhile comes up after it
    textFormat: Text.PlainText
    Component.onCompleted: text = words
    onWordsChanged: if (Motion.on && calm && text !== "" && words !== "") { if (!leaving) { leaving = true; dip.restart() } } else { dip.stop(); leaving = false; text = words; opacity = 1 }
    SequentialAnimation {
        id: dip
        NumberAnimation { target: t; property: "opacity"; to: t.low; duration: t.down }
        ScriptAction { script: { t.text = t.words; t.leaving = false } }
        NumberAnimation { target: t; property: "opacity"; to: 1; duration: t.up; easing.type: Easing.OutCubic }
    }
}
