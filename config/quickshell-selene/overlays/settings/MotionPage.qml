import ".."
import "../.."
import QtQuick

// Settings · Motion and sound. One page of SeleneControl.qml, which keeps the shared state (ctl).
Column {
    id: page
    required property var ctl
    spacing: 4
    Head { text: Config.t("control.motionTitle") }
    ToggleRow { key: "animations"; label: Config.t("control.motionAnimationsLabel"); hint: Config.t("control.motionAnimationsHint") }
    SliderRow { key: "animSpeed"; live: Config.animations; label: Config.t("control.motionAnimSpeed"); from: 0.5; to: 2; suffix: "×" }
    SliderRow { key: "carouselDuration"; live: Config.animations; label: Config.t("control.carouselDuration"); from: 250; to: 1200; step: 50; suffix: " ms" }
    SliderRow { key: "motionFeel"; live: Config.animations; label: Config.t("control.motionFeel"); hint: Config.t("control.motionFeelHint"); shows: 100; suffix: " %" }
    SliderRow { key: "animFps"; live: Config.animations; label: Config.t("control.motionAnimFps"); hint: Config.t("control.motionAnimFpsHint"); from: 24; to: 144; step: 12; suffix: " fps" }
    ToggleRow { key: "lightScenes"; label: Config.t("control.lightScenes"); hint: Config.t("control.lightScenesHint") }
    ToggleRow { key: "batteryLight"; shown: Laptop.present; label: Config.t("control.batteryLight"); hint: Config.t("control.batteryLightHint") }

    Head { text: Config.t("control.soundTitle") }
    ToggleRow { key: "uiSounds"; label: Config.t("control.uiSoundsLabel"); hint: Config.t("control.uiSoundsHint"); onChanged: function(v) { if (v) Sounds.play("open") } }
    SliderRow { key: "uiSoundVolume"; live: Config.uiSounds; label: Config.t("control.uiSoundVolume"); from: 0.05; shows: 100; suffix: " %"; onMoved: Sounds.play("message") }
    ToggleRow { key: "audioFollowBt"; label: Config.t("control.audioFollowBt"); hint: Config.t("control.audioFollowBtHint") }

    // effects rest behind a fullscreen window (a game); the programs named here are no games
    Head { text: Config.t("control.fxExclTitle") }
    Info { text: Config.t("control.fxExclHint") }
    Flow { width: parent.width; spacing: 8; visible: Config.effectsExclusions.length > 0
        Repeater { model: Config.effectsExclusions; SelButton { required property string modelData; on: true; label: modelData + "  ✕"; onAct: ctl.removeExclusion(modelData) } } }
    Info { visible: others.model.length > 0; text: Config.t("control.fxExclRunning") }
    Flow { width: parent.width; spacing: 8
        Repeater { id: others; model: ctl.runningApps.filter(function(a) { return Config.effectsExclusions.indexOf(a) < 0 }); SelButton { required property string modelData; label: "+  " + modelData; onAct: ctl.addExclusion(modelData) } } }
    Field { add: true; mono: true; width: Math.min(parent.width, Theme.cfs(340)); place: Config.t("control.fxExclAdd"); onGiven: function(t) { ctl.addExclusion(t) } }
}
