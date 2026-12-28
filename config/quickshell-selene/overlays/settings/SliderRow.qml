import ".."
import "../.."
import QtQuick

// a number, from … to … in steps; `shows` is a factor for the eye (100 for percents)
SetRow {
    id: sr
    property real from: 0; property real to: 1; property real step: 0.05; property real shows: 1; property string suffix: ""
    property var told: null                        // or a function that says the value in words
    property real value: now === undefined ? from : now
    property bool late: false                      // counts when the slider is let go, because it moves the slider itself
    property var hand                              // the value under the hand until then
    readonly property real seen: hand === undefined ? value : hand
    signal moved(real v)
    function put(v) { v = +(Math.round(Math.max(from, Math.min(to, v)) / step) * step).toFixed(4); if (late && rail.pressed) { hand = v; return } if (v === value) return; give(v); moved(v) }
    function nudge(d) { put(value + d * Math.max(step, (to - from) / 40)) }
    implicitHeight: wordsEnd + 32                  // the rail close under its own words, air before the next
    side: num.implicitWidth + 14
    Text { id: num; textFormat: Text.PlainText; anchors.right: parent.right; text: sr.told ? sr.told(sr.seen) : +(sr.seen * sr.shows).toFixed(2) + sr.suffix; color: Theme.accent; font { family: Theme.fontMono; pixelSize: Theme.cfs(13); features: ({ "tnum": 1 }) } }
    StarSlider { id: rail; anchors { left: parent.left; right: parent.right } y: sr.wordsEnd + 2; enabled: sr.live
                 value: (sr.seen - sr.from) / (sr.to - sr.from); onMoved: function(f) { sr.put(sr.from + f * (sr.to - sr.from)) }
                 onPressedChanged: if (!pressed && sr.hand !== undefined) { var v = sr.hand; sr.hand = undefined; sr.put(v) } }
}
