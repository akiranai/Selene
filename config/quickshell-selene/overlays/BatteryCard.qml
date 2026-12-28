import "."
import ".."   // shell-root module: Laptop
import QtQuick
import QtQuick.Shapes
import "../history-logic.js" as History

// The battery's window below the bar (StatusPopovers): charge, watts and health, the last 24 hours, power profile, charge limit, keyboard
// light. What a machine does not have is left out; `wanted` is the height that remains.
Item {
    id: root
    property bool live: false
    readonly property int wanted: col.implicitHeight + 34
    component Label: Text { textFormat: Text.PlainText; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
    component Icon: Text { textFormat: Text.PlainText; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(14) }

    readonly property int beads: Math.max(1, Math.min(Laptop.kbdMax, 4))
    function stepOf(i) { return Math.round(i * Laptop.kbdMax / beads) }

    // ── keys: the same names as in PipCard ──
    property Item at: null
    onLiveChanged: at = null
    function step(d) { var l = [profiles, limit, light].filter(function(i) { return i.visible }), i = l.indexOf(at) + d; if (i < 0) return false; if (i < l.length) at = l[i]; return true }
    function side(d) {
        if (at === profiles) Laptop.setProfile(Math.max(0, Math.min(Laptop.canPerform ? 2 : 1, Laptop.profile + d)))
        else if (at === light) { var i = 0; while (i < beads && stepOf(i + 1) <= Laptop.kbd) i++; Laptop.setKbd(stepOf(Math.max(0, Math.min(beads, d < 0 && stepOf(i) < Laptop.kbd ? i : i + d)))) }
        else if (at === limit) Laptop.setLimit(d > 0)
    }
    function enter() { if (at === limit) Laptop.setLimit(!Laptop.limitOn); else if (at === profiles) Laptop.cycleProfile() }
    function space() { enter() }
    function remove() {}
    Rectangle { visible: root.at !== null; x: col.x - 8; y: root.at ? col.y + root.at.y - 6 : 0; width: col.width + 16; height: root.at ? root.at.height + 12 : 0
                radius: Theme.radiusSm; color: Theme.tint(Theme.crystal, 0.08); border.color: Theme.tint(Theme.crystal, 0.32); border.width: 1
                Behavior on y { enabled: Motion.on && root.at !== null; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } } }

    Column {
        id: col
        anchors { top: parent.top; topMargin: 16; left: parent.left; right: parent.right; leftMargin: 26; rightMargin: 26 }
        spacing: 16

        LevelMoon {
            width: Theme.cfs(92); height: width; anchors.horizontalCenter: parent.horizontalCenter
            bend: 360; value: Laptop.pct / 100; tint: Laptop.tint
            Text { textFormat: Text.PlainText; id: level; anchors.centerIn: parent; text: Laptop.pct + "%"; color: Theme.starlight
                   font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(24); font.weight: Theme.serifTitleWeight }
            // hangs below the number and does not push it up
            Icon { anchors { horizontalCenter: parent.horizontalCenter; top: level.bottom; topMargin: -4 } text: "\ue1a3"; color: Laptop.tint
                   opacity: Laptop.plugged ? 1 : 0; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } } }
        }
        Column {
            width: parent.width; spacing: 3
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.moonstone; text: Laptop.stateText }
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; visible: text !== ""; font.pixelSize: Theme.textXS
                    text: [Laptop.watts >= 0.1 ? Laptop.watts.toFixed(1) + " W" : "", Laptop.health > 0 ? Config.t("laptop.health").replace("%1", String(Laptop.health)) : ""].filter(function(x) { return x }).join("  ·  ") }
        }

        // ── the last 24 hours ──
        Item {
            id: day
            visible: lines.length > 0
            width: parent.width; height: h + 7 + Theme.textXS
            property real now: Date.now() / 1000
            Connections { target: Laptop; function onHistoryChanged() { day.now = Date.now() / 1000 } }
            readonly property int h: 54
            readonly property var lines: History.lines(Laptop.history, now, 86400, width, h, 3600)
            Repeater { model: [0, 0.5, 1]
                Rectangle { required property real modelData; y: modelData * day.h; width: day.width; height: 1; color: Theme.tint(Theme.crystal, 0.14) } }
            Repeater { model: day.lines
                Shape {
                    required property var modelData
                    anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: "transparent"; fillColor: Qt.alpha(Laptop.tint, 0.14)
                        PathPolyline { path: { var l = modelData, o = l.map(function(p) { return Qt.point(p.x, p.y) }); return [Qt.point(l[0].x, day.h)].concat(o, [Qt.point(l[l.length - 1].x, day.h), Qt.point(l[0].x, day.h)]) } } }
                    ShapePath { strokeColor: Laptop.tint; strokeWidth: 1.6; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
                        PathPolyline { path: modelData.map(function(p) { return Qt.point(p.x, p.y) }) } }
                }
            }
            Repeater { model: 5       // the clock under it, every six hours
                Label { required property int index
                    readonly property real at: index / 4
                    x: Math.round(Math.max(0, Math.min(day.width - width, at * day.width - width / 2))); y: day.h + 5
                    text: Config.hour(new Date((day.now - (1 - at) * 86400) * 1000).getHours()); font.pixelSize: Theme.textXS } }
        }

        // ── power profile ──
        Row {
            id: profiles
            width: parent.width; spacing: 6
            Repeater {
                model: [ { cp: "\uec1a", k: "laptop.saver" }, { cp: "\ueaf6", k: "laptop.balanced" }, { cp: "\ue9e4", k: "laptop.performance" } ]
                Rectangle {
                    id: seg
                    required property var modelData
                    required property int index
                    readonly property bool sel: Laptop.profile === index
                    visible: index < 2 || Laptop.canPerform
                    width: (profiles.width - 6 * (Laptop.canPerform ? 2 : 1)) / (Laptop.canPerform ? 3 : 2); height: Theme.cfs(38); radius: Theme.radiusSm
                    color: sel ? Theme.tint(Theme.gold, 0.14) : segHov.hovered ? Theme.tint(Theme.crystal, 0.10) : "transparent"
                    border.color: sel ? Theme.tint(Theme.gold, 0.7) : Theme.tint(Theme.crystal, 0.22); border.width: 1
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                    Column {
                        anchors.centerIn: parent; spacing: 1
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; text: seg.modelData.cp; color: seg.sel ? Theme.gold : Theme.moonstone }
                        Label { width: seg.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Config.t(seg.modelData.k); color: seg.sel ? Theme.starlight : Theme.textSecondary; font.pixelSize: Theme.textXS }
                    }
                    HoverHandler { id: segHov }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Laptop.setProfile(seg.index) }
                }
            }
        }

        // ── charge limit ──
        Item {
            id: limit
            visible: Laptop.limitSupported
            width: parent.width; height: 24
            Label { anchors.verticalCenter: parent.verticalCenter; color: Theme.moonstone; text: Config.t("laptop.limit").replace("%1", String(Laptop.limitPct)) }
            MoonToggle {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                tint: Theme.aurora; value: Laptop.limitOn; onToggled: function(v) { Laptop.setLimit(v) }
            }
        }

        // ── keyboard light: one bead per level, four and "off" at most: some keyboards have a hundred ──
        Item {
            id: light
            visible: Laptop.kbdMax > 0
            width: parent.width; height: 24
            Label { anchors.verticalCenter: parent.verticalCenter; color: Theme.moonstone; text: Config.t("laptop.keyboard"); width: parent.width - lights.width - 6; elide: Text.ElideRight }
            Row {
                id: lights
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 2
                Repeater {
                    model: root.beads + 1
                    Item {
                        id: bead
                        required property int index
                        width: 18; height: 24
                        Rectangle {
                            readonly property bool lit: bead.index > 0 && root.stepOf(bead.index) <= Laptop.kbd
                            anchors.centerIn: parent; width: bead.index === 0 ? 6 : 10; height: width; radius: width / 2
                            color: lit ? Theme.gold : "transparent"
                            border.color: Theme.tint(Theme.gold, lit ? 1 : 0.5); border.width: 1
                            Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durFast } }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Laptop.setKbd(root.stepOf(bead.index)) }
                    }
                }
            }
        }
    }
}
