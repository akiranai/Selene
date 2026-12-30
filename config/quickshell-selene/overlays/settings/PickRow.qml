import ".."
import QtQuick

// one of a few: options [{ key, label }]; `number` when the setting is a number; `holds` when none is ever the chosen one: then the keys go from button to button
SetRow {
    id: pr
    property var options: []
    property bool number: false
    property string value: now === undefined ? "" : "" + now
    signal picked(string k)
    function put(k) { if (key || opt) give(number ? parseFloat(k) : k); picked(k) }
    function nudge(d) { var i = options.findIndex(function(o) { return o.key === pr.value }) + d; if (i === -2) i = 0; if (i >= 0 && i < options.length) put(options[i].key) }
    implicitHeight: flow.y + flow.height + 6
    Flow { id: flow; y: pr.wordsEnd + (pr.wordsEnd > 0 ? 6 : 0); width: parent.width; spacing: 8
        Repeater { model: pr.options
            SelButton { required property var modelData; live: pr.live; opacity: 1; label: modelData.label; on: pr.value === modelData.key; onAct: pr.put(modelData.key) } } }
}
