import "."
import Quickshell
import QtQuick

// A curtain made of a thousand fine rays, each standing on the hem (shaders/trail-veil). Where the hem folds, more rays stand behind one another: it gets brighter there by itself, with a soft edge
ShaderEffect {
    id: root
    readonly property int rays: 889         // 7 * 127: seven between two points, so each keeps its place on the hem while points come and go
    readonly property real cols: 3 * rays - 1
    mesh: GridMesh { resolution: Qt.size(root.cols, 5) }
    cullMode: ShaderEffect.NoCulling
    property real time: 0
    property real drift: 0                  // the clock of what glimmers in it
    property real count: 0
    property real unit: 0.8                 // its size
    property real tall: 1                   // how high it stands, 1 = as it was made
    property real life: 2.6                 // seconds until a piece of it has gone out
    property real quick: 1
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
    property matrix4x4 p16
    property matrix4x4 p17
    property matrix4x4 p18
    property matrix4x4 p19
    property matrix4x4 p20
    property matrix4x4 p21
    property matrix4x4 p22
    property matrix4x4 p23
    property matrix4x4 p24
    property matrix4x4 p25
    property matrix4x4 p26
    property matrix4x4 p27
    property matrix4x4 p28
    property matrix4x4 p29
    property matrix4x4 p30
    property matrix4x4 p31
    property matrix4x4 q0
    property matrix4x4 q1
    property matrix4x4 q2
    property matrix4x4 q3
    property matrix4x4 q4
    property matrix4x4 q5
    property matrix4x4 q6
    property matrix4x4 q7
    property matrix4x4 q8
    property matrix4x4 q9
    property matrix4x4 q10
    property matrix4x4 q11
    property matrix4x4 q12
    property matrix4x4 q13
    property matrix4x4 q14
    property matrix4x4 q15
    property matrix4x4 q16
    property matrix4x4 q17
    property matrix4x4 q18
    property matrix4x4 q19
    property matrix4x4 q20
    property matrix4x4 q21
    property matrix4x4 q22
    property matrix4x4 q23
    property matrix4x4 q24
    property matrix4x4 q25
    property matrix4x4 q26
    property matrix4x4 q27
    property matrix4x4 q28
    property matrix4x4 q29
    property matrix4x4 q30
    property matrix4x4 q31
    readonly property var ink: Tint.trail
    property color low: ink.low
    property color high: ink.high
    property color fresh: ink.fresh
    property color rose: ink.rose
    property color clear: ink.clear
    property real reach: ink.reach
    visible: count > 1
    vertexShader: Quickshell.shellPath("shaders/trail-veil.vert.qsb"); fragmentShader: Quickshell.shellPath("shaders/trail-veil.frag.qsb")
    // H: the points of the hem, newest first (North.qml). flat: px on the screen for one px of depth
    function lay(H, flat, now) {
        var n = H.length, z = n - 1, k, a, b, c, d; time = now; count = n; if (n < 2) return
        for (k = 0; 4 * k < n; k++) {
            a = H[4 * k]; b = H[Math.min(4 * k + 1, z)]; c = H[Math.min(4 * k + 2, z)]; d = H[Math.min(4 * k + 3, z)]
            root["p" + k] = Qt.matrix4x4(a.x, b.x, c.x, d.x, a.z * flat, b.z * flat, c.z * flat, d.z * flat, a.t, b.t, c.t, d.t, a.u, b.u, c.u, d.u)
            root["q" + k] = Qt.matrix4x4(a.tx, b.tx, c.tx, d.tx, a.ty, b.ty, c.ty, d.ty, a.lit, b.lit, c.lit, d.lit, a.front, b.front, c.front, d.front)
        }
    }
}
