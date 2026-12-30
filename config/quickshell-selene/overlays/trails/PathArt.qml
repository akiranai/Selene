import "."
import QtQuick

// A picture laid along the path of the pointer: 64 points of it as sixteen matrices (shaders/trail-path.glsl)
ShaderEffect {
    id: root
    property var way
    property int fine: 504                  // columns: a multiple of 63, so that each keeps its place on the path while points come and go
    mesh: GridMesh { resolution: Qt.size(root.fine, 1) }
    cullMode: ShaderEffect.NoCulling
    property real time: 0
    property real count: 0
    property matrix4x4 p0
    property matrix4x4 p1
    property matrix4x4 p2
    property matrix4x4 p3
    property matrix4x4 p4
    property matrix4x4 p5
    property matrix4x4 p6
    property matrix4x4 p7
    property matrix4x4 p8
    property matrix4x4 p9
    property matrix4x4 p10
    property matrix4x4 p11
    property matrix4x4 p12
    property matrix4x4 p13
    property matrix4x4 p14
    property matrix4x4 p15
    property var ink: Tint.trail
    property color shade: ink.shade
    property color middle: ink.middle
    property color light: ink.light
    property color low: ink.low
    property color high: ink.high
    property color warm: ink.warm
    property color gold: ink.gold
    visible: count > 1
    function four(a, k) { var z = a.length - 1, o = [a[Math.min(k, z)], a[Math.min(k + 1, z)], a[Math.min(k + 2, z)], a[Math.min(k + 3, z)]]
        return Qt.matrix4x4(o[0].x, o[1].x, o[2].x, o[3].x, o[0].y, o[1].y, o[2].y, o[3].y, o[0].t, o[1].t, o[2].t, o[3].t, o[0].s, o[1].s, o[2].s, o[3].s) }
    function lay() { var a = way.pts, n = a.length; time = way.time; if (n > 1) for (var k = 0; 4 * k < n; k++) root["p" + k] = four(a, 4 * k); count = n }
}
