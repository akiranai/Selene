import "."
import ".."   // shell-root module: TrayMenuState, PopoverManager, Motion
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// TrayMenu - the menu of a tray icon: the app's own (DBus), in a Sheet whose moon stands over the icon. A submenu opens in the same window,
// the line at the top leads back; from one icon to the next the window glides there and changes its words on the way.
PanelWindow {
    id: root
    visible: card.there
    color: "transparent"
    screen: spot
    // its screen is gone, and the window with it
    Connections {
        target: Quickshell
        function onScreensChanged() { if (!TrayMenuState.open || !root.spot || Quickshell.screens.indexOf(root.spot) >= 0) return; card.atOnce = true; TrayMenuState.close(); card.atOnce = false }
    }
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: 0
    mask: Region { item: TrayMenuState.open ? around : null }      // on its way out it is no longer in the way of a click
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: TrayMenuState.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:traymenu"
    BackgroundEffect.blurRegion: Region { item: !card.painted && card.p > 0.02 ? card : null; radius: Theme.radiusCard }

    // the keyboard goes back to the window that had it; a click on another icon of the bar belongs to the menu too
    HyprlandFocusGrab { windows: [root].concat(PopoverManager.bars); active: card.shown; onCleared: TrayMenuState.close() }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "") TrayMenuState.close() } }

    // ── what the app offers: one opener for each level, because a menu that nobody holds takes its entries with it. It is let go with the
    // window, so an app that fills its menu when asked for it does so every time ──
    property int depth: 0
    property var names: []               // the submenus one went into
    property QsMenuEntry sub1: null
    property QsMenuEntry sub2: null
    property QsMenuEntry sub3: null
    QsMenuOpener { id: level0; menu: TrayMenuState.open ? TrayMenuState.handle : null }
    QsMenuOpener { id: level1; menu: root.sub1 }
    QsMenuOpener { id: level2; menu: root.sub2 }
    QsMenuOpener { id: level3; menu: root.sub3 }
    readonly property var opener: depth === 0 ? level0 : depth === 1 ? level1 : depth === 2 ? level2 : level3
    // plain values; `i` is the entry's place in the app's list. No line at either end, never two in a row
    readonly property var now: {
        var v = opener.children ? opener.children.values : [], out = []
        for (var i = 0; i < v.length; i++) {
            var e = v[i], text = (e.text || "").replace(/&(?=\w)/, "")
            if (e.isSeparator) { if (out.length && !out[out.length - 1].line) out.push({ line: true }) }
            else if (text !== "") out.push({ i: i, text: text, live: e.enabled, sub: e.hasChildren, image: Config.pictureUrl(e.icon),
                sign: e.buttonType === QsMenuButtonType.None ? "" : e.buttonType === QsMenuButtonType.RadioButton ? (e.checkState === Qt.Unchecked ? "\ue836" : "\ue837") : e.checkState === Qt.Unchecked ? "\ue835" : e.checkState === Qt.Checked ? "\ue834" : "\ue909", on: e.checkState !== Qt.Unchecked })
        }
        if (out.length && out[out.length - 1].line) out.pop()
        return out
    }
    onNowChanged: Qt.callLater(look)      // not at once: look() may change `depth`, and what changes `now` while it is being worked out is lost for good

    // ── what is shown: kept as it was from the moment the window goes ──
    property var rows: []
    property int longest: 0              // of the words. The window becomes narrower only for another icon: it stays under the hand
    property bool ready: false           // the entries are there: only then does the window open
    property bool blank: false           // the old words are gone, the new entries not yet there
    property bool other: false           // they are those of another icon
    readonly property bool signs: rows.some(function(r) { return !!r.sign || !!r.image })
    function look() {
        if (!TrayMenuState.open || leave.running || leap.running) return
        if (depth > 0 && !opener.menu) { side = -1; turn(function() { depth = 0; names = [] }); return }       // the app made its menu anew
        if (depth === 0 && now.length === 0) { patience.restart(); return }
        patience.stop(); if (blank || !ready) arrive(); else take()
    }
    Timer { id: patience; interval: 700; onTriggered: if (root.depth === 0 && root.now.length === 0) TrayMenuState.close() }      // nothing came
    FontMetrics { id: meter; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
    function take() {
        rows = (depth ? [{ back: true, live: true, text: names[depth - 1] }, { line: true }] : []).concat(depth && !now.length ? [{ text: Config.t("tray.empty"), live: false }] : now)
        longest = Math.max(longest, rows.reduce(function(w, r) { return Math.max(w, r.line ? 0 : meter.advanceWidth(r.text) + (r.sub ? Theme.cfs(18) : 0) + (r.back ? signX - textX : 0)) }, 0))
        col.forceLayout()
        if (mark >= 0 && !(rows[mark] && rows[mark].live)) mark = -1
    }
    function arrive() {
        if (other) longest = 0; other = false
        mark = -1; hand = false; sense.reset(); list.wheeled = false; list.contentY = 0; take(); blank = false
        if (!ready) ready = true; else if (Motion.on) { drift = 14 * side; come.restart() } else page.opacity = 1
    }
    function turn(change) { mark = -1; if (Motion.on) { come.stop(); leave.restart(); change() } else { blank = true; change(); look() } }      // the old words go first
    NumberAnimation { id: leave; target: page; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic; onFinished: { root.blank = true; root.look() } }
    ParallelAnimation {
        id: come
        NumberAnimation { target: page; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "drift"; to: 0; duration: 180; easing.type: Easing.OutCubic }
    }

    // ── where, how large ──
    property real anchor: 0              // the icon, on this screen
    property var spot: null
    property real drift: 0               // the new words come from the side one went to
    property int side: 1
    readonly property var scr: spot || Quickshell.screens[0]
    readonly property int rowH: Theme.cfs(25)
    readonly property int signX: 12 + Theme.cfs(16) + 8
    readonly property int textX: signs ? signX : 14
    readonly property int cardW: Math.round(Math.max(Theme.cfs(150), Math.min(Theme.cfs(310), longest + textX + 14 + 28 + 2)))
    readonly property int cardX: Math.round(Math.max(12, Math.min(scr.width - cardW - 12, anchor - cardW / 2)))
    readonly property int cardY: Math.abs(cardX + cardW / 2 - scr.width / 2) < cardW / 2 + 40 ? 48 : 14      // in the middle the bar's moon hangs down
    readonly property int most: scr.height - Theme.barHeight - cardY - 24
    readonly property int cardH: Math.min(most, col.height + 24)
    readonly property bool long: col.height + 24 > most
    Binding { target: TrayMenuState; property: "foot"; value: TrayMenuState.open && root.ready ? root.cardY + root.cardH : 0 }

    Connections {
        target: TrayMenuState
        function onCalled() {
            root.depth = 0; root.names = []; root.sub1 = root.sub2 = root.sub3 = null; patience.restart(); focusDelay.restart()
            if (leap.running) return
            if (card.p === 0) { root.anew(); return }
            if (TrayMenuState.screen !== root.spot || Math.abs(TrayMenuState.anchorX - root.anchor) > 1.5 * root.cardW) { leave.stop(); if (Motion.on) leap.start(); else { card.p = 0; root.anew() } return }
            root.side = TrayMenuState.anchorX < root.anchor ? -1 : 1
            root.other = true; root.turn(root.aim)
        }
    }
    function aim() { anchor = TrayMenuState.anchorX; spot = TrayMenuState.screen }
    function anew() { leave.stop(); come.stop(); page.opacity = 1; card.opacity = 1; drift = 0; ready = false; other = true; if (TrayMenuState.open) { aim(); look() } }
    SequentialAnimation {
        id: leap
        NumberAnimation { target: card; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic }
        ScriptAction { script: { card.p = 0; root.ready = false } }
        onFinished: root.anew()
    }

    // ── press, by hand or by key ──
    property int mark: -1                // one marked place, wherever it comes from
    property bool hand: false            // it was the pointer
    PointerSense { id: sense }
    function press(n) {
        var r = rows[n]; if (!r || !r.live || leave.running || blank || !TrayMenuState.open) return
        if (r.back) { back(); return }
        var e = opener.children.values[r.i]; if (!e) return
        if (r.sub && depth < 3) { side = 1; turn(function() { names = names.concat([r.text]); if (depth === 0) sub1 = e; else if (depth === 1) sub2 = e; else sub3 = e; depth++ }); return }
        e.triggered(); TrayMenuState.close()
    }
    function back() { if (depth === 0 || leave.running) return; side = -1; turn(function() { depth--; names = names.slice(0, depth) }) }
    function step(d) { list.wheeled = false; var i = mark; do i += d; while (rows[i] && !rows[i].live); if (rows[i]) { mark = i; hand = false; show(i) } }
    function show(i) { var c = cells.itemAt(i); if (!c || !long) return; var y = Math.max(0, Math.min(col.height - list.height, Math.max(c.y + c.height + rowH - list.height, Math.min(list.contentY, c.y - rowH)))); if (Motion.on) { roll.to = y; roll.restart() } else list.contentY = y }
    NumberAnimation { id: roll; target: list; property: "contentY"; duration: 140; easing.type: Easing.OutCubic }
    Timer { id: focusDelay; interval: 60; onTriggered: keySink.forceActiveFocus() }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) {
            var k = e.key, r = root.rows[root.mark]; if (!TrayMenuState.open) return
            e.accepted = true
            if (k === Qt.Key_Escape) TrayMenuState.close()
            else if (k === Qt.Key_Down || k === Qt.Key_Tab) root.step(1)
            else if (k === Qt.Key_Up || k === Qt.Key_Backtab) { if (root.mark < 0) root.mark = root.rows.length; root.step(-1) }
            else if (k === Qt.Key_Left || k === Qt.Key_Backspace) root.back()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space || k === Qt.Key_Right && r && r.sub) root.press(root.mark)
            else e.accepted = false
        }
    }

    MouseArea { id: around; anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: TrayMenuState.close() }

    Sheet {
        id: card
        readonly property bool glides: Motion.on && p > 0
        shown: TrayMenuState.open && root.ready
        x: root.cardX; y: root.cardY; width: root.cardW; height: root.cardH
        at: Math.round(Math.max(28 - root.cardW / 2, Math.min(root.cardW / 2 - 28, root.anchor - root.cardX - root.cardW / 2)))
        Behavior on x { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }
        Behavior on width { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }
        Behavior on height { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }
        Behavior on at { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }

        Item {
            anchors.fill: parent; anchors.margins: 7; clip: true
            Item {
                id: page
                x: root.drift - 7; y: -7; width: root.cardW; height: root.cardH
                Flickable {
                    id: list
                    x: 14; y: 12; width: parent.width - 28; height: parent.height - 24
                    contentHeight: col.height; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: root.long
                    property bool wheeled: false      // the row that came under the pointer by the wheel is marked, not one that came by a key
                    onMovingVerticallyChanged: if (movingVertically) wheeled = true
                    HoverHandler { onHoveredChanged: if (!hovered) { sense.reset(); if (root.hand) root.mark = -1 } }

                    // the light behind the marked row goes with it
                    Rectangle {
                        id: lamp
                        readonly property Item on: root.mark < 0 ? null : cells.itemAt(root.mark)
                        property real toY: 0
                        property real toH: 0
                        onOnChanged: if (on) { toY = on.y; toH = on.height }
                        y: toY; width: list.width; height: toH; radius: Theme.radiusSm
                        color: Theme.tint(Theme.crystal, 0.13); border.color: Theme.tint(Theme.crystal, 0.32); border.width: 1
                        opacity: on ? 1 : 0
                        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
                        Behavior on y { enabled: Motion.on && lamp.opacity > 0.1; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on height { enabled: Motion.on && lamp.opacity > 0.1; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }
                    Column {
                        id: col
                        width: parent.width
                        Repeater {
                            id: cells
                            model: root.rows.length      // not the rows themselves: an entry that only changes its words keeps its place and its light
                            Item {
                                id: cell
                                required property int index
                                readonly property var r: root.rows[index] || ({})
                                width: col.width; height: r.line ? 11 : Math.max(root.rowH, words.height + 9)
                                Rectangle { visible: !!cell.r.line; anchors { left: parent.left; right: parent.right; margins: 12; verticalCenter: parent.verticalCenter } height: 1; color: Theme.tint(Theme.gold, 0.22) }
                                MouseArea {
                                    id: area
                                    anchors.fill: parent; enabled: !cell.r.line; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: cell.r.live ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    function look() { if ((sense.moved(area, mouseX, mouseY) || list.wheeled) && !leave.running) { root.mark = cell.r.live ? cell.index : -1; root.hand = true } }
                                    onEntered: look()
                                    onPositionChanged: look()
                                    onClicked: root.press(cell.index)
                                }
                                Item {
                                    visible: !cell.r.line; x: 12; width: Theme.cfs(16); height: parent.height
                                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: cell.r.back ? "\ue5cb" : cell.r.sign || ""; color: cell.r.back || cell.r.on ? Theme.gold : Theme.textSecondary; opacity: cell.r.live ? 1 : 0.5
                                           font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(cell.r.back ? 16 : 14) }
                                    Image { anchors.centerIn: parent; width: Theme.cfs(15); height: width; source: cell.r.sign ? "" : cell.r.image || ""; visible: status === Image.Ready; opacity: cell.r.live ? 1 : 0.4
                                            sourceSize: Qt.size(width * 2, height * 2); fillMode: Image.PreserveAspectFit; asynchronous: true }
                                }
                                Text {
                                    id: words
                                    textFormat: Text.PlainText
                                    x: cell.r.back ? root.signX : root.textX; width: parent.width - x - 14 - (cell.r.sub ? Theme.cfs(18) : 0); anchors.verticalCenter: parent.verticalCenter
                                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                    text: cell.r.text || ""; color: cell.r.back ? Theme.gold : cell.r.live ? Theme.moonstone : Theme.tint(Theme.textSecondary, 0.6)
                                    font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                                }
                                Text { textFormat: Text.PlainText; visible: !!cell.r.sub; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                       text: "\ue5cc"; color: cell.r.live ? Theme.gold : Theme.tint(Theme.textSecondary, 0.6); font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(15) }
                            }
                        }
                    }
                }
            }
            // there is more than one sees
            Rectangle { visible: root.long; opacity: page.opacity; x: parent.width - 4; width: 2; radius: 1; color: Theme.tint(Theme.crystal, 0.45)
                        y: page.y + list.y + list.visibleArea.yPosition * list.height; height: Math.max(16, list.visibleArea.heightRatio * list.height) }
        }
    }
}
