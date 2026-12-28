import "."
import QtQuick

// AuroraLayer — the three-style aurora of the hour (SkyHours curtains / veils / crown),
// drawn as pure added light over the sky (shaders/aurora.frag). Rendered at half height
// (rays run vertically, so full width keeps them crisp while the soft vertical falloff is
// cheap). Phase clock: advances by the backdrop's own clock (`iTime`, already gated on
// open-state + motion) times the user's aurora speed, so changing either never jumps.
Item {
    id: au
    property var   hour: null
    property real  iTime: 0
    // the picture's moon (SpaceBackdrop maps the sky's anchor); without one the crown's
    // weight goes to the veils
    property point moon: Qt.point(0.80, 0.22)
    property real  moonRadius: 0.12               // fraction of height
    property bool  moonOn: false
    property point calmCenter: Qt.point(0.5, 0.5)
    property real  calmRadius: 0.25               // disc radius, fraction of height (0 = no calm hole)
    property real  horizon: 0.60
    // overall strength: the hour's × the user's (Config 0.7 = as drawn, 0..2)
    // (×1.6: the first level was too faint on the real picture — checkpoint #1)
    property real  scale_: 1.0                    // a surface's own aurora boost (screensaver ×1.3)
    readonly property real strength: hour ? 1.6 * scale_ * hour.auroraAmt * Config.cosmicAurora / 0.7 : 0
    readonly property bool active: strength >= 0.01

    property real phase: 0
    property real _last: 0
    onITimeChanged: {
        var d = iTime - _last
        _last = iTime
        if (d > 0 && d < 1) phase += d * Config.cosmicAuroraSpeed
    }

    visible: active
    layer.enabled: active
    layer.textureSize: Qt.size(Math.max(1, width * Screen.devicePixelRatio), Math.max(1, height * Screen.devicePixelRatio / 2))
    layer.smooth: true

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/aurora.frag.qsb")
        blending: true
        property size  res: Qt.size(au.width, au.height)
        property real  t: au.phase
        property real  curtains: au.hour ? au.hour.curtains * au.strength : 0
        property real  veils:    au.hour ? (au.hour.veils + (au.moonOn ? 0 : au.hour.crown)) * au.strength : 0
        property real  crown:    au.hour && au.moonOn ? au.hour.crown * au.strength : 0
        property real  veilY:    au.hour ? (au.hour.veilY || 0) : 0
        property color hem:      au.hour ? au.hour.hem : "black"
        property color tip:      au.hour ? au.hour.tip : "black"
        property color veilC:    au.hour && au.hour.veil ? au.hour.veil : "#bfe3ff"
        property color crownTip: Theme.gold
        property point moon:     au.moon
        property real  moonR:    au.moonRadius
        property real  moonOn:   au.moonOn ? 1 : 0
        property point calmC:    au.calmCenter
        property real  calmR:    au.calmRadius
        property real  horizon:  au.horizon
    }
}
