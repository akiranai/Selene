import "."
import ".."
import Quickshell
import QtQuick

// PipCard - the list in the small windows below the bar (StatusPopovers). One kind of row for all of them, so that mouse, keys, heights
// and movement are written once.
//   rows    plain values, never live objects: { key, title } and, as the row needs it,
//     icon | image | signal, tint    its sign: a symbol, a picture, four bars for 0..100. Colours by name (Theme.hue)
//     bold, lit, sub                 the one in use; the quiet second line
//     level                          0..1: a slider in place of the second line
//     end, endTint, endIcon          a word, or a symbol, at the right
//     more                           it opens a choice under itself: 1 closed, 2 open. pick: one of that choice, `on` the present one
//     acts [{label, tint, on}]       buttons at the right; `quiet`: only on the marked row; `below`: under the row
//     dead                           nothing happens when it is pressed itself          line   a thin line between two groups
//   asking  key of the row that asks for a password       foot   a button under the list
Item {
    id: root
    property var rows: []
    property bool live: false             // false: the window goes, or shows another card: nothing in here changes any more
    property bool calm: true              // the window stands: what comes and goes now, moves
    property bool steady: false           // once it has settled a row keeps its place as long as one looks at it, new ones come last
    property string empty: ""
    property int most: 8                  // more than these, or than there is room for, are reached by scrolling
    property int room: 600
    property string asking: ""
    property string askHint: ""
    property bool askBad: false
    property string foot: ""
    property bool footBusy: false
    signal picked(string key)             // the row was pressed
    signal signed(string key)             // its sign was (a level: mute)
    signal acted(string key, int i)       // one of its buttons
    signal moved(string key, real v)      // its slider
    signal typed(string key, string text)
    signal footed()

    readonly property int rowH: Theme.cfs(40)
    readonly property int smallH: Theme.cfs(27)
    readonly property int btnH: Theme.cfs(20)
    readonly property int pad: 10
    readonly property int textX: 12 + Theme.cfs(18) + 10
    readonly property int glide: Theme.durMed - 40
    function tall(r) { return r.line ? 13 : r.pick ? smallH : rowH + (r.below && r.acts.length ? btnH + 10 : 0) + (asking !== "" && asking === r.key ? btnH + 14 : 0) }
    readonly property int extra: 2 * pad + (foot ? btnH + 14 : 0)
    readonly property int full: { var h = 0; keys.forEach(function(k) { if (byKey[k]) h += tall(byKey[k]) }); return h }
    readonly property int listH: { var h = 0; for (var i = 0; i < Math.min(most, keys.length); i++) if (byKey[keys[i]]) h += tall(byKey[keys[i]]); return Math.min(h, room - extra) }
    readonly property bool long: full > listH
    readonly property int wanted: extra + (keys.length ? listH : Theme.cfs(56))

    // ── what is shown: kept as it was from the moment the window goes ──
    property var byKey: ({})
    property var keys: []
    property bool fresh: true
    Timer { id: settling; interval: 1500 }
    onRowsChanged: take()
    onLiveChanged: { if (live) { mark = ""; act = -1; asking = ""; list.wheeled = false; settling.restart() } take(); list.positionViewAtBeginning() }
    function take() {
        if (!live) { fresh = true; return }
        var m = {}, k = []; rows.forEach(function(r) { m[r.key] = r; k.push(r.key) })
        if (steady && !fresh && (!settling.running || mark !== "" || asking !== "")) k = keys.filter(function(x) { return x in m }).concat(k.filter(function(x) { return keys.indexOf(x) < 0 }))
        fresh = false; byKey = m
        if (k.join("\n") !== keys.join("\n")) keys = k
        if (mark !== "" && mark !== "foot" && !(mark in m)) mark = ""
    }

    // ── the marked place: one, wherever it comes from. The pointer marks when it moves, the arrow keys go on from there ──
    property string mark: ""
    property int act: -1                  // which of its buttons, -1 the row itself
    property Item hand: null              // the row under the pointer
    PointerSense { id: sense }
    function set(key, cell) {
        if (key === mark && hand === (cell || null)) return
        var r = byKey[key]; act = r && r.dead && r.acts ? 0 : -1; hand = cell || null; mark = key
        if (!cell && keys.indexOf(key) >= 0) list.currentIndex = keys.indexOf(key)
    }
    function step(d) {      // false: there is nothing above
        list.wheeled = false
        var l = keys.filter(function(k) { var r = byKey[k]; return r && !r.line && (!r.dead || !!r.acts && r.acts.length > 0) }); if (foot) l.push("foot")
        var i = l.indexOf(mark) + d; if (i < 0) return false
        if (i < l.length) set(l[i]); return true
    }
    function side(d) {
        var r = byKey[mark]; if (!r) return
        if (r.level !== undefined) moved(mark, Math.max(0, Math.min(1, r.level + d * 0.05)))
        else if (r.acts) act = Math.max(r.dead ? 0 : -1, Math.min(r.acts.length - 1, act + d))
    }
    function enter() { if (mark === "foot") footed(); else if (mark !== "") { if (act >= 0) acted(mark, act); else picked(mark) } }
    function space() { var r = byKey[mark]; if (r && r.level !== undefined) signed(mark); else enter() }
    function remove() { var r = byKey[mark]; if (r && r.quiet && r.acts.length) { act = r.acts.length - 1; acted(mark, act) } }

    Text { textFormat: Text.PlainText; visible: opacity > 0; opacity: root.keys.length === 0 ? 1 : 0; Behavior on opacity { enabled: Motion.on && root.calm; NumberAnimation { duration: Theme.durFast } }
           anchors { left: parent.left; right: parent.right; margins: 28 } y: root.pad; height: Theme.cfs(56); verticalAlignment: Text.AlignVCenter; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
           text: root.empty; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }

    ListView {
        id: list
        // its height does not move with the window: at every new height a ListView drops the rows that are still fading out
        x: 14; y: root.pad; width: parent.width - 28; height: root.long ? root.listH : root.room
        clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: root.long
        currentIndex: -1; highlightMoveDuration: Motion.on ? 160 : 0; highlightMoveVelocity: -1
        model: ScriptModel { values: root.keys }
        readonly property bool moving: Motion.on && root.calm
        // what comes waits until the others have made room, what goes is gone before they close up
        add: Transition { enabled: list.moving; SequentialAnimation { PropertyAction { property: "opacity"; value: 0 } PauseAnimation { duration: 110 } NumberAnimation { property: "opacity"; to: 1; duration: 150; easing.type: Easing.OutCubic } } }
        remove: Transition { enabled: list.moving; NumberAnimation { property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic } }
        displaced: Transition { enabled: list.moving; NumberAnimation { property: "y"; duration: root.glide; easing.type: Easing.InOutSine } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }
        property bool wheeled: false          // the row that came under the pointer by the wheel is marked, not one that came by a key
        onMovingVerticallyChanged: if (movingVertically) wheeled = true
        HoverHandler { onHoveredChanged: if (!hovered) { sense.reset(); if (root.hand) { root.mark = ""; root.hand = null } } }

        // the light behind the marked row goes with it
        Rectangle {
            id: lamp
            parent: list.contentItem; z: -1
            readonly property Item on: root.mark === "" || root.mark === "foot" ? null : root.hand ? root.hand : list.currentItem
            property real toY: 0          // kept when its row dies
            property real toH: 0
            function follow() { if (on) { toY = on.y + 1; toH = on.height - 2 } }
            onOnChanged: follow()
            Connections { target: lamp.on; function onYChanged() { lamp.follow() } function onHeightChanged() { lamp.follow() } }
            y: toY; width: list.width; height: toH; radius: Theme.radiusSm
            color: Theme.tint(Theme.crystal, 0.13); border.color: Theme.tint(Theme.crystal, 0.32); border.width: 1
            opacity: on ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
            Behavior on y { enabled: Motion.on && lamp.opacity > 0.1; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: Motion.on && lamp.opacity > 0.1; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }

        delegate: Item {
            id: cell
            required property string modelData
            readonly property var now: root.byKey[modelData]
            property var r: ({})          // a row that leaves keeps its words
            onNowChanged: if (now) r = now
            Component.onCompleted: if (now) r = now
            readonly property bool marked: root.mark === modelData
            readonly property bool asks: root.asking === modelData
            readonly property bool level: r.level !== undefined
            readonly property color tint: Theme.hue(r.tint || "moonstone")
            readonly property int headH: r.pick ? root.smallH : root.rowH
            width: list.width; height: root.tall(r); clip: height !== headH
            Behavior on height { enabled: list.moving; NumberAnimation { duration: root.glide; easing.type: Easing.InOutSine } }

            Rectangle { visible: cell.r.line === true; anchors { left: parent.left; right: parent.right; margins: 12; verticalCenter: parent.verticalCenter } height: 1; color: Theme.tint(Theme.gold, 0.22) }
            Rectangle { visible: cell.r.lit === true; anchors { fill: parent; topMargin: 1; bottomMargin: 1 } radius: Theme.radiusSm; color: Theme.tint(cell.tint, 0.07) }
            MouseArea {
                id: press
                anchors.fill: parent; enabled: !cell.r.line; hoverEnabled: true
                cursorShape: cell.r.dead ? Qt.ArrowCursor : Qt.PointingHandCursor
                function look() { if ((sense.moved(press, mouseX, mouseY) || list.wheeled) && (!cell.r.dead || (cell.r.acts || []).length > 0)) root.set(cell.modelData, cell) }
                onEntered: look()
                onPositionChanged: look()
                onClicked: if (!cell.r.dead) root.picked(cell.modelData)
            }

            // ── its sign ──
            Item {
                id: sign
                visible: !cell.r.line
                x: cell.r.pick ? root.textX : 12; width: Theme.cfs(18); height: cell.headH
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: !pic.visible
                       text: cell.r.pick ? (cell.r.on ? "\ue837" : "\ue836") : cell.r.icon || ""; color: cell.r.pick ? (cell.r.on ? Theme.gold : Theme.textSecondary) : cell.tint
                       font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(cell.r.pick ? 13 : 17) }
                Image { id: pic; anchors.centerIn: parent; width: Theme.cfs(17); height: width; source: cell.r.image || ""; visible: status === Image.Ready
                        sourceSize: Qt.size(width * 2, height * 2); fillMode: Image.PreserveAspectFit; asynchronous: true; opacity: cell.r.dim ? 0.4 : 1 }
                Row {
                    visible: cell.r.signal !== undefined; anchors.centerIn: parent; spacing: 2
                    Repeater { model: 4
                        Rectangle { required property int index; width: 3; radius: 1; height: Theme.cfs(4 + index * 3); anchors.bottom: parent.bottom
                                    color: cell.r.signal > index * 25 ? cell.tint : Theme.tint(Theme.crystal, 0.26); Behavior on color { enabled: Motion.on; ColorAnimation { duration: Theme.durMed } } } }
                }
                MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: cell.level; cursorShape: Qt.PointingHandCursor; onClicked: root.signed(cell.modelData) }
            }

            // ── its words, or its slider ──
            Item {
                id: words
                visible: !cell.r.line
                x: root.textX + (cell.r.pick ? sign.width + 8 : 0); height: cell.headH
                width: parent.width - x - 12 - (end.text === "" ? 0 : Math.max(cell.level ? endRoom.advanceWidth : 0, end.implicitWidth) + 10) - (acts.count && !cell.r.below ? acts.width + 8 : 0)
                readonly property bool two: sub.text !== "" || cell.level
                Text { textFormat: Text.PlainText; id: title; width: Math.min(implicitWidth, parent.width - (arrow.visible ? arrow.width + 4 : 0)); elide: Text.ElideRight
                       y: Math.round(words.two ? parent.height / 2 - height + (cell.level ? -1 : 1) : (parent.height - height) / 2)
                       text: cell.r.title || ""; color: cell.r.pick && cell.r.on ? Theme.gold : cell.r.dim ? Theme.textSecondary : Theme.moonstone
                       font.family: Theme.fontSans; font.pixelSize: cell.r.pick ? Theme.textXS : Theme.textSM; font.weight: cell.r.bold ? Font.Bold : Font.Normal }
                Text { id: arrow; textFormat: Text.PlainText; visible: !!cell.r.more; anchors { left: title.right; leftMargin: 4; verticalCenter: title.verticalCenter }
                       text: "\ue5cf"; color: Theme.textSecondary; font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(13)
                       rotation: cell.r.more === 2 ? 180 : 0; Behavior on rotation { enabled: Motion.on; NumberAnimation { duration: Theme.durFast; easing.type: Easing.InOutSine } } }
                Text { textFormat: Text.PlainText; id: sub; visible: !cell.level; anchors { top: title.bottom; topMargin: 1 } width: parent.width; elide: Text.ElideRight
                       text: cell.r.sub || ""; color: cell.r.lit ? Theme.tint(cell.tint, 0.85) : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                LevelMoon { visible: cell.level; hands: true; moon: Theme.cfs(13); x: 0; y: Math.round(parent.height / 2 + 1); width: cell.width - words.x - 12
                            tint: cell.tint; dark: cell.r.dim === true; value: cell.level ? cell.r.level : 0; onMoved: function(v) { root.moved(cell.modelData, v) } }
            }
            TextMetrics { id: endRoom; font: end.font; text: "100%" }
            Text { id: end; textFormat: Text.PlainText; visible: text !== ""; anchors { right: parent.right; rightMargin: 12 } horizontalAlignment: Text.AlignRight
                   y: Math.round(cell.level ? words.y + title.y + (title.height - height) / 2 : (cell.headH - height) / 2)
                   text: cell.r.end || ""; color: Theme.hue(cell.r.endTint || "moonstone"); opacity: cell.r.endIcon ? 0.7 : 1
                   font.family: cell.r.endIcon ? "Material Symbols Outlined" : /\d/.test(text) ? Theme.fontMono : Theme.fontSans; font.pixelSize: cell.r.endIcon ? Theme.cfs(13) : Theme.textSM; font.features: ({ "tnum": 1 }) }

            // ── its buttons ──
            Row {
                id: acts
                readonly property int count: (cell.r.acts || []).length
                visible: opacity > 0; spacing: 8
                opacity: !count ? 0 : cell.r.quiet && !cell.marked ? 0 : 1; Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
                x: cell.r.below ? root.textX : cell.width - width - 10; y: cell.r.below ? root.rowH : Math.round((cell.headH - height) / 2)
                Repeater {
                    model: acts.count
                    SelButton {
                        required property int index
                        readonly property var a: (cell.r.acts || [])[index] || ({})
                        size: 20; label: a.label || ""; on: a.on === true; tint: Theme.hue(a.tint || "gold"); onAct: root.acted(cell.modelData, index)
                        Rectangle { visible: cell.marked && !root.hand && root.act === parent.index; anchors.fill: parent; anchors.margins: -3; radius: 5; color: "transparent"; border.color: parent.tint; border.width: 1 }
                    }
                }
            }

            // ── its question ──
            Item {
                visible: cell.asks; x: root.textX; y: root.rowH; width: cell.width - x - 12; height: root.btnH + 4
                onVisibleChanged: if (visible) { field.text = ""; field.forceActiveFocus() }
                Component.onCompleted: if (visible) field.forceActiveFocus()
                Rectangle {
                    width: parent.width - ok.width - 8; height: parent.height; radius: Theme.radiusTab + 2
                    color: Theme.tint(Theme.ink, 0.7); border.color: field.activeFocus ? Theme.gold : Theme.tint(Theme.gold, 0.4); border.width: 1
                    TextInput {
                        id: field
                        anchors { fill: parent; leftMargin: 9; rightMargin: 9 } verticalAlignment: TextInput.AlignVCenter; clip: true
                        echoMode: TextInput.Password; color: Theme.moonstone; selectionColor: Theme.tint(Theme.gold, 0.4); font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                        Keys.onReturnPressed: root.typed(cell.modelData, text)
                        Keys.onEnterPressed: root.typed(cell.modelData, text)
                        Keys.onEscapePressed: root.asking = ""
                        Text { textFormat: Text.PlainText; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: field.text === ""; elide: Text.ElideRight
                               text: root.askHint; color: root.askBad ? Theme.rose : Theme.textSecondary; font: field.font }
                    }
                }
                SelButton { id: ok; anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 20; label: Config.t("status.ok"); live: field.text !== ""; onAct: root.typed(cell.modelData, field.text) }
            }
        }
    }
    // there is more than one sees
    Rectangle { visible: root.long; x: parent.width - 11; width: 2; radius: 1; color: Theme.tint(Theme.crystal, 0.45)
                y: list.y + list.visibleArea.yPosition * list.height; height: Math.max(16, list.visibleArea.heightRatio * list.height) }

    SelButton {
        id: footBtn
        visible: root.foot !== ""; label: root.foot; size: 20
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.pad + 4 }
        onAct: root.footed()
        SequentialAnimation on opacity {
            running: root.footBusy && footBtn.visible && Motion.on; loops: Animation.Infinite
            onRunningChanged: if (!running) footBtn.opacity = 1
            NumberAnimation { to: 0.5; duration: 800; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 800; easing.type: Easing.InOutSine }
        }
        Rectangle { visible: root.mark === "foot"; anchors.fill: parent; anchors.margins: -3; radius: 5; color: "transparent"; border.color: parent.tint; border.width: 1 }
    }
}
