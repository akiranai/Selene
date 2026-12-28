import ".."
import QtQuick

// SoftEdges — a page that goes on beyond its edge fades out there, on the plate, instead of being cut through the middle of a word.
// What is brought into sight should stop `reach` before it (ScrollMark: edge).
Item {
    id: soft
    required property Flickable view
    property bool across: false            // it runs from left to right
    property real reach: Theme.cfs(across ? 26 : 13)
    x: view.x; y: view.y; width: view.width; height: view.height
    component Edge: Rectangle {
        property bool end: false           // the lower or the right one
        property bool more: false
        width: soft.across ? soft.reach : soft.width; height: soft.across ? soft.height : soft.reach
        x: soft.across && end ? soft.width - width : 0; y: !soft.across && end ? soft.height - height : 0
        opacity: more ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 120 } }
        gradient: Gradient {
            orientation: soft.across ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: end ? 1 : 0; color: Theme.panelFill }
            GradientStop { position: end ? 0 : 1; color: Theme.tint(Theme.panelFill, 0) }
        }
    }
    // the first row of a list stands whole at the edge after scrolling: then nothing fades
    readonly property bool cut: {
        if (!view.itemAt) return true
        var at = across ? view.contentX : view.contentY, it = across ? view.itemAt(at + 2, 2) : view.itemAt(2, at + 2)
        return !!it && (across ? it.x : it.y) < at - 1
    }
    Edge { more: soft.cut && !(soft.across ? soft.view.atXBeginning : soft.view.atYBeginning) }
    Edge { end: true; more: !(soft.across ? soft.view.atXEnd : soft.view.atYEnd) }
}
