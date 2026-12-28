import "."
import ".."   // shell-root module — resolves Motion/Theme from any subdir
import QtQuick

// Weather-reactive ambience layer — renders the CURRENT conditions as gentle
// scene effects (rain streaks, snowfall, lightning, drifting fog/clouds, golden
// daylight motes). Pure Rectangles/Images, modest counts, everything gated on
// `active && Motion.on` so it costs nothing at rest.
//
// Instantiate twice around content for depth:
//   WeatherFX { code: WeatherData.code; wind: WeatherData.windSpeed }                 // background: fog · clouds · sun glow
//   WeatherFX { code: …; wind: …; foreground: true }                                  // foreground: rain · snow · lightning · motes
Item {
    id: root
    property int  code: 0          // WMO weather code (WeatherData.code)
    property real wind: 0          // km/h — tilts precipitation, speeds the fog
    property bool day: true        // the sun is up (WeatherData.isDay)
    property bool active: true
    property bool foreground: false

    // ── mode from the WMO code (same families WeatherData.decode uses) ──
    readonly property bool isStorm:  code >= 95
    readonly property bool isRain:   (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || isStorm
    readonly property bool isSnow:   (code >= 71 && code <= 77) || code === 85 || code === 86
    readonly property bool isFog:    code === 45 || code === 48
    readonly property bool isCloudy: code === 2 || code === 3
    readonly property bool isClearDay: day && (code === 0 || code === 1)
    readonly property bool runFx: active && Motion.on

    // light drizzle → downpour
    readonly property real rainHeavy: (code === 65 || code === 67 || code === 82 || isStorm) ? 1
                                    : (code === 63 || code === 81) ? 0.66 : 0.35
    readonly property real rainTilt: Math.min(24, wind * 0.5)

    // ── rain — thin slanted streaks falling at wind tilt (foreground);
    // counts scale with monitor width so wide screens don't read sparse ──
    Repeater {
        model: (root.foreground && root.runFx && root.isRain)
               ? Math.round((root.width / 56) * (0.55 + 0.45 * root.rainHeavy)) : 0
        delegate: Rectangle {
            id: drop
            width: 2; height: 16 + 18 * root.rainHeavy; radius: 1
            color: Theme.tint(Theme.starlight, 0.7)
            opacity: 0.16 + Math.random() * 0.22
            rotation: root.rainTilt; transformOrigin: Item.Top
            x: Math.random() * root.width; y: -40
            SequentialAnimation {
                running: drop.visible
                loops: Animation.Infinite
                PauseAnimation { duration: Math.random() * 1200 }   // de-sync the first fall
                ScriptAction { script: { drop.x = Math.random() * root.width; drop.y = -40 - Math.random() * root.height * 0.2 } }
                NumberAnimation { target: drop; property: "y"; to: root.height + 40
                                  duration: 1500 - 800 * root.rainHeavy + Math.random() * 500 }
            }
        }
    }

    // ── lightning — random full-stage flash, occasionally double-strike (foreground) ──
    Rectangle {
        id: flash
        anchors.fill: parent
        visible: opacity > 0.004
        opacity: 0
        color: Qt.rgba(0.86, 0.82, 1.0, 1)   // white-violet
    }
    Timer {
        id: strikeTimer
        running: root.foreground && root.runFx && root.isStorm
        repeat: true
        interval: 8000 + Math.random() * 17000
        onTriggered: { interval = 8000 + Math.random() * 17000; strike.restart() }
    }
    SequentialAnimation {
        id: strike
        NumberAnimation { target: flash; property: "opacity"; to: 0.22; duration: 40 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.04; duration: 90 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.16; duration: 50 }
        NumberAnimation { target: flash; property: "opacity"; to: 0;    duration: 320; easing.type: Easing.OutCubic }
    }

    // ── snow — soft dots sinking with a lateral sway (foreground) ──
    Repeater {
        model: (root.foreground && root.runFx && root.isSnow) ? Math.round(root.width / 75) : 0
        delegate: Rectangle {
            id: flake
            property real fs: 2 + Math.random() * 2.6
            width: fs; height: fs; radius: fs / 2
            color: Theme.moonstone
            opacity: 0.18 + Math.random() * 0.3
            x: Math.random() * root.width; y: -20
            SequentialAnimation {
                running: flake.visible
                loops: Animation.Infinite
                PauseAnimation { duration: Math.random() * 4000 }
                ScriptAction { script: { flake.x = Math.random() * root.width; flake.y = -20 } }
                ParallelAnimation {
                    NumberAnimation { target: flake; property: "y"; to: root.height + 20
                                      duration: 7000 + Math.random() * 5000 }
                    SequentialAnimation {
                        loops: 2
                        NumberAnimation { target: flake; property: "x"; to: flake.x + 24 + root.wind * 1.2
                                          duration: 3000 + Math.random() * 1500; easing.type: Easing.InOutSine }
                        NumberAnimation { target: flake; property: "x"; to: flake.x - 12 + root.wind * 1.2
                                          duration: 3000 + Math.random() * 1500; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }

    // ── fog — big mist banks drifting across the lower half (background). Same
    // haze treatment as the overcast wisps: fade in/out at the edges + a gentle
    // vertical sway so they don't read as a flat sprite crossing ──
    Repeater {
        model: (!root.foreground && root.runFx && root.isFog) ? 5 : 0
        delegate: Image {
            id: mist
            source: Qt.resolvedUrl("../assets/mist-puff.png")
            property real ms: 560 + Math.random() * 420
            width: ms; height: ms * 0.6
            fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
            property real baseY: root.height * (0.45 + Math.random() * 0.45) - height / 2
            property real yDrift: 0
            y: baseY + yDrift
            property real baseOp: 0.05 + Math.random() * 0.06
            readonly property real edge: root.width * 0.2
            opacity: baseOp
                     * Math.max(0, Math.min(1, (x + width) / edge))
                     * Math.max(0, Math.min(1, (root.width - x) / edge))
            SequentialAnimation {
                running: mist.visible
                loops: Animation.Infinite
                ScriptAction { script: { mist.x = -mist.width; mist.baseY = root.height * (0.45 + Math.random() * 0.45) - mist.height / 2 } }
                NumberAnimation { target: mist; property: "x"; to: root.width
                                  duration: (50000 + Math.random() * 40000) / Math.max(0.5, 1 + root.wind / 30) }
            }
            SequentialAnimation on yDrift {
                running: mist.visible; loops: Animation.Infinite
                NumberAnimation { to: root.height * 0.04;  duration: 18000 + Math.random() * 8000; easing.type: Easing.InOutSine }
                NumberAnimation { to: -root.height * 0.04; duration: 18000 + Math.random() * 8000; easing.type: Easing.InOutSine }
            }
        }
    }

    // ── overcast — soft violet haze drifting high (background). Star-free wisps
    // (stars sliding inside the smoke read as a panning image); each fades in and
    // out at the screen edges, drifts vertically and breathes, and the layers run
    // at varied depth/speed so it reads as passing haze, not a flat sprite crossing ──
    Repeater {
        model: (!root.foreground && root.runFx && root.isCloudy) ? 5 : 0
        delegate: Image {
            id: wisp
            required property int index
            source: Config.assetUrl("switcher/cloud-soft-" + (1 + wisp.index % 2) + ".png")
            // near/far depth: far wisps are bigger, fainter, slower (parallax feel)
            property real depth: Math.random()            // 0 far … 1 near
            property real ws: 620 - 140 * depth + Math.random() * 260
            width: ws; height: ws * 0.5
            fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
            property real baseY: root.height * (0.02 + Math.random() * 0.5)
            property real yDrift: 0
            y: baseY + yDrift
            property real baseOp: 0.09 + 0.11 * depth + Math.random() * 0.04
            // fade in over the first ~20% of travel, out over the last ~20% — never a
            // hard edge-to-edge sprite. x is animated, so this re-evaluates each frame.
            readonly property real edge: root.width * 0.2
            opacity: baseOp
                     * Math.max(0, Math.min(1, (x + width) / edge))
                     * Math.max(0, Math.min(1, (root.width - x) / edge))
            transform: Scale { origin.x: wisp.width / 2; origin.y: wisp.height / 2; xScale: wisp.breath; yScale: wisp.breath }
            property real breath: 1
            // horizontal drift (far = slower)
            SequentialAnimation {
                running: wisp.visible
                loops: Animation.Infinite
                ScriptAction { script: { wisp.x = -wisp.width; wisp.baseY = root.height * (0.02 + Math.random() * 0.5) } }
                NumberAnimation { target: wisp; property: "x"; to: root.width
                                  duration: (150000 - 45000 * wisp.depth) / Math.max(0.5, 1 + root.wind / 40) }
            }
            // independent vertical sway + scale breathing so the path isn't a dead line
            SequentialAnimation on yDrift {
                running: wisp.visible; loops: Animation.Infinite
                NumberAnimation { to: root.height * 0.06;  duration: 20000 + Math.random() * 8000; easing.type: Easing.InOutSine }
                NumberAnimation { to: -root.height * 0.06; duration: 20000 + Math.random() * 8000; easing.type: Easing.InOutSine }
            }
            SequentialAnimation on breath {
                running: wisp.visible; loops: Animation.Infinite
                NumberAnimation { to: 1.08; duration: 13000 + Math.random() * 5000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 13000 + Math.random() * 5000; easing.type: Easing.InOutSine }
            }
        }
    }

    // ── clear daylight — warm gold corner glow + rising light motes ──
    Item {
        visible: root.runFx && root.isClearDay && !root.foreground
        anchors.fill: parent
        // soft layered sun glow bleeding in from the top-right corner
        Repeater {
            model: [ { d: 900, a: 0.05 }, { d: 560, a: 0.07 }, { d: 300, a: 0.09 } ]
            delegate: Rectangle {
                required property var modelData
                width: modelData.d; height: modelData.d; radius: modelData.d / 2
                x: root.width - width * 0.45; y: -height * 0.45
                color: Theme.tint(Theme.gold, modelData.a)
                SequentialAnimation on scale {
                    running: visible && root.runFx; loops: Animation.Infinite
                    NumberAnimation { to: 1.07; duration: 4200; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0;  duration: 4200; easing.type: Easing.InOutSine }
                }
            }
        }
    }
    Repeater {
        model: (root.foreground && root.runFx && root.isClearDay) ? 10 : 0
        delegate: Rectangle {
            id: mote
            property real msz: 2 + Math.random() * 2
            width: msz; height: msz; radius: msz / 2
            color: Theme.gold
            opacity: 0.12 + Math.random() * 0.16
            x: Math.random() * root.width; y: root.height + 10
            SequentialAnimation {
                running: mote.visible
                loops: Animation.Infinite
                PauseAnimation { duration: Math.random() * 6000 }
                ScriptAction { script: { mote.x = Math.random() * root.width; mote.y = root.height + 10 } }
                NumberAnimation { target: mote; property: "y"; to: -10
                                  duration: 16000 + Math.random() * 10000 }
            }
        }
    }
}
