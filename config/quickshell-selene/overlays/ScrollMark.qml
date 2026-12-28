import ".."
import QtQuick

// ScrollMark — where one is in a long list: a thin line on its right side, which can be pulled. It also brings a place into
// sight: reveal(top, bottom) lets the list glide as far as needed, bring(i) does it for a row of a ListView whose rows are not all alike,
// by(d) is for the arrow keys.
Item {
    id: mark
    required property Flickable view
    property real step: 1                  // height of a row, if they are all alike: none is cut when it is pulled
    property real edge: 0                  // what fades at the lower edge (SoftEdges): the row stops above it
    readonly property real part: view.visibleArea.heightRatio
    x: view.x + view.width + 2; y: view.y; width: 10; height: view.height
    opacity: part > 0 && part < 0.999 ? 1 : 0
    Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: Theme.durFast } }
    function at() { return glide.running ? glide.to : view.contentY }
    function by(d, atOnce) { var now = at(); run(Math.max(view.originY, Math.min(view.originY + Math.max(0, view.contentHeight - view.height), now + d)), now, atOnce) }
    function reveal(top, bottom, atOnce) { var now = at(); by(top < now ? top - now : Math.max(0, bottom - view.height - now), atOnce) }
    function bring(i, atOnce) {
        var y = view.contentY, now = at()
        glide.stop(); view.contentY = now; view.positionViewAtIndex(i, ListView.Contain); var to = view.contentY
        if (to > now && i < view.count - 1) to += edge
        // far away the list only guesses how high its rows are: it goes there at once and glides the last bit
        if (Math.abs(to - y) > view.height) y = to - (to > y ? 80 : -80)
        view.contentY = y; run(to, y, atOnce)
    }
    function run(to, now, atOnce) { if (!Motion.on || atOnce) { glide.stop(); view.contentY = to } else if (to !== now) { glide.to = to; glide.restart() } }
    NumberAnimation { id: glide; target: mark.view; property: "contentY"; duration: 180; easing.type: Easing.OutCubic }
    Connections { target: mark.view; function onMovementStarted() { glide.stop() } }
    Rectangle {
        x: 4; width: 2; radius: 1
        height: Math.max(24, mark.part * mark.height)
        y: (mark.height - height) * Math.max(0, Math.min(1, mark.view.visibleArea.yPosition / Math.max(0.001, 1 - mark.part)))
        color: Theme.tint(Theme.gold, pull.pressed ? 0.9 : pull.containsMouse ? 0.7 : 0.38)
        Behavior on color { enabled: Motion.on; ColorAnimation { duration: 120 } }
    }
    MouseArea { id: pull
        anchors.fill: parent; enabled: mark.opacity > 0; hoverEnabled: true
        function to(y) { glide.stop(); mark.view.contentY = mark.view.originY + Math.round(Math.max(0, Math.min(1, y / height)) * Math.max(0, mark.view.contentHeight - mark.view.height) / mark.step) * mark.step }
        onPressed: function(e) { to(e.y) }
        onPositionChanged: function(e) { if (pressed) to(e.y) }
    }
}
