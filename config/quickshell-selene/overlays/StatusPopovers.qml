import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import QtQuick

// Status popovers (§4.4) — Wi-Fi · Bluetooth · Audio. A single focusable surface
// (the Wi-Fi password input needs keyboard focus) that renders whichever popover
// PopoverManager.active names, anchored under its bar pip with a pointer tail.
PanelWindow {
    id: root
    // hold the window through the close choreography (visible bound to the manager
    // alone hard-popped the card off; its fade-out never displayed)
    readonly property bool wanted: PopoverManager.active !== ""
    property bool closing: false
    visible: wanted || closing
    color: "transparent"
    screen: PopoverManager.screen   // the monitor whose bar pip was clicked
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:popover"
    // ext-background-effect: frost exactly the rounded card (the click-away area stays sharp)
    BackgroundEffect.blurRegion: Region { item: root.cardOp > 0.02 ? cardRoot : null; radius: 12 }

    // open/toggle a popover without a bar pip (keybinds, scripts, tests) —
    // anchorX -1 = "no pip": the card centers itself and hides the pointer tail
    IpcHandler {
        target: "popover"
        function toggle(kind: string): void { PopoverManager.toggle(kind, -1, null) }
    }

    // return keyboard focus to the previously focused window when the popover closes
    // (OnDemand alone strands focus on the dying layer surface)
    HyprlandFocusGrab { windows: [root]; active: root.wanted; onCleared: PopoverManager.close() }

    // held through the close so the card keeps its size/content while retreating
    property string kind: ""
    readonly property int cardW: kind === "wifi" ? 320 : 280
    readonly property int cardH: kind === "wifi" ? 420 : (kind === "bt" ? 280 : 372)
    readonly property int cardX: PopoverManager.anchorX < 0 ? Math.round((width - cardW) / 2)
                               : Math.max(12, Math.min(width - cardW - 12, PopoverManager.anchorX - cardW / 2))
    // 22, not 8: the tail Image rises 20px above the card (glow margin included) and
    // the popover WINDOW starts right below the bar — at 8 the surface edge cut the glow
    readonly property int cardY: 22

    function accentFor(k) { return k === "wifi" ? Theme.crystal : (k === "bt" ? Theme.aurora : Theme.cyan) }
    readonly property color accent: accentFor(kind)

    // open / close / switch choreography — summon drop-in with overshoot, eclipse
    // retreat (sink + fade) on close; switching pips re-runs the open motion
    onWantedChanged: {
        if (wanted) {
            closeAnim.stop(); closing = false
            summon(PopoverManager.active)
            focusDelay.restart()
        } else {
            openAnim.stop(); closing = true
            closeAnim.restart()
        }
    }
    Connections {
        target: PopoverManager
        function onActiveChanged() {
            // switching between pips while open (wifi → audio …)
            if (PopoverManager.active !== "" && PopoverManager.active !== root.kind) root.summon(PopoverManager.active)
        }
    }
    function summon(k) {
        kind = k
        slide = 12; cardOp = 0
        openAnim.restart()
        pwInput.visible = false; pwTargetSsid = ""
        if (k === "wifi") syncWifi()
        if (k === "audio") clientNamesProc.running = true
    }

    // Spotify (and some GStreamer/Electron streams) put no application.name on the
    // stream node — only client.id. Quickshell's Pipewire API exposes no client
    // registry, so resolve owning-client names out-of-band into a small map keyed
    // by PipeWire client id. Refreshed on audio-popover open + when a stream appears.
    property var clientNames: ({})
    Process {
        id: clientNamesProc
        command: ["sh", "-c",
            "pw-dump 2>/dev/null | jq -c '[.[]|select(.type==\"PipeWire:Interface:Client\")|{id,n:(.info.props[\"application.name\"]//.info.props[\"application.process.binary\"])}]'"]
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: function(t){ clientNamesProc.buf += t } }
        onExited: {
            try {
                var arr = JSON.parse(clientNamesProc.buf), m = {}
                for (var i = 0; i < arr.length; i++) if (arr[i].n) m["" + arr[i].id] = arr[i].n
                root.clientNames = m
            } catch (e) {}
            clientNamesProc.buf = ""
        }
    }

    property real slide: 12
    property real cardOp: 0
    // per-row cascade clock — restarted on open AND whenever a list refills
    // (wifi scans land async, well after the card has settled)
    property real reveal: 1
    function bumpReveal() { if (!Motion.on) { reveal = 1; return } reveal = 0; revealAnim.restart() }
    NumberAnimation { id: revealAnim; target: root; property: "reveal"; from: 0; to: 1; duration: Motion.summonDur + Motion.beat * 6; easing.type: Easing.Linear }
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: root; property: "slide"; to: 0; duration: Motion.summonDur; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        NumberAnimation { target: root; property: "cardOp"; to: 1; duration: 170; easing.type: Easing.OutCubic }
        ScriptAction { script: { if (Motion.on) glintAnim.restart(); root.bumpReveal() } }
    }
    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "slide"; to: 10; duration: 180; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "cardOp"; to: 0; duration: 180; easing.type: Easing.InCubic }
        }
        ScriptAction { script: root.closing = false }
    }
    Timer { id: focusDelay; interval: 60; onTriggered: keySink.forceActiveFocus() }

    // close when a fullscreen modal (launcher/console/switcher) opens
    Connections {
        target: ModalState
        function onActiveChanged() { if (ModalState.active !== "") PopoverManager.close() }
    }

    MouseArea { anchors.fill: parent; enabled: root.wanted; onClicked: PopoverManager.close() }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) { if (e.key === Qt.Key_Escape) { PopoverManager.close(); e.accepted = true } }
    }

    // ── Wi-Fi list (Quickshell Networking via NetState: live, no nmcli) ──────────
    // NetState.wifiList is mirrored into a ListModel so the delegates keep their
    // model.* roles; the scanner runs only while this popover shows Wi-Fi.
    property string pwTargetSsid: ""
    ListModel { id: wifiModel }
    function syncWifi() {
        var rows = NetState.wifiList
        var grew = rows.length > wifiModel.count
        wifiModel.clear()
        for (var i = 0; i < rows.length; i++)
            wifiModel.append({ ssid: rows[i].ssid, inUse: rows[i].inUse, signal: rows[i].signal,
                               secured: rows[i].secured, known: rows[i].known })
        if (grew && root.wanted && root.kind === "wifi") root.bumpReveal()   // results landed — cascade them in
    }
    Connections { target: NetState; function onWifiListChanged() { root.syncWifi() } }
    readonly property bool scanning: root.wanted && root.kind === "wifi"
    onScanningChanged: NetState.scanRequests += scanning ? 1 : -1
    function connectOpen(ssid)        { NetState.connect(ssid) }
    function connectSecured(ssid, pw) { NetState.connectWithPassword(ssid, pw) }
    function disconnectWifi()         { NetState.disconnectWifi() }

    // keep per-app + sink audio nodes live
    PwObjectTracker {
        objects: {
            var out = []
            var ns = Pipewire.nodes ? Pipewire.nodes.values : []
            for (var i = 0; i < ns.length; i++) if (ns[i].audio) out.push(ns[i])
            return out
        }
    }

    // ════════════════════ the card ════════════════════
    Item {
        id: cardRoot
        visible: root.kind !== ""
        x: root.cardX
        y: root.cardY + root.slide
        width: root.cardW
        height: root.cardH
        opacity: root.cardOp
        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }   // swallow clicks

        // pointer tail — baked crystal wedge aimed at the anchoring pip
        // (asset is 48x26: 32x16 wedge + glow margin, so the apex flare isn't cut)
        // engraved set: a small wedge in the card's own glass, outlined by a gold engraved
        // line, a star at its tip
        Item {
            visible: Ornaments.engraved && PopoverManager.anchorX >= 0
            width: 20; height: 11
            x: Math.max(14, Math.min(cardRoot.width - 34, PopoverManager.anchorX - cardRoot.x - 10))
            y: -10
            z: 6
            Canvas {
                anchors.fill: parent
                property color fill: Theme.tint(Theme.midnight, 0.94)
                property color line: Ornaments.hi
                onFillChanged: requestPaint(); onLineChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    c.beginPath(); c.moveTo(0, height + 1); c.lineTo(width / 2, 0.5); c.lineTo(width, height + 1); c.closePath()
                    c.fillStyle = fill; c.fill()
                    c.beginPath(); c.moveTo(0.5, height); c.lineTo(width / 2, 0.8); c.lineTo(width - 0.5, height)
                    c.strokeStyle = line; c.lineWidth = 1; c.globalAlpha = 0.85; c.stroke()
                }
            }
            Glint { anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.top; size: 5; seed: 51 }
        }
        Image {
            width: 48; height: 26
            source: Config.assetUrl("ui/popover-tail.png")
            smooth: true
            visible: !Ornaments.engraved && PopoverManager.anchorX >= 0   // no pip to point at when opened via IPC
            x: Math.max(2, Math.min(cardRoot.width - 50, PopoverManager.anchorX - cardRoot.x - 24))
            y: -20
            z: 2
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Theme.tint(Theme.midnight, 0.94)
            border.color: Theme.panelBorder; border.width: 1
            z: 1
        }
        PanelFrame { anchors.fill: parent; z: 4 }   // ornate nine-patch frame

        // one-shot corner glint as the panel settles
        Text {
            id: cornerGlint
            text: "\u2726"
            color: "#ffffff"
            opacity: 0
            font.pixelSize: Theme.textMD
            x: cardRoot.width - 26; y: 9
            z: 6
        }
        ParallelAnimation {
            id: glintAnim
            SequentialAnimation {
                NumberAnimation { target: cornerGlint; property: "opacity"; to: 0.95; duration: 140; easing.type: Easing.OutCubic }
                NumberAnimation { target: cornerGlint; property: "opacity"; to: 0; duration: Motion.glintDur; easing.type: Easing.InCubic }
            }
            NumberAnimation { target: cornerGlint; property: "scale"; from: 0.5; to: 1.5; duration: Motion.glintDur + 140 }
        }

        // ── shared header ──────────────────────────────────────────────
        Item {
            id: header
            z: 3
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 50
            Text {
                // leftMargin 44: out of the top-left PanelFrame corner curl — its spiral tip
                // reaches further inward at title height than the bottom curls do
                anchors { left: parent.left; leftMargin: 44; verticalCenter: parent.verticalCenter }
                text: root.kind === "wifi" ? Config.t("status.title_wifi") : (root.kind === "bt" ? Config.t("status.title_bluetooth") : Config.t("status.title_audio"))
                color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: 15; font.weight: Theme.serifTitleWeight
            }
            // on/off toggle pip (hidden for audio, which has no master switch).
            // rightMargin 34: clears the PanelFrame corner filigree (48px nine-patch
            // corner drawn ABOVE content — 16 put the pip under the curl)
            Rectangle {
                visible: root.kind !== "audio"
                anchors { right: parent.right; rightMargin: 34; verticalCenter: parent.verticalCenter }
                width: 40; height: 22; radius: 11
                property bool on: root.kind === "wifi" ? LunarConsoleState.wifiEnabled : LunarConsoleState.btEnabled
                color: on ? root.accent : Qt.rgba(1,1,1,0.12)
                Behavior on color { ColorAnimation { duration: 160 } }
                Rectangle {
                    width: 16; height: 16; radius: 8; color: Theme.moonstone
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.on ? parent.width - 19 : 3
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.kind === "wifi" ? LunarConsoleState.toggleWifi() : LunarConsoleState.toggleBt()
                }
            }
            Rectangle { visible: !Ornaments.engraved; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.tint(Theme.gold, 0.22) }
            DecorDivider { visible: Ornaments.engraved; z: 5; anchors.verticalCenter: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 24 }
        }

        // ════════ Wi-Fi body ════════
        Item {
            visible: root.kind === "wifi"
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: wifiFooter.top }
            z: 3

            ListView {
                id: wifiList
                anchors.fill: parent; anchors.margins: 6
                clip: true; spacing: 2
                model: wifiModel
                interactive: contentHeight > height
                delegate: Rectangle {
                    width: wifiList.width; height: 44; radius: 8
                    color: model.inUse ? Theme.tint(Theme.gold, 0.07) : "transparent"
                    // cascade in from the left as the scan lands; lift on hover
                    Cascade { id: rowCas; index: model.index; progress: root.reveal; beat: 0.07 }
                    opacity: rowCas.p
                    transform: Translate { x: (1 - rowCas.p) * -10 }
                    scale: rowLift.lift
                    HoverLift { id: rowLift; tint: model.inUse ? Theme.gold : Theme.crystal; liftTo: 1.02; radius: 8 }
                    readonly property bool rowHovered: rowLift.hovered

                    Row {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        // signal bars — grow into place a beat behind the row itself
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Repeater {
                                model: 4
                                Rectangle {
                                    width: 5; radius: 1
                                    height: (4 + index * 3) * Math.max(0.25, Math.min(1, rowCas.p * 1.6 - index * 0.12))
                                    anchors.bottom: parent.bottom
                                    color: ((index + 1) * 25 <= model.signal + 12)
                                        ? (model.inUse ? Theme.gold : Theme.crystal)
                                        : Theme.tint(Theme.crystal, 0.25)
                                }
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                text: model.ssid
                                color: Theme.moonstone
                                font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                                font.weight: model.inUse ? Font.Bold : Font.Normal
                                width: 200; elide: Text.ElideRight
                            }
                            Text {
                                text: model.inUse ? Config.t("status.connected") : (model.secured ? Config.t("status.secured_network") : Config.t("status.open_network"))
                                color: model.inUse ? Theme.tint(Theme.gold, 0.78)
                                     : (model.secured ? Theme.textSecondary : Theme.cyan)
                                font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                            }
                        }
                    }
                    // lock glyph for protected networks
                    Text {
                        visible: model.secured && !model.inUse
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: "\ue897"    // lock
                        font.family: "Material Symbols Outlined"; font.pixelSize: 14
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: Theme.textSecondary
                    }
                    Text {
                        visible: model.inUse
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: Config.t("status.disconnect")
                        color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.disconnectWifi() }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (model.inUse) return
                            if (model.secured && !model.known) { root.pwTargetSsid = model.ssid; pwInput.visible = true; pwField.text = ""; pwField.forceActiveFocus() }
                            else root.connectOpen(model.ssid)
                        }
                    }
                }
                // empty state — "Recherche…" breathes while the scan runs
                Text {
                    id: wifiEmpty
                    anchors.centerIn: parent
                    visible: wifiModel.count === 0
                    text: !NetState.available ? Config.t("status.no_nmcli")
                        : LunarConsoleState.wifiEnabled ? Config.t("status.searching") : Config.t("status.wifi_disabled")
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12
                    SequentialAnimation on opacity {
                        running: wifiEmpty.visible && LunarConsoleState.wifiEnabled && NetState.available && Motion.on
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) wifiEmpty.opacity = 1
                        NumberAnimation { to: 0.35; duration: 800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0;  duration: 800; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
        // inline password input (slides up from the footer)
        Rectangle {
            id: pwInput
            visible: false
            opacity: visible ? 1 : 0
            Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 160 } }
            z: 4
            anchors { left: parent.left; right: parent.right; bottom: wifiFooter.top; margins: 8 }
            height: visible ? 40 : 0
            radius: 8; color: Theme.indigo; border.color: Theme.gold; border.width: 1
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Row {
                anchors.fill: parent; anchors.margins: 8; spacing: 8
                TextInput {
                    id: pwField
                    width: parent.width - 70; height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: 12
                    echoMode: TextInput.Password; clip: true
                    Text {
                        anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                        visible: pwField.text === ""
                        text: Config.t("status.password_placeholder"); color: Theme.textSecondary
                        font.family: Theme.fontSans; font.pixelSize: 12
                    }
                    Keys.onReturnPressed: { root.connectSecured(root.pwTargetSsid, pwField.text); pwInput.visible = false; keySink.forceActiveFocus() }
                    Keys.onEscapePressed: { pwInput.visible = false; keySink.forceActiveFocus() }   // hand focus back so the next Esc closes the popover
                }
                Rectangle {
                    width: 54; height: parent.height; radius: 6; color: Theme.tint(Theme.gold, 0.2); border.color: Theme.gold; border.width: 1
                    Text { anchors.centerIn: parent; text: Config.t("status.ok"); color: Theme.gold; font.family: Theme.fontSans; font.pixelSize: Theme.textSM; font.weight: Font.Bold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.connectSecured(root.pwTargetSsid, pwField.text); pwInput.visible = false } }
                }
            }
        }

        // ════════ Bluetooth body ════════
        Item {
            visible: root.kind === "bt"
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: btFooter.top }
            z: 3
            property var devs: LunarConsoleState.btAdapter && LunarConsoleState.btAdapter.devices ? LunarConsoleState.btAdapter.devices.values : []

            ListView {
                id: btList
                anchors.fill: parent; anchors.margins: 6
                clip: true; spacing: 2
                model: parent.devs
                interactive: contentHeight > height
                delegate: Rectangle {
                    width: btList.width; height: 46; radius: 8
                    color: modelData.connected ? Qt.rgba(0.498,0.863,0.690,0.18) : "transparent"
                    Cascade { id: btCas; index: index; progress: root.reveal; beat: 0.07 }
                    opacity: btCas.p
                    transform: Translate { x: (1 - btCas.p) * -10 }
                    scale: btLift.lift
                    HoverLift { id: btLift; tint: modelData.connected ? Theme.aurora : Theme.crystal; liftTo: 1.02; radius: 8 }
                    Row {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        Rectangle {
                            width: 16; height: 16; radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            color: modelData.connected ? Theme.aurora : Theme.tint(Theme.indigo, 1)
                            border.color: modelData.connected ? Theme.aurora : Theme.tint(Theme.crystal, 0.4); border.width: 1
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text {
                                text: modelData.name || modelData.address || Config.t("status.device_fallback")
                                color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                                font.weight: modelData.connected ? Font.Bold : Font.Normal
                                width: 180; elide: Text.ElideRight
                            }
                            Text {
                                text: {
                                    var s = modelData.pairing ? Config.t("status.pairing")
                                          : modelData.connected ? Config.t("status.connected")
                                          : ((modelData.paired || modelData.bonded) ? Config.t("status.paired") : Config.t("status.available"))
                                    if (modelData.batteryAvailable) s += " · " + Math.round(modelData.battery * 100) + "%"
                                    return s
                                }
                                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                            }
                        }
                    }
                    // primary full-row tap — state-aware: pair an unknown device,
                    // else toggle its connection. Drawn first so the forget button
                    // (later sibling, on top) consumes clicks in its own area.
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!modelData.paired && !modelData.bonded) modelData.pair()
                            else if (modelData.connected) modelData.disconnect()
                            else modelData.connect()
                        }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        // forget (unpair) — only for known devices; own MouseArea consumes the click
                        Rectangle {
                            width: 22; height: 22; radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            visible: modelData.paired || modelData.bonded
                            color: fgtHov.hovered ? Theme.tint(Theme.rose, 0.22) : "transparent"
                            border.color: Theme.tint(Theme.rose, 0.5); border.width: 1
                            Text { anchors.centerIn: parent; text: "✕"; color: Theme.rose; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
                            HoverHandler { id: fgtHov }
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -2; cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.forget()
                            }
                        }
                        // connection-state dot
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.connected ? "●" : "○"
                            color: modelData.connected ? Theme.aurora : Theme.textSecondary
                            font.pixelSize: Theme.textSM
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: btList.count === 0
                    text: LunarConsoleState.btEnabled ? Config.t("status.no_device") : Config.t("status.bluetooth_disabled")
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12
                }
            }
        }

        // ════════ Audio body ════════
        Item {
            visible: root.kind === "audio"
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
            z: 3

            // master row
            Column {
                id: masterRow
                anchors { top: parent.top; left: parent.left; right: parent.right }
                spacing: 6
                Row {
                    width: parent.width; spacing: 8
                    Text {
                        text: LunarConsoleState.muted ? "\ue04f" : "\ue050"   // volume_off (crossed) / volume_up
                        font.family: "Material Symbols Outlined"; font.pixelSize: 18
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: LunarConsoleState.muted ? Theme.rose : Theme.cyan
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: LunarConsoleState.toggleMute() }
                    }
                    Item {
                        id: masterTrack
                        width: parent.width - 8 - 18 - 44; height: 18
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1,1,1,0.12) }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * Math.min(1, LunarConsoleState.volume); height: 4; radius: 2; color: Theme.cyan }
                        Rectangle {
                            width: 10; height: 10; radius: 5; color: Theme.cyan; border.color: Theme.moonstone; border.width: 1
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - 10, parent.width * LunarConsoleState.volume - 5))
                        }
                        MouseArea {
                            anchors.fill: parent
                            function apply(mx){ LunarConsoleState.setVolume(Math.max(0, Math.min(1, mx / masterTrack.width))) }
                            onPressed: function(e){ apply(e.x) }
                            onPositionChanged: function(e){ if (pressed) apply(e.x) }
                            onWheel: function(ev){ LunarConsoleState.setVolume(LunarConsoleState.volume + (ev.angleDelta.y > 0 ? 0.04 : -0.04)) }
                        }
                    }
                    Text {
                        width: 44; horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(LunarConsoleState.volume * 100) + "%"
                        color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: 12
                    }
                }
                // sink name + switcher (tap → pick the default output device)
                Text {
                    anchors.right: parent.right
                    text: (LunarConsoleState.sink ? (LunarConsoleState.sink.description || LunarConsoleState.sink.nickname || LunarConsoleState.sink.name) : "—") + "  ⌄"
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    elide: Text.ElideRight; width: parent.width; horizontalAlignment: Text.AlignRight
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sinkMenu.open = !sinkMenu.open }
                }
            }

            // ── mic (input) row — mirror of the output row ──
            Column {
                id: micRow
                anchors { top: masterRow.bottom; topMargin: 12; left: parent.left; right: parent.right }
                spacing: 6
                Row {
                    width: parent.width; spacing: 8
                    Text {
                        text: LunarConsoleState.micMuted ? "\ue02b" : "\ue029"   // mic_off / mic
                        font.family: "Material Symbols Outlined"; font.pixelSize: 18
                        font.variableAxes: ({ "FILL": 0, "wght": 400, "GRAD": 0, "opsz": 20 })
                        color: LunarConsoleState.micMuted ? Theme.rose : Theme.magenta
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: LunarConsoleState.toggleMic() }
                    }
                    Item {
                        id: micTrack
                        width: parent.width - 8 - 18 - 44; height: 18
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1,1,1,0.12) }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * Math.min(1, LunarConsoleState.micLevel); height: 4; radius: 2; color: Theme.magenta }
                        Rectangle {
                            width: 10; height: 10; radius: 5; color: Theme.magenta; border.color: Theme.moonstone; border.width: 1
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - 10, parent.width * LunarConsoleState.micLevel - 5))
                        }
                        MouseArea {
                            anchors.fill: parent
                            function apply(mx){ LunarConsoleState.setMic(Math.max(0, Math.min(1, mx / micTrack.width))) }
                            onPressed: function(e){ apply(e.x) }
                            onPositionChanged: function(e){ if (pressed) apply(e.x) }
                            onWheel: function(ev){ LunarConsoleState.setMic(LunarConsoleState.micLevel + (ev.angleDelta.y > 0 ? 0.04 : -0.04)) }
                        }
                    }
                    Text {
                        width: 44; horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(LunarConsoleState.micLevel * 100) + "%"
                        color: Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: 12
                    }
                }
                // source name + switcher (tap → pick the default input device)
                Text {
                    anchors.right: parent.right
                    text: (LunarConsoleState.source ? (LunarConsoleState.source.description || LunarConsoleState.source.nickname || LunarConsoleState.source.name) : "—") + "  ⌄"
                    color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS
                    elide: Text.ElideRight; width: parent.width; horizontalAlignment: Text.AlignRight
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sourceMenu.open = !sourceMenu.open }
                }
            }
            Rectangle {
                id: audioDiv
                anchors { top: micRow.bottom; topMargin: 10; left: parent.left; right: parent.right }
                height: 1; color: Theme.tint(Theme.gold, 0.22)
            }

            // per-app streams
            ListView {
                anchors { top: audioDiv.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
                clip: true; spacing: 6
                interactive: contentHeight > height
                // a stream appeared/left while open → refresh owning-client name map
                onCountChanged: if (root.kind === "audio") clientNamesProc.running = true
                model: {
                    var out = []
                    var ns = Pipewire.nodes ? Pipewire.nodes.values : []
                    for (var i = 0; i < ns.length; i++) {
                        var n = ns[i]
                        // ALL audio streams: playback apps (Spotify, browsers…) carry
                        // isSink=true in Quickshell's semantics, so filtering on
                        // !isSink hid exactly the apps users want to mix
                        if (!(n.isStream && n.audio)) continue
                        // drop wallpaper-engine renderers — they open a PipeWire stream
                        // even when launched --silent (one per output → clutter, and any
                        // duplicate multiplies the rows). Decorative, not user-mixable.
                        var pn = n.properties || ({})
                        var an = ("" + (pn["application.name"] || n.name || "")).toLowerCase()
                        if (an.indexOf("wallpaperengine") !== -1 || an.indexOf("linux-wallpaper") !== -1) continue
                        out.push(n)
                    }
                    return out
                }
                delegate: Row {
                    id: srow
                    width: parent ? parent.width : 0; height: 26; spacing: 8
                    readonly property bool mut: modelData.audio ? modelData.audio.muted : false
                    Cascade { id: sCas; index: index; progress: root.reveal; beat: 0.05 }
                    opacity: sCas.p
                    transform: Translate { x: (1 - sCas.p) * -8 }
                    // app icon — click to mute/unmute this stream
                    Item {
                        width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                        Image {
                            id: appIco
                            anchors.fill: parent
                            source: {
                                var p = modelData.properties || ({})
                                var n = p["application.icon-name"]
                                     || ((p["application.name"] || root.clientNames["" + p["client.id"]] || "") + "").toLowerCase()
                                return n ? Config.iconUrl(n) : ""
                            }
                            fillMode: Image.PreserveAspectFit; smooth: true; asynchronous: true
                            visible: status === Image.Ready
                            opacity: srow.mut ? 0.35 : 1
                        }
                        Rectangle {
                            visible: appIco.status !== Image.Ready
                            anchors.centerIn: parent; width: 10; height: 10; radius: 5
                            color: Qt.rgba(0.498, 0.863, 0.690, srow.mut ? 0.15 : 0.5)
                        }
                        Rectangle { visible: srow.mut; anchors.centerIn: parent; width: 20; height: 1.6; rotation: -45; color: Theme.rose }
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                            onClicked: if (modelData.audio) modelData.audio.muted = !modelData.audio.muted
                        }
                    }
                    Text {
                        width: 80; anchors.verticalCenter: parent.verticalCenter
                        // node application.name → owning-client name (Spotify et al. only set it
                        // on the client, not the node) → node/media name → fallback
                        text: {
                            var p = modelData.properties || ({})
                            return p["application.name"]
                                 || root.clientNames["" + p["client.id"]]
                                 || modelData.name || modelData.description || Config.t("status.app_fallback")
                        }
                        color: srow.mut ? Qt.rgba(0.75, 0.82, 1, 0.45) : Theme.starlight
                        font.family: Theme.fontSans; font.pixelSize: Theme.textXS; elide: Text.ElideRight
                    }
                    Item {
                        id: appTrack
                        width: parent.width - 18 - 80 - 8 - 8 - 8 - 36; height: 20
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1,1,1,0.12) }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * Math.min(1, modelData.audio ? modelData.audio.volume : 0); height: 4; radius: 2
                            color: srow.mut ? Qt.rgba(0.62, 0.69, 0.85, 0.4) : Theme.aurora
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: parent.width * Math.min(1, modelData.audio ? modelData.audio.volume : 0) - 4.5
                            width: 9; height: 9; radius: 4.5
                            color: srow.mut ? Qt.darker(Theme.starlight, 1.25) : Theme.moonstone
                            border.color: Theme.aurora; border.width: 1
                        }
                        MouseArea {
                            anchors.fill: parent
                            function apply(mx){ if (modelData.audio) modelData.audio.volume = Math.max(0, Math.min(1, mx / appTrack.width)) }
                            onPressed: function(e){ apply(e.x) }
                            onPositionChanged: function(e){ if (pressed) apply(e.x) }
                            onWheel: function(ev){ if (modelData.audio) modelData.audio.volume = Math.max(0, Math.min(1, modelData.audio.volume + (ev.angleDelta.y > 0 ? 0.04 : -0.04))) }
                        }
                    }
                    Text {
                        width: 36; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                        text: srow.mut ? Config.t("status.muted_short") : Math.round((modelData.audio ? modelData.audio.volume : 0) * 100) + "%"
                        color: srow.mut ? Theme.rose : Theme.moonstone; font.family: Theme.fontMono; font.pixelSize: Theme.textXS
                    }
                }
            }

            // sink switcher submenu
            Rectangle {
                id: sinkMenu
                property bool open: false
                visible: opacity > 0.01
                opacity: open ? 1 : 0
                scale: open ? 1 : 0.94
                transformOrigin: Item.Top
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 150 } }
                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                z: 10
                anchors { top: masterRow.bottom; topMargin: 4; right: parent.right }
                width: 200; height: sinkCol.implicitHeight + 8
                radius: 8; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                Column {
                    id: sinkCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                    Repeater {
                        model: {
                            var out = []
                            var ns = Pipewire.nodes ? Pipewire.nodes.values : []
                            // !isStream: app playback streams are isSink too in Quickshell's
                            // semantics — without it every window with sound shows up as a device
                            for (var i = 0; i < ns.length; i++) if (ns[i].isSink && ns[i].audio && !ns[i].isStream) out.push(ns[i])
                            return out
                        }
                        Rectangle {
                            width: parent.width; height: 28; radius: 6
                            property bool cur: LunarConsoleState.sink === modelData
                            color: cur ? Theme.tint(Theme.gold, 0.15) : "transparent"
                            scale: sLift.lift
                            HoverLift { id: sLift; tint: Theme.crystal; liftTo: 1.03; radius: 6 }
                            Text {
                                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                text: modelData.description || modelData.nickname || modelData.name
                                color: cur ? Theme.gold : Theme.starlight
                                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; width: parent.width - 16; elide: Text.ElideRight
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Pipewire.preferredDefaultAudioSink = modelData; sinkMenu.open = false } }
                        }
                    }
                }
            }

            // source switcher submenu (input devices)
            Rectangle {
                id: sourceMenu
                property bool open: false
                visible: opacity > 0.01
                opacity: open ? 1 : 0
                scale: open ? 1 : 0.94
                transformOrigin: Item.Top
                Behavior on opacity { enabled: Motion.on; NumberAnimation { duration: 150 } }
                Behavior on scale   { enabled: Motion.on; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                z: 10
                anchors { top: micRow.bottom; topMargin: 4; right: parent.right }
                width: 200; height: sourceCol.implicitHeight + 8
                radius: 8; color: Theme.indigo; border.color: Theme.panelBorder; border.width: 1
                Column {
                    id: sourceCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                    Repeater {
                        model: {
                            var out = []
                            var ns = Pipewire.nodes ? Pipewire.nodes.values : []
                            for (var i = 0; i < ns.length; i++) if (!ns[i].isSink && ns[i].audio && !ns[i].isStream) out.push(ns[i])
                            return out
                        }
                        Rectangle {
                            width: parent.width; height: 28; radius: 6
                            property bool cur: LunarConsoleState.source === modelData
                            color: cur ? Theme.tint(Theme.gold, 0.15) : "transparent"
                            scale: srcLift.lift
                            HoverLift { id: srcLift; tint: Theme.crystal; liftTo: 1.03; radius: 6 }
                            Text {
                                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                text: modelData.description || modelData.nickname || modelData.name
                                color: cur ? Theme.gold : Theme.starlight
                                font.family: Theme.fontSans; font.pixelSize: Theme.textXS; width: parent.width - 16; elide: Text.ElideRight
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Pipewire.preferredDefaultAudioSource = modelData; sourceMenu.open = false } }
                        }
                    }
                }
            }
        }

        // ── footers ──
        // Wi-Fi footer
        Item {
            id: wifiFooter
            visible: root.kind === "wifi"
            z: 3
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: 44
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.tint(Theme.gold, 0.22) }
            // 36-px side margins: the bottom corner filigree curls reach ~34px in from
            // each corner and are drawn above the content
            Text {
                anchors { left: parent.left; leftMargin: 36; verticalCenter: parent.verticalCenter }
                text: Config.t("status.rescan")
                color: Theme.crystal; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.syncWifi() }   // the scanner is already live while open
            }
            Text {
                anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
                text: Config.t("status.settings")
                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { PopoverManager.close(); Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call console toggle 2>/dev/null || true"]) } }
            }
        }
        // Bluetooth footer
        Item {
            id: btFooter
            visible: root.kind === "bt"
            z: 3
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: 44
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.tint(Theme.gold, 0.22) }
            Text {
                id: btScanLabel
                anchors { left: parent.left; leftMargin: 36; verticalCenter: parent.verticalCenter }
                property bool scanning: LunarConsoleState.btAdapter ? LunarConsoleState.btAdapter.discovering : false
                text: scanning ? Config.t("status.searching") : Config.t("status.pair_device")
                color: Theme.aurora; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                // breathes while discovery is actually running
                SequentialAnimation on opacity {
                    running: btScanLabel.scanning && Motion.on
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) btScanLabel.opacity = 1
                    NumberAnimation { to: 0.4; duration: 800; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 800; easing.type: Easing.InOutSine }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: if (LunarConsoleState.btAdapter) LunarConsoleState.btAdapter.discovering = !LunarConsoleState.btAdapter.discovering
                }
            }
            Text {
                anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
                text: Config.t("status.settings")
                color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textSM
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { PopoverManager.close(); Quickshell.execDetached(["sh","-c","timeout 3 qs ipc -c selene call console toggle 2>/dev/null || true"]) } }
            }
        }
    }
}

