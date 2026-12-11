import "."
import ".."   // shell-root module — resolves HoverHalo / EclipseFlash from any subdir
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

PanelWindow {
    id: bar
    // Do NOT re-declare 'screen' here — that would shadow PanelWindow's native screen
    // property and the C++ layer surface would never receive the monitor assignment.
    // shell.qml sets 'Bar { screen: modelData }' which writes to PanelWindow.screen directly.
    color: "transparent"
    anchors { top: true; left: true; right: true }
    // Moon centre sits ON the gold hairline (y = barHeight = 30).
    // Moon top = barHeight - 23 = 7 px (inside bar, no clipping).
    // Moon bottom = barHeight + 23 = 53 px.
    // Halo bottom ≈ barHeight + 28 = 58 (up to ~68 under a strong music pulse),
    // sparkle bottom ≈ barHeight + 31 = 61, glint-ring peak radius ≈ 28.5 (≤ the 30 px
    // above the centre — the top edge is the SCREEN edge and cannot be extended).
    // +40 gives 70 px total so the animated rings clear the bottom surface edge.
    // exclusiveZone stays at barHeight so windows are only pushed down by the visual strip.
    implicitHeight: Theme.barHeight + 40
    exclusiveZone: Theme.barHeight
    WlrLayershell.namespace: "selene:bar"
    // Input only on the strip + the moon. Without a mask the transparent 40 px below the strip
    // swallowed clicks on the top ~20 px of every window under it (menu bars, tabs, CSD buttons)
    // — windows start at barHeight + gaps_out = 50, the surface ends at 70.
    mask: Region { Region { item: barStrip } Region { item: moonWidget } }

    // Status popovers are now a separate focusable surface (overlays/StatusPopovers.qml)
    // driven by the PopoverManager singleton; pips below call PopoverManager.toggle().
    function pipX(item) { return item.mapToItem(null, item.width / 2, 0).x }

    // ── bar awakening — staggered left→right fade-in on shell start / unlock dawn;
    // the moon pendant descends into its seat. Re-runs when LockScreen bumps ModalState.dawn.
    property real wake: 0
    NumberAnimation { id: wakeAnim; target: bar; property: "wake"; from: 0; to: 1; duration: Math.round(900 / Math.max(0.25, Config.animSpeed)); easing.type: Easing.OutCubic }
    Component.onCompleted: { if (Config.animations) wakeAnim.restart(); else wake = 1 }
    Connections { target: ModalState; function onDawnChanged() { if (Config.animations) wakeAnim.restart() } }
    function wakeP(k) { var t = Math.max(0, Math.min(1, (wake - k * 0.18) / 0.55)); return 1 - Math.pow(1 - t, 3) }

    // …and the sleep counterpart — the clusters dim right→left under the
    // screensaver's 900ms fade-in (wake runs backwards through the same curve)
    NumberAnimation { id: sleepAnim; target: bar; property: "wake"; to: 0; duration: 700; easing.type: Easing.InCubic }
    Connections {
        target: IdleState
        function onActiveChanged() {
            if (!Config.animations) { bar.wake = IdleState.active ? 0 : 1; return }
            if (IdleState.active) { wakeAnim.stop(); sleepAnim.restart() }
            else { sleepAnim.stop(); wakeAnim.restart() }
        }
    }
    // the moon glints starlight when the active workspace changes — same
    // language as the hour chime (gold = notification, starlight = travel)
    Connections {
        target: Workspaces
        function onActiveChanged() { if (Motion.on && !Effects.gamesActive && !IdleState.active) moonWidget.glint(Theme.starlight) }
    }

    // shared hover tooltip — one idiom for every pip (below the strip, fades in)
    component PipTip: Rectangle {
        property string tip: ""
        property bool on: false
        visible: opacity > 0.01
        opacity: on ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 140 } }
        anchors.top: parent.bottom; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
        width: pipTipText.implicitWidth + 16; height: 22; radius: 6
        color: Theme.tint(Theme.midnight, 0.96); border.color: Theme.panelBorder; border.width: 1
        z: 100
        Text { id: pipTipText; anchors.centerIn: parent; text: parent.tip; color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
    }


    // ── live data ───────────────────────────────────────────────────────
    property string clock: ""
    readonly property bool wifiConnected: NetState.wifiConnected   // live (Quickshell Networking)
    readonly property bool ethConnected: NetState.ethConnected
    // native Pipewire bindings (LunarConsoleState tracks the default sink) —
    // instant mute/volume refresh, unlike the old 5s wpctl poll
    readonly property int  volumePct: Math.round(LunarConsoleState.volume * 100)
    readonly property bool volumeMuted: LunarConsoleState.muted
    property string kbLayout: "BE"
    property string tempText: "--°"
    property int    wxCode: -1      // WMO weather code (-1 = unknown)
    property bool   wxIsDay: true   // Open-Meteo is_day → day/night glyph
    property real   wxWind: 0       // wind speed (km/h)
    property real   wxFeels: 0      // apparent temperature
    // day/night-aware condition glyph — same vocabulary as WeatherData.decode(), moon at night
    function wxGlyph(c, day) {
        if (c < 0) return ""
        if (c <= 1)                return day ? "☀" : "☾"     // clear / mostly clear
        if (c === 2)               return day ? "⛅" : "☁"     // partly cloudy
        if (c === 3)               return "☁"
        if (c === 45 || c === 48)  return "▒"                  // fog
        if (c >= 51 && c <= 67)    return "☂"                  // drizzle / rain
        if (c >= 71 && c <= 77)    return "❄"                  // snow
        if (c >= 80 && c <= 82)    return "☂"                  // showers
        if (c >= 85 && c <= 86)    return "❄"                  // snow showers
        if (c >= 95)               return "⚡"                  // thunderstorm
        return "☁"
    }

    // clock — every second (also chimes the moon pendant on the hour)
    property int _lastHour: -1
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            var now = new Date()
            var f = Config.barClock24 ? "HH:mm" : "h:mm"
            if (Config.barClockSeconds) f += ":ss"
            if (!Config.barClock24) f += " AP"
            bar.clock = Qt.formatDateTime(now, f)
            var h = now.getHours()
            if (bar._lastHour >= 0 && h !== bar._lastHour && Motion.on && !Effects.gamesActive)
                moonWidget.glint(Theme.starlight)
            bar._lastHour = h
        }
    }

    // the moon glints gold when a new notification arrives
    property int _lastUnread: 0
    Connections {
        target: JournalState
        function onUnreadChanged() {
            if (JournalState.unread > bar._lastUnread && Motion.on && !Effects.gamesActive)
                moonWidget.glint(Theme.gold)
            bar._lastUnread = JournalState.unread
        }
    }

    // keyboard layout: refreshed on Hyprland's activelayout event (one per device — coalesced)
    // and when keyboard-layout.sh writes $XDG_RUNTIME_DIR/selene-keyboard (Japanese on/off has
    // no Hyprland event); the slow tick is only a safety net (needs jq for the hyprctl parse)
    Timer {
        interval: 60000; running: Config.has("jq"); repeat: true; triggeredOnStart: true
        onTriggered: kbProc.running = true
    }
    Timer { id: kbRefresh; interval: 120; onTriggered: kbProc.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "activelayout") kbRefresh.restart() }
    }
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/selene-keyboard"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); kbRefresh.restart() }
    }

    // weather — every 15 min (gated: no curl → no fetch, readout stays "--")
    Timer {
        interval: 900000; running: Config.barWeather && Config.has("curl"); repeat: true; triggeredOnStart: true
        onTriggered: weatherProc.running = true
    }
    // retry sooner if a fetch failed (e.g. Open-Meteo 502 / transient network) so the bar
    // recovers within a minute instead of waiting out the 15-min cycle on "--"
    Timer { id: weatherRetry; interval: 60000; repeat: false; onTriggered: weatherProc.running = true }

    // keyboard layout: hypr/scripts/keyboard-layout.sh --current gives a code (be, us…, or ja
    // when fcitx5's Mozc is on); without the script, the main keyboard's xkb keymap name.
    Process {
        id: kbProc
        command: ["sh", "-c",
            "s=\"$HOME/.config/hypr/scripts/keyboard-layout.sh\"; [ -x \"$s\" ] && exec \"$s\" --current; "
          + "hyprctl devices -j | jq -r '[.keyboards[] | select(.main)][0].active_keymap // empty'"]
        stdout: SplitParser {
            onRead: function(line) {
                line = line.trim()
                if (!line) return
                if      (line === "ja")             bar.kbLayout = "あ"
                else if (/^[a-z]{2,3}$/.test(line)) bar.kbLayout = line.toUpperCase()
                else if (/belgi/i.test(line))       bar.kbLayout = "BE"
                else if (/french/i.test(line))      bar.kbLayout = "FR"
                else if (/german/i.test(line))      bar.kbLayout = "DE"
                else if (/dutch/i.test(line))       bar.kbLayout = "NL"
                else if (/english|^us$/i.test(line))bar.kbLayout = "US"
                else                                 bar.kbLayout = line.slice(0, 2).toUpperCase()
            }
        }
    }

    // temperature — Open-Meteo, location + unit from Config (Météore chapter of Selene Control)
    Process {
        id: weatherProc
        property bool gotReading: false
        command: ["sh", "-c",
            "curl -sf 'https://api.open-meteo.com/v1/forecast?latitude=" + Config.weatherLat
              + "&longitude=" + Config.weatherLon
              + "&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m&temperature_unit=" + Config.weatherUnit
              + "' | jq -r '\"\\(.current.temperature_2m)|\\(.current.weather_code)|\\(.current.is_day)|\\(.current.wind_speed_10m)|\\(.current.apparent_temperature)\"'"]
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.split("|")
                var t = parseFloat(p[0])
                if (!isNaN(t)) {
                    bar.tempText = Math.round(t) + "°" + (Config.weatherUnit === "fahrenheit" ? "F" : "C")
                    bar.wxCode  = parseInt(p[1]); bar.wxIsDay = (p[2] === "1")
                    bar.wxWind  = Math.round(parseFloat(p[3])); bar.wxFeels = Math.round(parseFloat(p[4]))
                    weatherProc.gotReading = true
                }
            }
        }
        // if nothing parsed (API down / offline), keep the last value and retry in 60s
        onExited: { if (!weatherProc.gotReading) weatherRetry.restart(); weatherProc.gotReading = false }
    }
    // re-fetch when the location or unit changes
    Connections {
        target: Config
        function onWeatherLatChanged()  { weatherProc.running = true }
        function onWeatherLonChanged()  { weatherProc.running = true }
        function onWeatherUnitChanged() { weatherProc.running = true }
    }

    // ── strip — now just a layout anchor + the gold hairline. The frosted tint comes from
    // the separate BarBackdrop surface (selene:barbg) behind this transparent content
    // surface; this strip stays transparent so the frosted glass shows through.
    Rectangle {
        id: barStrip
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.barHeight
        color: "transparent"
        clip: false
        // gold hairline — brightest beneath the moon pendant, fading toward the
        // strip ends (the lit-horizon-under-the-book treatment)
        Engraved {     // engraved set: a fine rule with a tick scale (every 12 px, long every 48)
            visible: Ornaments.engraved
            anchors.bottom: parent.bottom; width: parent.width; height: 8
            piece: "bar-rule"; mode: "three"; border: 0; tile: "repeat"   // whole 48 px tiles: ticks stay on pixel columns
            opacity: 0.9
        }
        Rectangle {
            visible: !Ornaments.engraved
            anchors.bottom: parent.bottom; width: parent.width; height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0;  color: Theme.tint(Theme.gold, 0.12) }
                GradientStop { position: 0.32; color: Theme.tint(Theme.gold, 0.35) }
                GradientStop { position: 0.5;  color: Theme.tint(Theme.gold, 0.9) }
                GradientStop { position: 0.68; color: Theme.tint(Theme.gold, 0.35) }
                GradientStop { position: 1.0;  color: Theme.tint(Theme.gold, 0.12) }
            }
        }

        // ── angled end borders — diagonal gold caps closing the strip at each end,
        // with a fainter echo line (same language as the pedestal arcs)
        component EndCap: Shape {
            property bool flip: false
            width: 46; height: Theme.barHeight
            anchors.verticalCenter: parent.verticalCenter
            antialiasing: true; preferredRendererType: Shape.CurveRenderer
            transform: Scale { xScale: flip ? -1 : 1; origin.x: 23 }
            opacity: bar.wakeP(flip ? 2 : 0)
            ShapePath {
                strokeColor: Theme.tint(Theme.gold, 0.6); strokeWidth: 1
                fillColor: "transparent"; capStyle: ShapePath.RoundCap
                startX: 44; startY: Theme.barHeight - 1
                PathLine { x: 16; y: 1 }
            }
            ShapePath {
                strokeColor: Theme.tint(Theme.gold, 0.32); strokeWidth: 1
                fillColor: "transparent"; capStyle: ShapePath.RoundCap
                startX: 34; startY: Theme.barHeight - 1
                PathLine { x: 6; y: 1 }
            }
        }
        EndCap { anchors.left: parent.left }
        EndCap { anchors.right: parent.right; flip: true }
    }

    // ── LEFT cluster: wifi · volume · kb chip ───────────────────────────
    // Anchor to barStrip (not parent) so the cluster stays in the 30 px visual strip
    // even though the PanelWindow surface is now taller to accommodate the moon pendant.
    Row {
        id: leftCluster
        anchors.left:           parent.left
        anchors.leftMargin:     54   // clear of the angled end cap
        anchors.verticalCenter: barStrip.verticalCenter
        spacing: 12
        opacity: bar.wakeP(0)
        transform: Translate { y: -5 * (1 - bar.wakeP(0)) }

        // ── workspace indicator (this monitor only — workspaces are pinned per screen),
        // seated in a deliberate gold-trimmed capsule ──
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: wsRow.implicitWidth + 14; height: 22; radius: 11
            // engraved set: the moons sit in their own wells — no capsule
            color: Ornaments.engraved ? "transparent" : Theme.tint(Theme.gold, 0.06)
            border.color: Theme.tint(Theme.gold, 0.28); border.width: Ornaments.engraved ? 0 : 1
            // wheel over the capsule cycles workspaces on this monitor
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.NoButton; z: -1
                onWheel: function(w) {
                    var mon = bar.screen ? bar.screen.name : ""
                    var list = Workspaces.listFor(mon)
                    if (!list.length) return
                    var act = Workspaces.active[mon] || -1
                    var i = 0
                    for (var k = 0; k < list.length; k++) if (list[k].id === act) { i = k; break }
                    i = (i + (w.angleDelta.y > 0 ? -1 : 1) + list.length) % list.length
                    Workspaces.go(list[i].id)
                }
            }
        // constellation motif — the dots become "stars": a faint polyline weaves
        // between them with tiny nodes alternating above/below the centreline.
        // Engraved set: the moons ARE the stars — the line runs well edge to well
        // edge and kinks through a four-point star between each pair (star chart).
        Canvas {
            id: wsConstel
            anchors.fill: parent
            property var dep: [wsRow.implicitWidth, Workspaces.active[bar.screen ? bar.screen.name : ""] || -1,
                               Ornaments.engraved, Ornaments.hi, Ornaments.pale]
            onDepChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                var pts = []
                for (var i = 0; i < wsRow.children.length; i++) {
                    var c = wsRow.children[i]
                    if (!c || c.width < 2) continue
                    pts.push({ x: wsRow.x + c.x + c.width / 2, y: height / 2 + (pts.length % 2 ? -5.5 : 5.5) })
                }
                if (pts.length < 2) return
                if (Ornaments.engraved) {
                    var wellR = 12.5, cy = height / 2
                    function star(x, y, r, a) {
                        ctx.fillStyle = Theme.tint(Ornaments.pale, a)
                        ctx.beginPath()
                        ctx.moveTo(x, y - r); ctx.lineTo(x + r * 0.28, y - r * 0.28); ctx.lineTo(x + r, y)
                        ctx.lineTo(x + r * 0.28, y + r * 0.28); ctx.lineTo(x, y + r); ctx.lineTo(x - r * 0.28, y + r * 0.28)
                        ctx.lineTo(x - r, y); ctx.lineTo(x - r * 0.28, y - r * 0.28); ctx.closePath(); ctx.fill()
                    }
                    ctx.lineWidth = 1
                    for (var s = 0; s + 1 < pts.length; s++) {
                        var x0 = pts[s].x + wellR, x1 = pts[s + 1].x - wellR
                        if (x1 - x0 < 4) continue
                        var mx = (x0 + x1) / 2, my = cy + (s % 2 ? 3 : -3)
                        ctx.strokeStyle = Theme.tint(Ornaments.hi, 0.42)
                        ctx.beginPath(); ctx.moveTo(x0, cy + 0.5); ctx.lineTo(mx, my + 0.5); ctx.lineTo(x1, cy + 0.5); ctx.stroke()
                        star(mx, my + 0.5, 2.6, 0.85)
                    }
                    return
                }
                ctx.strokeStyle = Theme.tint(Theme.gold, 0.16); ctx.lineWidth = 1
                ctx.beginPath(); ctx.moveTo(pts[0].x, pts[0].y)
                for (var j = 1; j < pts.length; j++) ctx.lineTo(pts[j].x, pts[j].y)
                ctx.stroke()
                ctx.fillStyle = Theme.tint(Theme.gold, 0.30)
                for (var k = 0; k < pts.length; k++) { ctx.beginPath(); ctx.arc(pts[k].x, pts[k].y, 0.8, 0, 2 * Math.PI); ctx.fill() }
            }
            Component.onCompleted: requestPaint()
        }
        Row {
            id: wsRow
            anchors.centerIn: parent
            spacing: Ornaments.engraved ? 14 : 4
            Repeater {
                model: Workspaces.byMon[bar.screen ? bar.screen.name : ""] || []
                Rectangle {
                    property bool act: modelData.id === (Workspaces.active[bar.screen ? bar.screen.name : ""] || -1)
                    width: Ornaments.engraved ? 24 : (act ? 22 : 16); height: Ornaments.engraved ? 24 : 16; radius: height / 2
                    color: (act && !Ornaments.engraved) ? Theme.tint(Theme.gold, 0.22) : "transparent"
                    border.color: act ? Theme.gold : Qt.rgba(0.75,0.82,1,0.22); border.width: Ornaments.engraved ? 0 : 1
                    // engraved set: the workspace is a moon in an engraved well — full when
                    // current, a first quarter when it holds windows, new when empty
                    MoonMark {
                        visible: Ornaments.engraved
                        anchors.centerIn: parent
                        size: 18; well: true
                        phase: Ornaments.wsPhase(parent.act, modelData.windows)
                        opacity: parent.act ? 1 : (modelData.windows > 0 ? 0.9 : 0.6)
                    }
                    Glint { visible: Ornaments.engraved && parent.act; x: parent.width - width / 2 - 3; y: -height / 2 + 4; size: 5; seed: 21 }
                    Behavior on width { SpringAnimation { spring: 3.2; damping: 0.28; epsilon: 0.25 } }
                    // fill/rim glow in alongside the ripple instead of snapping lit
                    Behavior on color        { enabled: Motion.on; ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on border.color { enabled: Motion.on; ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    // gold ripple when this dot becomes the active workspace
                    onActChanged: if (act && Motion.on) dotRipple.restart()
                    // soft breathing glow under the active workspace — a bit of constant
                    // life on the bar's most-watched element (behind the dot fill)
                    GlowBloom { anchors.centerIn: parent; active: parent.act && Motion.on; tint: Theme.gold; pad: 5; z: -1 }
                    Rectangle {
                        id: dotGlintRing
                        anchors.centerIn: parent; width: parent.width; height: parent.height; radius: height / 2
                        color: "transparent"; border.color: Theme.gold; border.width: 1
                        opacity: 0
                    }
                    ParallelAnimation {
                        id: dotRipple
                        NumberAnimation { target: dotGlintRing; property: "scale";   from: 1;    to: 2.2; duration: 420; easing.type: Easing.OutCubic }
                        NumberAnimation { target: dotGlintRing; property: "opacity"; from: 0.85; to: 0;   duration: 420 }
                    }
                    Text {
                        anchors.centerIn: parent
                        // engraved: the numeral surfaces on hover only, over the moon
                        visible: !Ornaments.engraved || dotHov.hovered
                        style: Ornaments.engraved ? Text.Outline : Text.Normal; styleColor: Theme.void_
                        text: modelData.name
                        color: act ? Theme.gold : (modelData.windows > 0 ? Theme.starlight : Theme.textSecondary)
                        font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: act ? Font.Bold : Font.Normal
                    }
                    HoverHandler { id: dotHov }
                    HoverHalo { hovered: dotHov.hovered; pressed: dotMa.pressed; tint: act ? Theme.gold : Theme.starlight; pad: 4; strength: 0.26 }
                    MouseArea { id: dotMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Workspaces.go(modelData.id) }
                }
            }
        }
        }
        // diamond separator (replaces the plain hairline tick)
        Text { text: "✦"; color: Theme.tint(Theme.gold, 0.55); font.pixelSize: 9; anchors.verticalCenter: parent.verticalCenter }

        Text {
            // wifi — Material Symbols Outlined: wifi U+E63E, wifi_off U+E648
            text: bar.wifiConnected ? "\ue63e" : "\ue648"
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: bar.wifiConnected ? Theme.crystalGlow : Qt.rgba(1, 1, 1, 0.30)
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 300 } }
            HoverHandler { id: wifiHov }
            HoverHalo { hovered: wifiHov.hovered; pressed: wifiMa.pressed; tint: Theme.crystal; pad: 6 }
            MouseArea {
                id: wifiMa
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(e) {
                    if (e.button === Qt.RightButton) Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call console toggle 2>/dev/null || true"])
                    else PopoverManager.toggle("wifi", bar.pipX(parent), bar.screen)
                }
            }
        }

        Text {
            // ethernet — Material Symbols Outlined: lan U+E875 (connected) / etherent off (dim when down)
            visible: Config.barEthernet
            text: String.fromCharCode(0xe875)
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: bar.ethConnected ? Theme.crystalGlow : Qt.rgba(1, 1, 1, 0.22)
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 300 } }
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            id: volIcon
            // volume — Material Symbols Outlined codepoints: volume_up E050,
            // volume_down E04D, volume_mute (waveless) E04E, volume_off (crossed) E04F.
            // The old map had E04D/E04F swapped: mid volume showed the crossed
            // "muted" speaker, and muted showed a normal speaker in red.
            text: bar.volumeMuted ? "\ue04f"
                : bar.volumePct > 60 ? "\ue050"
                : bar.volumePct > 20 ? "\ue04d"
                :                      "\ue04e"
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: bar.volumeMuted ? Theme.rose : Theme.crystalGlow
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 200 } }
            // brief dip as the glyph crosses a threshold (text swap can't crossfade)
            onTextChanged: if (Motion.on) volGlyphDip.restart()
            SequentialAnimation { id: volGlyphDip
                NumberAnimation { target: volIcon; property: "opacity"; to: 0.35; duration: 60 }
                NumberAnimation { target: volIcon; property: "opacity"; to: 1; duration: 140; easing.type: Easing.OutCubic }
            }
            // hover → quick slider flyout (click still opens the full audio popover)
            HoverHandler { id: volHov; onHoveredChanged: hovered ? FlyoutManager.open("vol", bar.pipX(parent), bar.screen) : FlyoutManager.requestClose() }
            HoverHalo { hovered: volHov.hovered; tint: Theme.crystal; pad: 6 }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(e) {
                    if (e.button === Qt.RightButton) Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call console toggle 2>/dev/null || true"])
                    else PopoverManager.toggle("audio", bar.pipX(parent), bar.screen)
                }
                onWheel: function(w) { LunarConsoleState.setVolume(LunarConsoleState.volume + (w.angleDelta.y > 0 ? 0.04 : -0.04)) }
            }
        }

        // microphone — hover → mic slider, click → mute (mic E029 / mic_off E02B)
        Text {
            id: micIcon
            text: LunarConsoleState.micMuted ? "\ue02b" : "\ue029"
            font.family: "Material Symbols Outlined"; font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: LunarConsoleState.micMuted ? Theme.rose : Theme.crystalGlow
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 200 } }
            onTextChanged: if (Motion.on) micGlyphDip.restart()
            SequentialAnimation { id: micGlyphDip
                NumberAnimation { target: micIcon; property: "opacity"; to: 0.35; duration: 60 }
                NumberAnimation { target: micIcon; property: "opacity"; to: 1; duration: 140; easing.type: Easing.OutCubic }
            }
            anchors.verticalCenter: parent.verticalCenter
            HoverHandler { id: micHov; onHoveredChanged: hovered ? FlyoutManager.open("mic", bar.pipX(parent), bar.screen) : FlyoutManager.requestClose() }
            HoverHalo { hovered: micHov.hovered; tint: Theme.magenta; pad: 6 }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: LunarConsoleState.toggleMic()
                onWheel: function(w) { LunarConsoleState.setMic(LunarConsoleState.micLevel + (w.angleDelta.y > 0 ? 0.04 : -0.04)) }
            }
        }

        // brightness — hover → brightness slider (ddcutil) (brightness_high E1AC)
        Text {
            text: "\ue1ac"
            font.family: "Material Symbols Outlined"; font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: Theme.crystalGlow
            anchors.verticalCenter: parent.verticalCenter
            HoverHandler { id: briHov; onHoveredChanged: hovered ? FlyoutManager.open("bright", bar.pipX(parent), bar.screen) : FlyoutManager.requestClose() }
            HoverHalo { hovered: briHov.hovered; tint: Theme.gold; pad: 6 }
            // wheel adjusts directly — no need to wait for the flyout
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.NoButton
                onWheel: function(w) { LunarConsoleState.setBrightness(LunarConsoleState.brightness + (w.angleDelta.y > 0 ? 4 : -4)) }
            }
        }

        Rectangle {
            height: 16; width: kbLabel.implicitWidth + 10; radius: 3
            color:  Ornaments.engraved ? "transparent" : Theme.tint(Theme.gold, 0.12)
            border.color: Theme.gold; border.width: Ornaments.engraved ? 0 : 1
            anchors.verticalCenter: parent.verticalCenter
            HoverHandler { id: kbHov }
            HoverHalo { hovered: kbHov.hovered; pressed: kbMa.pressed; tint: Theme.gold; pad: 4 }
            // keyboard isn't a §4.4 popover; clicking the chip cycles the xkb layout.
            MouseArea {
                id: kbMa
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["sh", "-c",
                    "s=\"$HOME/.config/hypr/scripts/keyboard-layout.sh\"; [ -x \"$s\" ] && exec \"$s\"; "
                  + "hyprctl switchxkblayout all next"])
            }
            PipTip { tip: Config.t("bar.tipKb"); on: kbHov.hovered }
            Text {
                id: kbLabel
                anchors.centerIn: parent
                text: bar.kbLayout
                color: Theme.gold
                font.family: Theme.fontMono; font.pixelSize: Theme.textXS; font.weight: Font.Medium
                onTextChanged: if (Motion.on) kbDip.restart()
                SequentialAnimation { id: kbDip
                    NumberAnimation { target: kbLabel; property: "opacity"; to: 0.3; duration: 70 }
                    NumberAnimation { target: kbLabel; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                }
            }
        }

        // ── system tray (background / minimized-to-tray apps, e.g. Vesktop) ──
        // left-click = activate (restore the window); right-click = secondary action;
        // hover = tooltip with the item's title.
        Row {
            id: trayRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            visible: Config.barTray
            // left-click: if the app already has a window somewhere, jump to it (focus by
            // address switches to its workspace/monitor). SNI activate() alone lets the app
            // decide, which often raises nothing visible. No matching window → activate().
            property var pendingSni: null
            function jumpOrActivate(sni) { pendingSni = sni; trayClients.buf = ""; trayClients.running = true }
            Process {
                id: trayClients
                command: ["hyprctl", "-j", "clients"]
                property string buf: ""
                stdout: SplitParser { splitMarker: ""; onRead: function(t){ trayClients.buf += t } }
                onExited: function() {
                    var sni = trayRow.pendingSni
                    trayRow.pendingSni = null
                    if (!sni) return
                    // token matching — raw SNI ids rarely contain the window class verbatim
                    // (WhatsApp: id "whatsapp-desktop-linux1" vs class
                    // "io.github.mimbrero.WhatsAppDesktop"), so compare alnum tokens instead
                    var toks = [], squashedKeys = []
                    // generic words that appear in many SNI ids/titles and would false-match
                    var stop = ["desktop","linux","status","icon","tray","item","application","client"]
                    var fields = [sni.id, sni.title, sni.tooltipTitle]
                    for (var f = 0; f < fields.length; f++) {
                        if (!fields[f]) continue
                        var low = ("" + fields[f]).toLowerCase()
                        squashedKeys.push(low.replace(/[^a-z0-9]/g, ""))
                        var parts = low.split(/[^a-z0-9]+/)
                        for (var p = 0; p < parts.length; p++)
                            if (parts[p].length >= 4 && stop.indexOf(parts[p]) < 0 && toks.indexOf(parts[p]) < 0)
                                toks.push(parts[p])
                    }
                    var best = null
                    try {
                        var cs = JSON.parse(trayClients.buf)
                        for (var i = 0; i < cs.length && !(best && best.workspace.id > 0); i++) {
                            var c = cs[i]
                            if (!c.mapped || !c.workspace) continue
                            var hay = ((c.class || "") + " " + (c.initialClass || "") + " " + (c.title || "")).toLowerCase()
                            var squashedHay = hay.replace(/[^a-z0-9]/g, "")
                            var squashedCls = (c.class || c.initialClass || "").toLowerCase().replace(/[^a-z0-9]/g, "")
                            var hit = false
                            for (var k = 0; k < toks.length && !hit; k++)
                                if (squashedHay.indexOf(toks[k]) >= 0) hit = true
                            if (!hit && squashedCls.length >= 4)
                                for (var q = 0; q < squashedKeys.length && !hit; q++)
                                    if (squashedKeys[q].indexOf(squashedCls) >= 0) hit = true
                            if (hit && (!best || (best.workspace.id <= 0 && c.workspace.id > 0))) best = c
                        }
                    } catch(e) {}
                    trayClients.buf = ""
                    if (best) Quickshell.execDetached(["hyprctl", "dispatch",
                                                       "hl.dsp.focus({window=\"address:" + best.address + "\"})"])
                    else sni.activate()
                }
            }
            Repeater {
                model: SystemTray.items
                delegate: Item {
                    id: trayItem
                    width: 18; height: 18
                    // Quickshell's image://icon provider doesn't fall back to hicolor here, so many
                    // tray icons (xembedsniproxy apps etc.) render as a magenta placeholder. Resolve
                    // the icon NAME to a real file via IconResolver (GTK theme lookup) and load that.
                    // SNI items with a custom IconThemePath ("…?path=<dir>") load directly from it.
                    Image {
                        id: trayImg
                        anchors.fill: parent
                        source: {
                            var raw = "" + modelData.icon
                            var i = raw.indexOf("?path=")
                            if (i >= 0) {
                                var nm = raw.substring(0, i); nm = nm.substring(nm.lastIndexOf("/") + 1)
                                return "file://" + raw.substring(i + 6) + "/" + nm
                            }
                            if (raw.indexOf("image://icon/") === 0)
                                return Config.iconUrl(raw.substring(13).split("?")[0])
                            return raw   // a pixmap URL from a native SNI app — use as-is
                        }
                        fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
                        opacity: th.hovered ? 1 : 0.85
                        visible: status === Image.Ready
                    }
                    // last-resort fallback when the icon truly can't resolve — the app's initial
                    Text {
                        anchors.centerIn: parent
                        visible: trayImg.status !== Image.Ready
                        text: (modelData.tooltipTitle || modelData.title || modelData.id || "?").charAt(0).toUpperCase()
                        color: th.hovered ? Theme.moonstone : Theme.crystalGlow
                        font.family: Theme.fontSans; font.pixelSize: 12; font.weight: Font.Bold
                        opacity: th.hovered ? 1 : 0.85
                    }
                    HoverHandler { id: th }
                    HoverHalo { hovered: th.hovered; tint: Theme.starlight; pad: 5; strength: 0.28 }
                    function openMenu() {
                        if (modelData.hasMenu) TrayMenuState.openAt(modelData.menu, bar.pipX(trayItem), bar.screen)
                        else modelData.secondaryActivate()
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(e) {
                            // right-click → the app's own context menu (Ouvrir / Fermer / Quitter …)
                            if (e.button === Qt.RightButton) { trayItem.openMenu(); return }
                            // left-click → jump to the app's window if it has one, else activate
                            trayRow.jumpOrActivate(modelData)
                        }
                    }
                    // hover tooltip (below the strip, in the bar's lower zone)
                    Rectangle {
                        visible: th.hovered
                        anchors.top: parent.bottom; anchors.topMargin: 6; anchors.horizontalCenter: parent.horizontalCenter
                        width: ttText.implicitWidth + 16; height: 22; radius: 6
                        color: Theme.tint(Theme.midnight, 0.96); border.color: Theme.panelBorder; border.width: 1
                        z: 100
                        Text {
                            id: ttText; anchors.centerIn: parent
                            text: modelData.tooltipTitle || modelData.title || modelData.id || Config.t("bar.trayFallback")
                            color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                        }
                    }
                }
            }
        }

        // ── net pill — live ↓/↑ rate, IP on hover, click opens the Astrolabe ──
        Rectangle {
            visible: Config.barNet
            height: 16; width: netLabel.implicitWidth + 12; radius: 3
            color: Ornaments.engraved ? "transparent" : Theme.tint(Theme.crystal, 0.10)
            border.color: Theme.tint(Theme.crystal, 0.45); border.width: Ornaments.engraved ? 0 : 1
            anchors.verticalCenter: parent.verticalCenter
            function fmtRate(kbs) { return kbs < 1024 ? Math.round(kbs) + "k" : (kbs / 1024).toFixed(1) + "M" }
            HoverHandler { id: netHov }
            HoverHalo { hovered: netHov.hovered; tint: Theme.crystal; pad: 4 }
            Text {
                id: netLabel
                anchors.centerIn: parent
                text: "↓" + parent.fmtRate(SystemTelemetry.barRx) + " ↑" + parent.fmtRate(SystemTelemetry.barTx)
                color: Theme.crystalGlow
                font.family: Theme.fontMono; font.pixelSize: Theme.textXS
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", "astrolabe", "toggle"])
            }
            // IP tooltip (below the strip, tray-tooltip style)
            Rectangle {
                visible: netHov.hovered
                anchors.top: parent.bottom; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter
                width: ipText.implicitWidth + 16; height: 22; radius: 6
                color: Theme.tint(Theme.midnight, 0.96); border.color: Theme.panelBorder; border.width: 1
                z: 100
                Text {
                    id: ipText; anchors.centerIn: parent
                    text: Config.t("bar.netIp") + (SystemTelemetry.ipv4 || Config.t("bar.netNoIp"))
                    color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textSM
                }
            }
        }

        // ── SeleneSync pill — live RGB effect state; collapses while the app is away ──
        SyncWidget {}
    }

    // ── CENTER cluster — time · moon pendant · temp, anchored to bar center ─
    Item {
        id: centerCluster
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top:              parent.top
        width:  clockLabel.implicitWidth + 14 + 46 + 14 + tempLabel.implicitWidth
        height: Theme.barHeight
        clip:   false  // moon overflows below; must not clip
        z: 10   // above left/right clusters so the protruding moon glow overlaps cleanly
        opacity: bar.wakeP(1)

        // breathing glow halo behind the clock & temperature — a blurred coloured copy of the
        // label that pulses opacity (InOutSine, like the moon halo). Gated by Config.animations
        // (reduced motion → soft static glow) and Effects.gamesActive (off behind fullscreen games).
        component BreathGlow: Text {
            property Item target
            property color glowColor: Theme.crystalGlow
            anchors.centerIn: target
            visible: !!target && target.visible && !Effects.gamesActive
            text:  target ? target.text : ""
            font:  target ? target.font : font
            color: glowColor
            opacity: 0.28
            z: -1   // behind the crisp label
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 22 }
            SequentialAnimation on opacity {
                running: Config.animations && !Effects.gamesActive
                loops: Animation.Infinite
                NumberAnimation { to: 0.55; duration: Math.round(2000 / Math.max(0.25, Config.animSpeed)); easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.16; duration: Math.round(2000 / Math.max(0.25, Config.animSpeed)); easing.type: Easing.InOutSine }
            }
        }
        // frosted pill behind the clock & temperature — a consistent dark backdrop so the cream/cyan
        // text stays readable on bright wallpapers too. Sits over the already-blurred bar backdrop
        // (selene:barbg), so it reads as frosted glass; on dark wallpapers it blends into the strip.
        component TextPill: Rectangle {
            property Item target
            anchors.centerIn: target
            visible: !!target && target.visible
            implicitWidth:  (target ? target.implicitWidth  : 0) + 22
            implicitHeight: (target ? target.implicitHeight : 0) + 12
            radius: height / 2
            color: Qt.rgba(0.05, 0.06, 0.13, 0.45)
            z: -2   // behind the breath glow (-1) and the crisp label (0)
            // feather the edges → a soft dark cushion/halo rather than a defined box
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 12 }
        }
        TextPill { target: clockLabel }
        BreathGlow { target: clockLabel }
        // (the weather cluster carries its own TextPill/BreathGlow for tempLabel, below)

        Text {
            id: clockLabel
            anchors.verticalCenter: moonWidget.verticalCenter
            anchors.right:          moonWidget.left
            anchors.rightMargin:    14
            text:  bar.clock
            color: Theme.ivory
            font.family:   Theme.fontMono
            font.pixelSize: Theme.textMD
            font.weight:   Font.DemiBold
            font.features: { "tnum": 1 }
            // subtle lift on hover → signals the clock is now clickable (see clockClick below)
            transformOrigin: Item.Center
            scale: clockClick.containsMouse ? 1.06 : 1.0
            Behavior on scale { enabled: Motion.on; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            // gentle dip as the minute flips — reads as part of the clock's breath
            onTextChanged: if (Motion.on) clockDip.restart()
            SequentialAnimation { id: clockDip
                NumberAnimation { target: clockLabel; property: "opacity"; to: 0.55; duration: 110 }
                NumberAnimation { target: clockLabel; property: "opacity"; to: 1; duration: 320; easing.type: Easing.OutCubic }
            }
        }

        // ── pedestal arcs — two gold compass sweeps cradling the pendant, baked
        // with the jewelry glow treatment + tip flares (build-ui-assets.py)
        Image {
            anchors.horizontalCenter: moonWidget.horizontalCenter
            y: 0
            width: 320; height: 72
            z: 40
            visible: !Ornaments.engraved
            source: visible ? Config.assetUrl("ui/bar-pedestal.png") : ""
            sourceSize: Qt.size(640, 144)
            smooth: true; asynchronous: true
            opacity: 0.85 * bar.wakeP(1)
        }
        // tiny gold stars riding the outer arc ends
        Text { text: "✦"; color: Theme.tint(Theme.gold, 0.8); font.pixelSize: 8
               anchors.verticalCenter: moonWidget.verticalCenter
               anchors.right: clockLabel.left; anchors.rightMargin: 10 }
        Text { text: "✦"; color: Theme.tint(Theme.gold, 0.8); font.pixelSize: 8
               anchors.verticalCenter: moonWidget.verticalCenter
               anchors.left: weatherCluster.right; anchors.leftMargin: 10 }

        // engraved set: graduated scales flank the clock on the bar's rule (densest beside the
        // moon, fading outward) and the pendant sits in a ticked dial — a strip of instrument
        Engraved {
            visible: Ornaments.engraved
            anchors.right: clockLabel.left; anchors.rightMargin: 16
            y: Theme.barHeight - 14
            width: 220; height: 14
            piece: "clock-scale"
            opacity: bar.wakeP(1)
        }
        Engraved {
            visible: Ornaments.engraved
            anchors.left: weatherCluster.right; anchors.leftMargin: 16
            y: Theme.barHeight - 14
            width: 220; height: 14
            piece: "clock-scale"
            transform: Scale { xScale: -1; origin.x: 110 }
            opacity: bar.wakeP(1)
        }

        // moon cradle — subtle decor ring hugging the pendant (clears the clock/temp
        // labels, which start 37px from the moon centre; radius here is 31)
        Image {
            readonly property string url: Ornaments.engraved ? "" : Config.decorUrl("moon-cradle")
            anchors.centerIn: moonWidget
            width: 62; height: 62
            source: url; visible: url !== ""
            asynchronous: true; smooth: true; mipmap: true
            opacity: 0.55
            z: 50
            RotationAnimation on rotation {
                running: visible && Motion.on && !Effects.gamesActive
                loops: Animation.Infinite; from: 360; to: 0; duration: 240000
            }
        }

        Engraved {
            visible: Ornaments.engraved
            anchors.centerIn: moonWidget
            width: 60; height: 60
            piece: "dial-60"
            z: 90
            opacity: bar.wakeP(1)
        }
        Glint { visible: Ornaments.engraved; anchors.horizontalCenter: moonWidget.horizontalCenter; anchors.horizontalCenterOffset: 19; anchors.verticalCenter: moonWidget.verticalCenter; anchors.verticalCenterOffset: -20; size: 8; seed: 41; z: 101 }

        MoonWidget {
            id: moonWidget
            size: 46
            glow: !Effects.gamesActive       // stop the breathing halo behind fullscreen games
            sparkle: !Effects.gamesActive
            // pulse with the music (persistent low-rate cava; 0 when barPulse off / no audio / games)
            pulse: (Config.barPulse && !Effects.gamesActive) ? LunarConsoleState.barAvgAmp : 0
            anchors.horizontalCenter: parent.horizontalCenter
            // Centre on the gold hairline: top = barHeight - 23 = 7 px (inside bar, not clipped),
            // centre = barHeight = 30 px (the hairline), bottom = barHeight + 23 = 53 px.
            // On awakening the moon descends from above into its seat.
            y: Theme.barHeight - 23 - 14 * (1 - bar.wakeP(1))
            z: 100
        }

        // weather cluster — day/night condition glyph + temperature, hover shows feels/wind,
        // click opens Météore. Plain Item (not a layout) so the pill/glow/halo can anchor to tempLabel.
        Item {
            id: weatherCluster
            visible: Config.barWeather
            anchors.verticalCenter: moonWidget.verticalCenter
            anchors.left:           moonWidget.right
            anchors.leftMargin:     14
            width: (wxGlyphText.visible ? wxGlyphText.width + 5 : 0) + tempLabel.width
            height: tempLabel.implicitHeight
            // day/night condition glyph (no font family → emoji/symbol fallback, like Météore)
            Text {
                id: wxGlyphText
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                text: bar.wxGlyph(bar.wxCode, bar.wxIsDay); visible: text !== ""
                color: tempClick.containsMouse ? Theme.moonstone : Theme.crystalGlow
                Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } }
                font.pixelSize: Theme.textMD
            }
            Text {
                id: tempLabel
                anchors.left: wxGlyphText.right; anchors.leftMargin: wxGlyphText.visible ? 5 : 0
                anchors.verticalCenter: parent.verticalCenter
                text:  bar.tempText
                color: tempClick.containsMouse ? Theme.moonstone : Theme.crystalGlow
                Behavior on color { enabled: Motion.on; ColorAnimation { duration: 140 } }
                font.family:   Theme.fontMono
                font.pixelSize: Theme.textMD
                font.weight:   Font.DemiBold
                onTextChanged: if (Motion.on) tempDip.restart()
                SequentialAnimation { id: tempDip
                    NumberAnimation { target: tempLabel; property: "opacity"; to: 0.45; duration: 90 }
                    NumberAnimation { target: tempLabel; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                }
            }
            TextPill   { target: tempLabel }   // frosted readability cushion (sibling of tempLabel)
            BreathGlow { target: tempLabel }   // cyan breathing glow
            HoverHalo { hovered: tempClick.containsMouse; pressed: tempClick.pressed; tint: Theme.crystal; pad: 6; strength: 0.24 }
            // hover → feels-like / wind; click → open Météore (the weather disc surface)
            PipTip { tip: Config.t("bar.weatherTip").replace("%1", bar.wxFeels).replace("%2", bar.wxWind)
                     on: tempClick.containsMouse && bar.wxCode >= 0 }
            MouseArea {
                id: tempClick
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["timeout","3","qs","ipc","-c","selene","call","meteore","toggle"])
            }
        }

        // Moon click → open LunarConsole
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            // execDetached, not Hyprland.dispatch("exec ..") — Lua-Hyprland parses
            // dispatch("exec ..") as Lua and throws; launch the IPC call directly.
            onClicked: Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", "console", "toggle"])
        }

        // Clock click → Calendar (left) / Console (right). Declared last so it stacks above the
        // cluster-wide moon MouseArea for the clock's bounds only; the moon/weather keep their actions.
        MouseArea {
            id: clockClick
            anchors.fill: clockLabel; anchors.margins: -4
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(e) {
                var t = e.button === Qt.RightButton ? "console" : "calendar"
                Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", t, "toggle"])
            }
            PipTip { tip: Config.t("bar.clockTip"); on: clockClick.containsMouse }
        }
    }

    // ── sleep-timer indicator — left of the moon while a minuterie is armed; click cancels ──
    Item {
        // fade out when the timer expires/cancels instead of vanishing
        visible: opacity > 0.01
        opacity: SleepTimerState.armed ? 1 : 0
        Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 260; easing.type: Easing.InCubic } }
        anchors { right: centerCluster.left; rightMargin: 18; verticalCenter: barStrip.verticalCenter }
        width: stRow.implicitWidth; height: 18
        Row {
            id: stRow
            spacing: 5
            anchors.verticalCenter: parent.verticalCenter
            OrbitStat {
                value: SleepTimerState.frac
                arc: SleepTimerState.action === "poweroff" ? Theme.rose : Theme.crystal
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: Math.ceil(SleepTimerState.remaining / 60) + "m"
                color: SleepTimerState.action === "poweroff" ? Theme.rose : Theme.crystalGlow
                font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        HoverHandler { id: stHov }
        HoverHalo { hovered: stHov.hovered; tint: Theme.rose; pad: 4 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SleepTimerState.cancel() }
        Rectangle {
            visible: stHov.hovered
            anchors.top: parent.bottom; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
            width: stTip.implicitWidth + 16; height: 22; radius: 6
            color: Theme.tint(Theme.midnight, 0.96); border.color: Theme.panelBorder; border.width: 1
            z: 100
            Text { id: stTip; anchors.centerIn: parent; text: Config.t("bar.sleepCancelHint"); color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM }
        }
    }

    // ── media comet — right of the moon pendant; collapses to 0 width when idle ──
    MediaComet {
        anchors.left:           centerCluster.right
        anchors.leftMargin:     24
        anchors.verticalCenter: barStrip.verticalCenter
        active:     LunarConsoleState.mediaActive
        playing:    LunarConsoleState.mediaPlaying
        title:      LunarConsoleState.mediaTitle
        artist:     LunarConsoleState.mediaArtist
        progress:   LunarConsoleState.mediaProgress
        albumColor: Theme.cyan
        onCometClicked: Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", "console", "toggle"])
    }

    // ── RIGHT cluster: bell · bluetooth · power ─────────────────────────
    Row {
        anchors.right:           parent.right
        anchors.rightMargin:     54   // clear of the angled end cap
        anchors.verticalCenter:  barStrip.verticalCenter
        spacing: 12
        opacity: bar.wakeP(2)
        transform: Translate { y: -5 * (1 - bar.wakeP(2)) }

        Text {
            id: sharePip
            // screen-share active — Material Symbols Outlined U+E0E2 (screen_share).
            // Shown only while a cast is live (Effects.screencasting); clicking opens the
            // workspace/window switcher so the user can reach the shared surface — Hyprland's
            // screencast event carries no window address, so we can't focus it directly.
            visible: Effects.screencasting
            text: ""
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 1, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: Theme.rose
            // gentle breathing pulse while sharing (quiet in games / reduced motion)
            SequentialAnimation on opacity {
                running: sharePip.visible && Motion.on && !Effects.gamesActive
                loops: Animation.Infinite
                NumberAnimation { to: 0.4; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutSine }
            }
            HoverHandler { id: shareHov }
            HoverHalo { hovered: shareHov.hovered; tint: Theme.rose; pad: 6 }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", "overview", "toggle"])
            }
            PipTip { tip: Config.t("bar.tipShare"); on: shareHov.hovered }
        }

        Text {
            id: nightPip
            // night-light quick-toggle — Material Symbols Outlined dark_mode (U+E51C).
            // Only shown when gammastep is present; FILL/gold when warm, click flips manual↔off.
            visible: LunarConsoleState.nightAvailable
            text: ""
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": LunarConsoleState.nightOn ? 1 : 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: LunarConsoleState.nightOn ? Theme.gold : Theme.ivory
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 260 } }
            HoverHandler { id: nightHov }
            HoverHalo { hovered: nightHov.hovered; tint: Theme.gold; pad: 6 }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: LunarConsoleState.toggleNight()
            }
            PipTip { tip: Config.t("bar.tipNight"); on: nightHov.hovered }
        }

        Text {
            id: bellPip
            // notifications — Material Symbols Outlined U+E7F4
            text: "\ue7f4"
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: JournalState.unread > 0 ? Theme.gold : Theme.ivory
            Behavior on color { enabled: Motion.on; ColorAnimation { duration: 260 } }
            HoverHandler { id: bellHov }
            HoverHalo { hovered: bellHov.hovered; tint: Theme.gold; pad: 6 }
            Rectangle {
                // scale/fade in-out instead of popping (visible gates rendering at rest)
                property bool on: JournalState.unread > 0
                visible: opacity > 0.01
                opacity: on ? 1 : 0
                scale: on ? 1 : 0.4
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 180 } }
                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                width: 6; height: 6; radius: 3; color: Theme.rose
                anchors { top: parent.top; right: parent.right; topMargin: -1; rightMargin: -1 }
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: JournalState.toggle()
            }
            PipTip { tip: Config.t("bar.tipBell"); on: bellHov.hovered }
        }

        Text {
            id: btPip
            // bluetooth — Material Symbols Outlined U+E1A7
            text: "\ue1a7"
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: Theme.crystalGlow
            HoverHandler { id: btHov }
            HoverHalo { hovered: btHov.hovered; tint: Theme.crystal; pad: 6 }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(e) {
                    if (e.button === Qt.RightButton) Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call console toggle 2>/dev/null || true"])
                    else PopoverManager.toggle("bt", bar.pipX(btPip), bar.screen)
                }
            }
            PipTip { tip: Config.t("bar.tipBt"); on: btHov.hovered }
        }

        Text {
            // power_settings_new — Material Symbols Outlined U+E8AC
            text: "\ue8ac"
            font.family: "Material Symbols Outlined"
            font.pixelSize: 16
            font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 24 })
            color: Theme.rose
            HoverHandler { id: pwrHov }
            HoverHalo { hovered: pwrHov.hovered; tint: Theme.rose; pad: 6 }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["timeout", "3", "qs", "ipc", "-c", "selene", "call", "power", "toggle"])
            }
            PipTip { tip: Config.t("bar.tipPower"); on: pwrHov.hovered }
        }
    }

}
