import "."
import Quickshell
import Quickshell.Wayland
import QtQuick

// Carousel side arrows — persistent ◂ ▸ buttons flanking the disc whenever a carousel surface
// is open, showing the prev/next surface name. Click → CarouselManager.prev()/next(). A Top-of-
// Overlay surface masked to just the two arrows so the rest stays click-through (the disc's own
// click-away-to-close still works). Hidden during the transition (the smoke covers it).
PanelWindow {
    id: root
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:carouselnav"
    exclusiveZone: -1
    mask: Region { Region { item: leftArrow } Region { item: rightArrow } }

    readonly property int curIdx: CarouselManager.indexOf(ModalState.active)
    // a freshly-opened disc surface re-maps on top of us, so re-assert above it: unmap then
    // remap ~70ms after the surface appears (a remapped layer surface goes to the top).
    readonly property bool wantShow: curIdx >= 0 && !CarouselManager.transitioning
    visible: false
    onWantShowChanged: { visible = false; if (wantShow) remapTimer.restart() }
    Timer { id: remapTimer; interval: 70; onTriggered: if (root.wantShow) root.visible = true }
    readonly property int n: CarouselManager.surfaces.length
    function prevS() { return CarouselManager.surfaces[(curIdx - 1 + n) % n] }
    function nextS() { return CarouselManager.surfaces[(curIdx + 1) % n] }

    component Arrow: Item {
        id: arr
        property bool isNext: false
        property var surf: ({ label: "", a: Theme.gold })
        width: 120; height: 90
        readonly property color tint: surf.a
        // the remap used to hard-pop the arrows in — ease them from off-axis
        opacity: 0
        transform: Translate { id: arrTr; x: arr.isNext ? 14 : -14 }
        Connections {
            target: root
            function onVisibleChanged() {
                if (root.visible) { if (Motion.on) arrIn.restart(); else { arr.opacity = 1; arrTr.x = 0 } }
                else arr.opacity = 0
            }
        }
        ParallelAnimation {
            id: arrIn
            NumberAnimation { target: arr; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: arrTr; property: "x"; from: arr.isNext ? 14 : -14; to: 0; duration: 220; easing.type: Easing.OutCubic }
        }
        Row {
            anchors.centerIn: parent; spacing: 6
            layoutDirection: arr.isNext ? Qt.LeftToRight : Qt.RightToLeft
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: arr.isNext ? "❯" : "❮"
                color: hov.hovered ? Theme.moonstone : arr.tint
                font.pixelSize: 30
                Behavior on color { ColorAnimation { duration: 140 } }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: (arr.isNext ? Config.t("carousel.next") : Config.t("carousel.prev")); color: Theme.textSecondary
                    font.family: Theme.fontSans; font.pixelSize: Theme.textXS; font.letterSpacing: 1
                    horizontalAlignment: arr.isNext ? Text.AlignLeft : Text.AlignRight; width: 80 }
                Text { id: navLabel
                    text: arr.surf.label; color: hov.hovered ? Theme.moonstone : arr.tint
                    font.family: Theme.fontSerif; font.pixelSize: 16; font.weight: Theme.serifTitleWeight
                    horizontalAlignment: arr.isNext ? Text.AlignLeft : Text.AlignRight; width: 96
                    elide: Text.ElideRight   // "Alimentation" overflowed the fixed column
                    Behavior on color { ColorAnimation { duration: 140 } }
                    onTextChanged: if (Motion.on && root.visible) navDip.restart()
                    SequentialAnimation { id: navDip
                        NumberAnimation { target: navLabel; property: "opacity"; to: 0.25; duration: 80 }
                        NumberAnimation { target: navLabel; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    } }
            }
        }
        scale: hov.lift
        // shared lift; fill/rim invisible — the arrow draws its own HoverHalo
        HoverLift { id: hov; liftTo: 1.08; fillAlpha: 0; rimAlpha: 0; pressed: ma.pressed }
        HoverHalo { hovered: hov.hovered; pressed: ma.pressed; tint: arr.tint; pad: -14; strength: 0.22 }
        MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: arr.isNext ? CarouselManager.next() : CarouselManager.prev() }
    }

    // ±580 so the arrows clear even the widest surface (the Selene Control codex ≈ 1080px)
    Arrow {
        id: leftArrow; isNext: false; surf: root.prevS()
        x: parent.width/2 - 580 - width/2; y: parent.height/2 - height/2
    }
    Arrow {
        id: rightArrow; isNext: true; surf: root.nextS()
        x: parent.width/2 + 580 - width/2; y: parent.height/2 - height/2
    }
}
