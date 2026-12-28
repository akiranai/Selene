import QtQuick

// Tells a hand on the mouse from a mouse that only lies there: a menu that opens or moves under a resting
// pointer sends "entered" too, and that must not choose anything. Call reset() on opening, moved() on enter and move.
QtObject {
    property point last: Qt.point(-1, -1)
    function reset() { last = Qt.point(-1, -1) }
    function moved(item, x, y) {
        var p = item.mapToItem(null, x, y), known = last.x >= 0, far = Math.abs(p.x - last.x) + Math.abs(p.y - last.y) > 3
        if (!known || far) last = Qt.point(p.x, p.y)
        return known && far
    }
}
