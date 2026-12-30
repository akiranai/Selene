import ".."
import "../.."
import QtQuick

// Settings · Mouse and keyboard: speed, the look of the pointer, its trail, keys, touchpad. Rows with `opt` are Hyprland's own
// (HyprOptions), see WindowsPage. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    readonly property bool golden: Config.cursorLook === "golden"
    // the kinds of trail in use, and whose own rows are shown: with the seasons there may be four of them
    readonly property var trails: [{ key: "blossom", label: Config.t("control.cursorTrailBlossom") }, { key: "fireflies", label: Config.t("control.cursorTrailFireflies") }, { key: "mist", label: Config.t("control.cursorTrailMist") }, { key: "aurora", label: Config.t("control.cursorTrailAurora") }, { key: "twig", label: Config.t("control.cursorTrailTwig") }, { key: "braid", label: Config.t("control.motionCursorStyleBraid") }, { key: "comet", label: Config.t("control.motionCursorStyleComet") }]
    readonly property bool byYear: Config.cursorTrailStyle === "season"
    readonly property bool usualYear: Object.keys(Effects.trailUsual).every(function(k, i) { return Effects.trailSeasons[i] === Effects.trailUsual[k] })
    readonly property var inUse: byYear ? trails.filter(function(o) { return Effects.trailSeasons.indexOf(o.key) >= 0 }) : trails.filter(function(o) { return o.key === Config.cursorTrailStyle })
    property string picked: ""
    readonly property string trail: inUse.some(function(o) { return o.key === page.picked }) ? picked : Effects.trailKind
    readonly property bool lines: trail === "braid" || trail === "comet"      // always in the two colours of one's own
    readonly property bool paints: Config.cursorTrail || Config.cursorClick !== "none"      // what a click leaves behind has the same size, time, strength and colours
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
    PickRow { key: "cursorTrailStyle"; live: Config.cursorTrail; label: Config.t("control.motionCursorStyleLabel"); hint: page.usualYear ? Config.t("control.cursorTrailSeasons") : ""
              options: [{ key: "season", label: Config.t("control.fxWay-season") }].concat(page.trails) }
    Fold { visible: page.byYear && Config.cursorTrail; label: Config.t("control.trailYear"); hint: Config.t("control.trailYearHint")
        PickRow { key: "cursorTrailYear"; part: "spring"; usual: Effects.trailUsual.spring; label: Config.t("control.trailSpring"); options: page.trails }
        PickRow { key: "cursorTrailYear"; part: "summer"; usual: Effects.trailUsual.summer; label: Config.t("control.trailSummer"); options: page.trails }
        PickRow { key: "cursorTrailYear"; part: "autumn"; usual: Effects.trailUsual.autumn; label: Config.t("control.trailAutumn"); options: page.trails }
        PickRow { key: "cursorTrailYear"; part: "winter"; usual: Effects.trailUsual.winter; label: Config.t("control.trailWinter"); options: page.trails } }
    SliderRow { key: "cursorTrailSize"; live: page.paints; label: Config.t("control.trailSize"); from: 0.6; to: 1.6; shows: 100; suffix: " %" }
    SliderRow { key: "cursorTrailStay"; live: page.paints; label: Config.t("control.trailStay"); from: 0.5; to: 1.8; shows: 100; suffix: " %" }
    SliderRow { key: "cursorTrailLight"; live: page.paints; label: Config.t("control.trailLight"); from: 0.15; shows: 100; suffix: " %" }
    ToggleRow { key: "cursorTrailQuick"; live: Config.cursorTrail; label: Config.t("control.trailQuick"); hint: Config.t("control.trailQuickHint") }
    // what only one kind has
    PickRow { shown: page.inUse.length > 1; live: Config.cursorTrail; label: Config.t("control.trailOf"); value: page.trail; options: page.inUse; onPicked: function(k) { page.picked = k } }
    PickRow { key: "cursorTrailTint"; shown: !page.lines; live: page.paints; label: Config.t("control.trailTint"); value: now === "sky" && page.trail !== "aurora" ? "palette" : now
              options: [{ key: "palette", label: Config.t("control.asPalette") }, { key: "own", label: Config.t("control.trailTintOwn") }].concat(page.trail === "aurora" ? [{ key: "sky", label: Config.t("control.trailTintSky") }] : []) }
    ColorPick { key: "cursorTrailColor"; shown: page.lines || Config.cursorTrailTint === "own"; live: page.paints; label: Config.t("control.motionCursorColor") }
    ColorPick { key: "cursorTrailColor2"; shown: page.lines || Config.cursorTrailTint === "own"; live: page.paints; label: Config.t("control.motionCursorColor2"); hint: page.lines ? Config.t("control.motionCursorGradHint") : ""; none: Config.t("control.oneColour") }
    PickRow { key: "trailPetalsShape"; shown: page.trail === "blossom"; live: Config.cursorTrail; label: Config.t("control.trailPetalsShape")
              options: [{ key: "petal", label: Config.t("control.trailPetalsPetal") }, { key: "flower", label: Config.t("control.trailPetalsFlower") }, { key: "leaf", label: Config.t("control.trailPetalsLeaf") }] }
    SliderRow { key: "trailPetalsMany"; shown: page.trail === "blossom"; live: Config.cursorTrail; label: Config.t("control.trailPetalsMany"); from: 0.3; to: 2; shows: 100; suffix: " %" }
    PickRow { key: "trailPetalsWind"; shown: page.trail === "blossom"; live: Config.cursorTrail; label: Config.t("control.trailPetalsWind"); hint: Config.t("control.trailPetalsWindHint")
              options: [{ key: "none", label: Config.t("control.trailPetalsWindNone") }, { key: "light", label: Config.t("control.trailPetalsWindLight") }, { key: "real", label: Config.t("control.trailPetalsWindReal") }] }
    SliderRow { key: "trailFliesMany"; shown: page.trail === "fireflies"; live: Config.cursorTrail; label: Config.t("control.trailFliesMany"); from: 3; to: 8; step: 1 }
    SliderRow { key: "trailFliesFar"; shown: page.trail === "fireflies"; live: Config.cursorTrail; label: Config.t("control.trailFliesFar"); from: 0.5; to: 2; shows: 100; suffix: " %" }
    SliderRow { key: "trailFliesStay"; shown: page.trail === "fireflies"; live: Config.cursorTrail; label: Config.t("control.trailFliesStay"); from: 2; to: 15; step: 0.5; suffix: " s" }
    SliderRow { key: "trailMistThick"; shown: page.trail === "mist"; live: Config.cursorTrail; label: Config.t("control.trailMistThick"); from: 0.4; to: 1.8; shows: 100; suffix: " %" }
    SliderRow { key: "trailMistCurls"; shown: page.trail === "mist"; live: Config.cursorTrail; label: Config.t("control.trailMistCurls"); shows: 100; suffix: " %" }
    PickRow { key: "trailMistRise"; shown: page.trail === "mist"; live: Config.cursorTrail; label: Config.t("control.trailMistRise")
              options: [{ key: "still", label: Config.t("control.trailMistStill") }, { key: "breath", label: Config.t("control.trailMistBreath") }, { key: "rises", label: Config.t("control.trailMistRises") }] }
    SliderRow { key: "trailNorthHigh"; shown: page.trail === "aurora"; live: Config.cursorTrail; label: Config.t("control.trailNorthHigh"); from: 0.5; to: 1.6; shows: 100; suffix: " %" }
    SliderRow { key: "trailNorthLively"; shown: page.trail === "aurora"; live: Config.cursorTrail; label: Config.t("control.trailNorthLively"); from: 0.2; to: 2; shows: 100; suffix: " %" }
    ToggleRow { key: "trailNorthStars"; shown: page.trail === "aurora"; live: Config.cursorTrail; label: Config.t("control.trailNorthStars") }
    ToggleRow { key: "trailTwigYear"; shown: page.trail === "twig"; live: Config.cursorTrail; label: Config.t("control.trailTwigYear"); hint: Config.t("control.trailTwigYearHint") }
    SliderRow { key: "trailTwigFlowers"; shown: page.trail === "twig"; live: Config.cursorTrail; label: Config.t("control.trailTwigFlowers"); to: 1.6; shows: 100; suffix: " %" }
    SliderRow { key: "trailTwigSide"; shown: page.trail === "twig"; live: Config.cursorTrail; label: Config.t("control.trailTwigSide"); to: 1.6; shows: 100; suffix: " %" }
    PickRow { key: "cursorStrands"; number: true; live: Config.cursorTrail; shown: page.trail === "braid"; label: Config.t("control.motionCursorStrands"); options: [{ key: "3", label: "3" }, { key: "4", label: "4" }] }
    SliderRow { key: "cursorSmoke"; shown: page.lines; live: Config.cursorTrail; label: Config.t("control.motionCursorSmoke"); shows: 100; suffix: " %" }

    Head { text: Config.t("control.clickTitle") }
    PickRow { key: "cursorClick"; label: Config.t("control.clickLeaves"); hint: Config.t("control.clickLeavesHint")
              options: [{ key: "none", label: Config.t("control.clickNone") }, { key: "petals", label: Config.t("control.clickPetals") }, { key: "sparks", label: Config.t("control.clickSparks") }, { key: "ring", label: Config.t("control.clickRing") }] }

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
    PickRow { key: "cursorDustKind"; live: Effects.dynCursorsActive && Config.cursorShake; label: Config.t("control.dustKind"); hint: Config.t("control.dustKindHint")
              options: [{ key: "stars", label: Config.t("control.dustStars") }, { key: "season", label: Config.t("control.dustSeason") }] }
    SliderRow { key: "cursorDustMany"; live: Effects.dynCursorsActive && Config.cursorShake; label: Config.t("control.dustMany"); from: 0.4; to: 2; shows: 100; suffix: " %" }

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
