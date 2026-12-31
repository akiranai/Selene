import "."
import ".."     // DipText
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The arrows beside a menu's clock, with the name of the menu before and after it. Click → CarouselManager.prev()/next(). A window over all
// menus, masked to just the two arrows so the rest stays click-through (a click beside the clock still closes it). Gone while menus change.
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:carouselnav"
    exclusiveZone: -1
    // from outside (keys, scripts, tests)
    IpcHandler {
        target: "carousel"
        function next(): void { CarouselManager.next() }
        function prev(): void { CarouselManager.prev() }
    }
    // clicked again while the next menu is still coming: it goes on from there, so they stay where they are for the mouse; and after it
    // at the same spot, although the next menu may have its arrow further out: the lake there would close it
    property bool takes: false               // from their first coming until the menu closes, without a gap: a hand that lies still is not asked again where it is
    mask: Region { Region { item: root.takes ? leftArrow : null } Region { item: root.takes && !rightArrow.away ? rightArrow : null } Region { item: spot.on ? spot : null } }
    MouseArea {
        id: spot
        property int way: 0                  // of the arrow clicked last
        property bool on: false
        width: 28; height: 28; z: 1; visible: on; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onExited: on = false
        onClicked: go(way)
        function go(d) { way = d; spotEnd.restart(); if (d > 0) CarouselManager.next(); else CarouselManager.prev() }
        function from(arrow, m, d) { on = false; var p = mapFromItem(arrow, m.x, m.y); x += p.x - width / 2; y += p.y - height / 2; go(d) }
        function look() {                    // the arrows stand at their new place: is one of them under the mouse again?
            var a = way > 0 ? rightArrow : leftArrow, p = mapToItem(a, width / 2, height / 2)
            on = spotEnd.running && !a.away && !a.contains(p)
        }
    }
    Timer { id: spotEnd; interval: 3000; onTriggered: spot.on = false }

    readonly property int curIdx: CarouselManager.indexOf(ModalState.active)
    property int heldIdx: 0                  // the menu whose arrows these are, also while they fade
    readonly property bool wantShow: curIdx >= 0 && !CarouselManager.transitioning
    // there from the first moment, not when they are to be seen: making a window holds all pictures for some 40 ms, and that was in
    // the middle of the clock's drawing. Above the menus, also a later one: layer rule "selene-arrows" in hyprland.lua
    visible: !ModalState.torn && (curIdx >= 0 || show > 0 || leaving.on)       // and gone with the menu's own window, not in the middle of its closing
    Pause { id: leaving; interval: Motion.shutDur + Motion.tail }
    property real show: 0
    property bool fresh: true                // no menu was open: they come last, not over the desktop before the lake and the clock are there
    onCurIdxChanged: {
        if (curIdx < 0) { if (Motion.on && !fresh) leaving.begin(); fresh = true; takes = false; spotEnd.stop(); spot.on = false }      // not at the start of the shell: no menu was open
        else if (wantShow && heldIdx !== curIdx) { fade.stop(); fade.to = 0; fade.restart(); turnUp.interval = Motion.on ? 160 : 70; turnUp.restart() }      // another menu without a change between them (no animations)
    }
    onWantShowChanged: {
        fade.stop()
        if (!wantShow) { turnUp.stop(); fade.to = 0; fade.restart(); return }
        if (show > 0 && heldIdx === curIdx) { fade.to = 1; fade.restart() }       // called back while they were going
        else {
            show = 0; heldIdx = curIdx; spot.look()
            turnUp.interval = !fresh ? 70 : Math.max(70, Motion.clockStory === 1 ? Motion.clockStoryDur : Motion.clockStory === 2 ? Motion.clockStoryDur * 0.62 : Motion.summonDur)
            turnUp.restart()
        }
        fresh = false
    }
    Timer { id: turnUp; onTriggered: if (root.wantShow) { if (root.heldIdx !== root.curIdx) { root.show = 0; root.heldIdx = root.curIdx; spot.look() } root.takes = true; fade.to = 1; fade.restart() } }
    NumberAnimation { id: fade; target: root; property: "show"; duration: Motion.on ? (to > 0 ? 260 : 150) : 0; easing.type: Easing.OutCubic }
    readonly property int n: CarouselManager.surfaces.length
    function prevS() { return CarouselManager.surfaces[(heldIdx - 1 + n) % n] }
    function nextS() { return CarouselManager.surfaces[(heldIdx + 1) % n] }

    component Arrow: Item {
        id: arr
        property bool isNext: false
        property var surf: ({ label: "", tone: "gold" })
        width: Math.max(120, words.width + 24); height: 90
        readonly property color tint: Theme.hue(surf.tone)
        property bool away: isNext && ModalState.active === "launcher" && ModalState.rightTaken
        property real there: away ? 0 : 1
        Behavior on there { enabled: Motion.on; NumberAnimation { duration: 160; easing.type: Easing.InOutSine } }
        opacity: root.show * there
        transform: Translate { x: (arr.isNext ? 14 : -14) * (1 - root.show) }
        SoftShade { block: line; x: line.x; y: line.y + 5; height: line.height - 10 }
        Row {
            id: line
            // from the arrow outwards, away from the clock
            anchors { verticalCenter: parent.verticalCenter; left: arr.isNext ? parent.left : undefined; right: arr.isNext ? undefined : parent.right }
            spacing: 6
            layoutDirection: arr.isNext ? Qt.LeftToRight : Qt.RightToLeft
            Text { textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: arr.isNext ? "❯" : "❮"
                color: hov.hovered ? Theme.moonstone : arr.tint
                font.pixelSize: 30
                Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } }
            }
            Column {
                id: words
                anchors.verticalCenter: parent.verticalCenter
                Text { textFormat: Text.PlainText; anchors.right: arr.isNext ? undefined : parent.right; text: (arr.isNext ? Config.t("carousel.next") : Config.t("carousel.prev")); color: Theme.textSecondary
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1 }
                DipText { id: navLabel; low: 0.25; down: 80; up: 180; calm: root.visible; anchors.right: arr.isNext ? undefined : parent.right
                    words: arr.surf.label; color: hov.hovered ? Theme.moonstone : arr.tint
                    style: Text.Outline; styleColor: Theme.tint(Theme.void_, 0.55)      // readable over the bright moon too
                    font.family: Theme.fontSerif; font.pixelSize: Theme.cfs(16); font.weight: Theme.serifTitleWeight
                    width: Math.min(implicitWidth, 160, root.width / 2 - root.reach + 34); elide: Text.ElideRight      // never past the edge of the screen
                    Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } } }
            }
        }
        scale: hov.lift
        // shared lift; fill/rim invisible — the arrow draws its own HoverHalo
        HoverLift { id: hov; liftTo: 1.04; fillAlpha: 0; rimAlpha: 0; pressed: ma.pressed }
        HoverHalo { hovered: hov.hovered; pressed: ma.pressed; tint: arr.tint; pad: -14; strength: 0.22 }
        MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: m => spot.from(arr, m, arr.isNext ? 1 : -1) }
    }

    // beside whatever the menu has beside its clock: half its width, in the menu's own size (the clock's outermost line is at 346)
    readonly property var halves: ({ calendar: 656, meteore: 500, settings: 572 })
    readonly property string of: n > 0 ? CarouselManager.surfaces[heldIdx].name : ""
    readonly property real reach: Math.min(width / 2 - 66, (halves[of] || 350) * Theme.discScale(of === "overview" ? "workspaces" : of, height) + 74)
    Arrow {
        id: leftArrow; isNext: false; surf: root.prevS()
        x: parent.width/2 - root.reach + 60 - width; y: parent.height/2 - height/2
    }
    Arrow {
        id: rightArrow; isNext: true; surf: root.nextS()
        x: parent.width/2 + root.reach - 60; y: parent.height/2 - height/2
    }
}
