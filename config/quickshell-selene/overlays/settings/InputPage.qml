import ".."
import "../.."
import QtQuick

// Settings · Mouse and keyboard: speed, the look of the pointer, its trail, keys, touchpad. Rows with `opt` are Hyprland's own
// (HyprOptions), see WindowsPage. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    readonly property bool golden: Config.cursorLook === "golden"
    readonly property bool older: ["braid", "comet", "stars", "ink", "petals", "bolt"].indexOf(Config.cursorTrailStyle) >= 0
    spacing: 8
    Info { text: Config.t("hypr.info") }
    Head { text: Config.t("hypr.mouse") }
    SliderRow { opt: "input:sensitivity"; label: Config.t("hypr.speed"); hint: Config.t("hypr.speedHint"); from: -1 }
    PickRow { opt: "input:accel_profile"; label: Config.t("hypr.accel"); options: [{ key: "adaptive", label: Config.t("hypr.accelAdaptive") }, { key: "flat", label: Config.t("hypr.accelFlat") }] }
    SliderRow { opt: "input:scroll_factor"; label: Config.t("hypr.scroll"); from: 0.1; to: 4; step: 0.1; suffix: "×" }
    SliderRow { key: "uiScrollSpeed"; label: Config.t("control.uiScrollSpeed"); from: 0.5; to: 4; step: 0.1; suffix: "×" }
    ToggleRow { opt: "input:natural_scroll"; label: Config.t("hypr.natural"); hint: Config.t("hypr.naturalHint") }
    ToggleRow { opt: "input:left_handed"; label: Config.t("hypr.left"); hint: Config.t("hypr.leftHint") }
    PickRow { opt: "input:follow_mouse"; number: true; label: Config.t("hypr.follow"); options: [1, 0, 2, 3].map(function(k) { return { key: "" + k, label: Config.t("hypr.follow" + k) } }) }

    Head { text: Config.t("control.cursorColorTitle") }
    PickRow { key: "cursorLook"; label: Config.t("control.cursorLook"); options: [{ key: "aurora", label: Config.t("control.cursorLookAurora") }, { key: "golden", label: Config.t("control.cursorLookGolden") }] }
    SliderRow { key: "cursorSize"; label: Config.t("control.cursorSize"); hint: Config.t("control.cursorSizeHint"); from: 16; to: 48; step: 2; suffix: " px" }
    ColorPick { key: "cursorLightColor"; shown: !page.golden; label: Config.t("control.cursorLight"); hint: Config.t("control.cursorLightHint"); none: Config.t("control.asPalette"); auto: "" + Painted.sky[3] }
    ColorPick { key: "cursorLightColor2"; shown: !page.golden; label: Config.t("control.cursorLight2"); none: Config.t("control.asPalette"); auto: "" + Painted.sky[4] }
    ColorPick { key: "cursorBodyColor"; shown: page.golden; label: Config.t("control.cursorBodyColor"); none: Config.t("control.asPalette"); auto: "" + Theme.gold }
    ColorPick { key: "cursorOutlineColor"; shown: page.golden; label: Config.t("control.cursorOutlineColor"); none: Config.t("control.asPalette"); auto: "" + Theme.midnight }
    SliderRow { opt: "cursor:inactive_timeout"; label: Config.t("hypr.hide"); to: 30; step: 1; told: function(v) { return v > 0 ? v + " s" : Config.t("control.never") } }

    Head { text: Config.t("control.cursorTrailTitle") }
    ToggleRow { key: "cursorTrail"; label: Config.t("control.motionCursorTrailLabel"); hint: Config.t("control.motionCursorTrailHint") }
    PickRow { key: "cursorTrailStyle"; live: Config.cursorTrail; label: Config.t("control.motionCursorStyleLabel"); hint: Config.t("control.cursorTrailSeasons")
              options: [{ key: "season", label: Config.t("control.fxWay-season") }, { key: "blossom", label: Config.t("control.cursorTrailBlossom") }, { key: "fireflies", label: Config.t("control.cursorTrailFireflies") },
                        { key: "mist", label: Config.t("control.cursorTrailMist") }, { key: "aurora", label: Config.t("control.cursorTrailAurora") }, { key: "twig", label: Config.t("control.cursorTrailTwig") }] }
    PickRow { key: "cursorTrailStyle"; keys: []; live: Config.cursorTrail; label: Config.t("control.cursorTrailOlder")
              options: [{ key: "braid", label: Config.t("control.motionCursorStyleBraid") }, { key: "comet", label: Config.t("control.motionCursorStyleComet") }, { key: "stars", label: Config.t("control.motionCursorStyleStars") },
                        { key: "ink", label: Config.t("control.motionCursorStyleInk") }, { key: "petals", label: Config.t("control.motionCursorStylePetals") }, { key: "bolt", label: Config.t("control.motionCursorStyleBolt") }] }
    PickRow { key: "cursorStrands"; number: true; live: Config.cursorTrail; shown: Config.cursorTrailStyle === "braid"; label: Config.t("control.motionCursorStrands"); options: [{ key: "3", label: "3" }, { key: "4", label: "4" }] }
    ColorPick { key: "cursorTrailColor"; shown: page.older; live: Config.cursorTrail; label: Config.t("control.motionCursorColor") }
    ColorPick { key: "cursorTrailColor2"; shown: page.older; live: Config.cursorTrail; label: Config.t("control.motionCursorColor2"); hint: Config.t("control.motionCursorGradHint"); none: Config.t("control.oneColour") }
    SliderRow { key: "cursorSmoke"; shown: ["braid", "comet", "petals"].indexOf(Config.cursorTrailStyle) >= 0; live: Config.cursorTrail; label: Config.t("control.motionCursorSmoke"); shows: 100; suffix: " %" }

    // needs the plugin dynamic-cursors; without it nothing would happen
    Head { text: Config.t("control.cursorPoseTitle") }
    Info { visible: !Effects.dynCursorsActive; text: Config.t("control.dynCursorsMissing") }
    PickRow { key: "cursorDynMode"; live: Effects.dynCursorsActive; label: Config.t("control.motionCursorDynMode"); hint: Config.t("control.motionCursorDynHint")
              options: [{ key: "none", label: Config.t("control.motionCursorDynNone") }, { key: "rotate", label: Config.t("control.motionCursorDynRotate") }, { key: "tilt", label: Config.t("control.motionCursorDynTilt") }, { key: "stretch", label: Config.t("control.motionCursorDynStretch") }] }
    SliderRow { key: "cursorRotateLength"; shown: Config.cursorDynMode === "rotate"; live: Effects.dynCursorsActive; label: Config.t("control.motionCursorDynRotateLen"); from: 10; to: 40; step: 1; suffix: " px" }
    SliderRow { key: "cursorTiltFull"; shown: Config.cursorDynMode === "tilt"; live: Effects.dynCursorsActive; label: Config.t("control.motionCursorDynTiltFull"); from: 15; to: 85; step: 1; suffix: "°" }
    SliderRow { key: "cursorTiltLimit"; shown: Config.cursorDynMode === "tilt"; live: Effects.dynCursorsActive; label: Config.t("control.motionCursorDynTiltLimit"); from: 1000; to: 9000; step: 100; suffix: " px/s" }
    SliderRow { key: "cursorStretchLimit"; shown: Config.cursorDynMode === "stretch"; live: Effects.dynCursorsActive; label: Config.t("control.motionCursorDynStretchLimit"); from: 1000; to: 9000; step: 100; suffix: " px/s" }
    ToggleRow { key: "cursorShake"; live: Effects.dynCursorsActive; label: Config.t("control.motionCursorShakeLabel"); hint: Config.t("control.motionCursorShakeHint") }

    Head { text: Config.t("hypr.keyboard") }
    SliderRow { opt: "input:repeat_rate"; label: Config.t("hypr.repeatRate"); from: 5; to: 100; step: 1; suffix: " / s" }
    SliderRow { opt: "input:repeat_delay"; label: Config.t("hypr.repeatDelay"); from: 100; to: 1000; step: 10; suffix: " ms" }
    ToggleRow { opt: "input:numlock_by_default"; label: Config.t("hypr.numlock") }

    Head { visible: Laptop.present; text: Config.t("hypr.touchpad") }
    ToggleRow { opt: "input:touchpad:tap_to_click"; shown: Laptop.present; label: Config.t("hypr.tap") }
    ToggleRow { opt: "input:touchpad:natural_scroll"; shown: Laptop.present; label: Config.t("hypr.padNatural"); hint: Config.t("hypr.naturalHint") }
    ToggleRow { opt: "input:touchpad:disable_while_typing"; shown: Laptop.present; label: Config.t("hypr.typing") }
    SliderRow { opt: "input:touchpad:scroll_factor"; shown: Laptop.present; label: Config.t("hypr.padScroll"); from: 0.1; to: 4; step: 0.1; suffix: "×" }
}
