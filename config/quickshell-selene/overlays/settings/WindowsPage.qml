import ".."
import "../.."
import QtQuick

// Settings · Windows: gaps, transparency, blur, opening and closing. Rows with `opt` are Hyprland's own (HyprOptions): a
// change is tried for 15 s, the bar with Keep and Go back is in SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 8
    readonly property bool own: Config.fxWay === "one"
    readonly property bool moves: Effects.windowFxActive && Config.fxWay !== "none"
    readonly property bool blurs: !!HyprOptions.get("decoration:blur:enabled", false)
    readonly property var ways: ["void", "blossom", "butterflies", "aurora", "starlight", "stardust", "leaves", "fireflies", "none"].map(function(k) { return { key: k, label: Config.t("control.fx-" + k) } })

    Info { text: Config.t("hypr.info") }
    Head { text: Config.t("hypr.windows") }
    PickRow { opt: "general:layout"; label: Config.t("hypr.layout"); options: ["dwindle", "master", "scrolling", "monocle"].map(function(k) { return { key: k, label: Config.t("hypr.layout-" + k) } }) }
    SliderRow { opt: "general:gaps_in"; label: Config.t("hypr.gapsIn"); to: 30; step: 1; suffix: " px" }
    SliderRow { opt: "general:gaps_out"; label: Config.t("hypr.gapsOut"); to: 60; step: 1; suffix: " px" }
    SliderRow { opt: "general:border_size"; label: Config.t("hypr.border"); to: 8; step: 1; suffix: " px" }
    SliderRow { opt: "decoration:rounding"; label: Config.t("hypr.rounding"); to: 30; step: 1; suffix: " px" }
    ToggleRow { opt: "general:resize_on_border"; label: Config.t("hypr.resizeBorder") }

    Head { text: Config.t("hypr.glass") }
    SliderRow { opt: "decoration:active_opacity"; label: Config.t("hypr.active"); hint: Config.t("control.solidHint"); from: 0.5; step: 0.01; shows: 100; suffix: " %" }
    SliderRow { opt: "decoration:inactive_opacity"; label: Config.t("hypr.inactive"); from: 0.5; step: 0.01; shows: 100; suffix: " %" }
    SliderRow { key: "panelAlpha"; label: Config.t("hypr.panels"); hint: Config.t("hypr.panelsInfo"); from: 0.6; step: 0.01; shows: 100; suffix: " %" }
    ToggleRow { opt: "decoration:dim_inactive"; label: Config.t("hypr.dim") }
    SliderRow { opt: "decoration:dim_strength"; live: !!HyprOptions.get("decoration:dim_inactive", false); label: Config.t("hypr.dimStrength"); to: 0.9; step: 0.01; shows: 100; suffix: " %" }

    Head { text: Config.t("hypr.blurTitle") }
    ToggleRow { opt: "decoration:blur:enabled"; label: Config.t("hypr.blur"); hint: Config.t("hypr.blurHint") }
    SliderRow { opt: "decoration:blur:size"; live: page.blurs; label: Config.t("hypr.blurSize"); from: 1; to: 20; step: 1 }
    SliderRow { opt: "decoration:blur:passes"; live: page.blurs; label: Config.t("hypr.blurPasses"); from: 1; to: 5; step: 1 }
    PickRow { key: "blurStyle"; live: page.blurs; label: Config.t("control.blurStyleLabel"); options: ["kawase", "frost", "acrylic", "prism", "water", "aurora", "haze", "drops", "ripple", "heat_shimmer", "fluid_jar"].map(function(k) { return { key: k, label: Config.t("control.blurStyle_" + k) } }) }

    Head { text: Config.t("control.windowLookTitle") }
    ToggleRow { opt: "decoration:shadow:enabled"; label: Config.t("hypr.shadow") }
    ToggleRow { key: "windowGlow"; label: Config.t("control.windowGlowLabel"); hint: Config.t("control.windowGlowHint") }
    ToggleRow { key: "windowWobble"; label: Config.t("control.windowWobbleLabel"); hint: Config.t("control.windowWobbleHint") }
    ToggleRow { opt: "decoration:motion_blur:enabled"; label: Config.t("hypr.motionBlur"); hint: Config.t("hypr.motionBlurHint") }

    // needs the plugin hyprimate; without it nothing would happen
    Head { text: Config.t("control.hyprfxTitle") }
    Info { visible: !Effects.windowFxActive; text: Config.t("control.hyprfxMissing") }
    PickRow { key: "fxWay"; live: Effects.windowFxActive; label: Config.t("control.fxWay"); hint: Config.t("control.fxWayHint"); options: ["season", "each", "one", "none"].map(function(k) { return { key: k, label: Config.t("control.fxWay-" + k) } }) }
    ToggleRow { key: "fxVisits"; shown: Config.fxWay === "season"; live: Effects.windowFxActive; label: Config.t("control.fxVisits"); hint: Config.t("control.fxVisitsHint") }
    PickRow { key: "fxOpenEffect"; shown: page.own; live: Effects.windowFxActive; label: Config.t("control.hyprfxOpen"); options: page.ways }
    PickRow { key: "fxCloseEffect"; shown: page.own; live: Effects.windowFxActive; label: Config.t("control.hyprfxClose"); options: page.ways }
    SliderRow { key: "fxOpenMs"; live: page.moves && !(page.own && Config.fxOpenEffect === "none"); label: Config.t("control.hyprfxOpenDur"); from: 300; to: 2000; step: 50; suffix: " ms" }
    SliderRow { key: "fxCloseMs"; live: page.moves && !(page.own && Config.fxCloseEffect === "none"); label: Config.t("control.hyprfxCloseDur"); from: 300; to: 2000; step: 50; suffix: " ms" }
    ToggleRow { key: "fxThemeColors"; live: page.moves; label: Config.t("control.hyprfxThemeLabel"); hint: Config.t("control.hyprfxThemeHint") }
}
