import ".."
import QtQuick
import Quickshell

// The painted lake seen from the side (shaders/moon-gate.frag). place: "lake" open water under a blossom branch, "gate" the old
// cherry tree grown round its stone ring, "vision" the lake alone with the moon in the middle. Used by the wallpapers and by Vision.
Item {
    id: lake
    property string place: "lake"
    property real time: 0
    property double wall: Date.now()         // for season and wind, which the lock screen reads at the same clock
    property bool weather: true              // rain, snow and fog as outside; false: a clear night
    property var turn: null                  // LightTurn: its colours
    property real arrived: 1                 // 0..1 how far the scene has spread from the moon over what is behind it
    readonly property bool ready: [cloudSrc, formSrc, farSrc, moonSrc, leftSrc, rightSrc, lotusSrc, treeSrc].every(function(p) { return p.source.toString() === "" || p.status === Image.Ready || p.status === Image.Error })
    readonly property alias moonAt: scene.moonAt

    component Piece: Image { visible: false; mipmap: true; asynchronous: true }
    readonly property bool gate: place === "gate"
    readonly property bool vision: place === "vision"
    readonly property string corner: gate ? "gate" : "lake"
    Piece { id: cloudSrc; source: Quickshell.shellPath("assets/painted/cloud-banks.png") }
    Piece { id: formSrc;  source: Quickshell.shellPath("assets/painted/cloud-forms.png"); mipmap: false }
    Piece { id: farSrc;   source: Quickshell.shellPath("assets/painted/lake-hills-far.png") }
    Piece { id: moonSrc;  source: Quickshell.shellPath("assets/painted/lake-moon.png") }
    Piece { id: leftSrc;  source: Quickshell.shellPath("assets/painted/lilies-" + lake.corner + "-left.png") }
    Piece { id: rightSrc; source: Quickshell.shellPath("assets/painted/lilies-" + lake.corner + "-right.png") }
    Piece { id: lotusSrc; source: lake.gate ? Quickshell.shellPath("assets/painted/lotus-gate.png") : "" }
    Piece { id: treeSrc;  source: lake.vision ? "" : Quickshell.shellPath(lake.gate ? "assets/painted/gate-tree.png" : "assets/painted/menu-branch-a.png") }
    // mist, northern light, how the clouds change and what they leave of the moonlight: soft and slow, so they are drawn small and the scene only looks them up (half the cost, same picture).
    // Eight times a second is enough for them. Whenever this small picture changes, Qt draws the whole window a second time: at every step of the scene that would be double the work.
    ShaderEffect {
        id: airsIn
        readonly property real fine: Math.min(1, 440 / Math.max(1, lake.height))
        width: Math.max(1, Math.round(lake.width * fine)); height: 3 * Math.max(1, Math.round(lake.height * 0.79 * fine))
        fragmentShader: Quickshell.shellPath("shaders/moon-gate-air.frag.qsb")
        property var hills: treeSrc
        property var clouds: cloudSrc
        property real time: Math.floor(lake.time * 8) / 8
        property size res: scene.res
        property point moonAt: scene.moonAt
        property real gx: scene.gx
        property vector4d spray: scene.spray
        property real moonR: scene.moonR
        property real phase: scene.phase
    }
    ShaderEffectSource { id: airsSrc; visible: false; sourceItem: airsIn; hideSource: true; smooth: true; format: ShaderEffectSource.RGBA16F; width: airsIn.width; height: airsIn.height; textureSize: Qt.size(width, height) }
    Lighter {
        anchors.fill: parent
        ShaderEffect {
            id: scene
            anchors.fill: parent
            blending: lake.arrived < 1 || lake.opacity < 1
            readonly property var year: lake.vision ? [0, 0, 0] : LockNature.slowSeason(lake.wall)      // Vision is about colours: always in blossom, whatever the season
            // the water lilies lie in the lower corners and leave the reflection open; on an upright screen there is room for one bank only
            readonly property real wide: Math.max(0, Math.min(1, (width / Math.max(1, height) - 1.78) / 0.6))        // 0 on an ordinary screen, 1 on a very wide one
            readonly property bool upright: width < height * 1.2
            readonly property var all: lake.turn ? lake.turn.nights : []
            fragmentShader: Quickshell.shellPath("shaders/moon-gate.frag.qsb")
            property var clouds: cloudSrc
            property var forms: formSrc
            property var hills: treeSrc
            property var farHills: farSrc
            property var moonTex: moonSrc
            property var airs: airsSrc
            property var bankL: leftSrc
            property var bankR: rightSrc
            property var lotus: lotusSrc
            property real time: lake.time
            property real horizon: 0.60
            property real moonR: lake.vision ? 0.15 * Math.min(1, 0.9 * width / Math.max(1, height)) : lake.gate ? 0.066 : 0.14
            property real moonFit: 0.985
            property real phase: Painted.moon
            property real arrived: lake.arrived
            property real gain: 1
            property size res: Qt.size(width, height)
            property point moonAt: lake.vision ? Qt.point(0.5, 0.29) : lake.gate ? Qt.point(gx, 0.600) : Qt.point(0.40, 0.33)
            property vector4d beats: Qt.vector4d(1, 1, 1, 1)
            property vector4d air: Qt.vector4d(lake.weather ? LockNature.rain : 0, lake.weather ? LockNature.snow : 0, year[0], year[1])
            property vector4d more: Qt.vector4d(0, 0, 0, year[2])
            property vector4d mood: lake.weather ? Qt.vector4d(LockNature.fog, LockNature.wind, LockNature.carried(lake.wall), LockNature.cloud) : Qt.vector4d(0, 0.2, lake.time * 0.01, 0)
            property real rainTime: time % 600
            property real gx: lake.gate ? 0.62 : lake.vision ? -3 : -0.6
            property vector4d banks: lake.vision ? (upright ? Qt.vector4d(0, 0, 0.075, 0.065) : Qt.vector4d(0.62, 0.66, 0.075, 0.065)) : upright ? Qt.vector4d(lake.gate ? 0 : 0.95, lake.gate ? 0.95 : 0, 0.01, 0.01)
                                   : lake.gate ? Qt.vector4d(0.80 + 0.20 * wide, 0.80 + 0.20 * wide, 0.01, 0.01) : Qt.vector4d(0.90, 0.95, 0.01, 0.01)
            // tall lotus in front of the ring; the open lake stays open (chosen 2026-12-27)
            property vector4d stand: lake.gate && !upright ? Qt.vector4d(0.22 + 0.05 * wide, 0.50 + 0.06 * wide, 0.12 + 0.05 * wide, 0.38 + 0.04 * wide) : Qt.vector4d(0, 0, 0, 0)
            property vector4d spray: { var w = 0.84 + 0.12 * wide; return lake.gate || lake.vision ? Qt.vector4d(0, 0, 0, 0) : Qt.vector4d(0.04 - w, -0.03, w, w * 0.75) }
            // the colours: up to four nights, the light of the newer ones on its way from the moon
            property vector4d spread: lake.turn ? Qt.vector4d(lake.turn.come.x, lake.turn.come.y, lake.turn.come.z, 0) : Qt.vector4d(0, 0, 0, 0)
            function sheet(k, second) { return lake.turn ? lake.turn.sheet(all, k, second) : Qt.matrix4x4() }
            property matrix4x4 n0a: sheet(0, false)
            property matrix4x4 n0b: sheet(0, true)
            property matrix4x4 n1a: sheet(1, false)
            property matrix4x4 n1b: sheet(1, true)
            property matrix4x4 n2a: sheet(2, false)
            property matrix4x4 n2b: sheet(2, true)
            property matrix4x4 n3a: sheet(3, false)
            property matrix4x4 n3b: sheet(3, true)
        }
    }
}
