import "."
import ".."   // shell-root module: NetState, Laptop, AudioState
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import QtQuick

// StatusPopovers - the small windows below the bar: Wi-Fi, Bluetooth, sound, battery and the lists behind the other icons. One window for
// all of them: PopoverManager says which one is wanted, its moon stands over the icon. From one icon to a near one it glides there, takes
// the new size, and changes its words on the way; far away, or on the other screen, it opens anew.
PanelWindow {
    id: root
    readonly property bool wanted: PopoverManager.active !== ""
    visible: card.there
    color: "transparent"
    screen: spot
    // its screen is gone, and the window with it: no farewell, the next one begins anew
    Connections {
        target: Quickshell
        function onScreensChanged() { if (!root.wanted || !root.spot || Quickshell.screens.indexOf(root.spot) >= 0) return; card.atOnce = true; PopoverManager.close(); card.atOnce = false }
    }
    anchors { top: true; left: true; right: true; bottom: true }
    exclusiveZone: 0
    mask: Region { item: root.wanted ? around : null }      // on its way out it is no longer in the way of a click
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "selene:popover"
    BackgroundEffect.blurRegion: Region { item: !card.painted && card.p > 0.02 ? card : null; radius: Theme.radiusCard }

    // for keys, scripts and tests: no icon, so it stands in the middle
    IpcHandler {
        target: "popover"
        function toggle(kind: string): string {
            var k = ({ bluetooth: "bt", sound: "audio", drives: "drive" })[kind] || kind; if (PopoverManager.kinds.indexOf(k) < 0) return "unknown, there are: " + PopoverManager.kinds.join(" ")
            PopoverManager.toggle(k, -1, Quickshell.screens.find(function(s) { return Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name }) || null); return "ok"
        }
    }
    // the keyboard goes back to the window that had it (OnDemand alone leaves it with the dying surface)
    HyprlandFocusGrab { windows: [root].concat(PopoverManager.bars); active: root.wanted; onCleared: PopoverManager.close() }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "") PopoverManager.close() } }

    // ── which one, where, how large ──
    property string target: ""      // the one that is wanted, or was last
    property string kind: ""        // the one whose words are shown: changes while the old ones are gone
    property real anchor: -1        // the icon, on this screen. -1: none, it stands in the middle
    property var spot: null
    readonly property var cards: ({ wifi: wifiCard, bt: btCard, audio: soundCard, battery: batteryCard, keyboard: keyboardCard, devices: devicesCard, hidden: hiddenCard, drive: driveCard, claude: claudeCard })
    readonly property var next: cards[target] || null
    readonly property var scr: spot || Quickshell.screens[0]
    readonly property int headH: Theme.cfs(40)
    readonly property int cardW: Theme.cfs(272)
    readonly property int cardX: anchor < 0 ? Math.round((scr.width - cardW) / 2) : Math.round(Math.max(12, Math.min(scr.width - cardW - 12, anchor - cardW / 2)))
    readonly property int cardY: Math.abs(cardX + cardW / 2 - scr.width / 2) < cardW / 2 + 40 ? 48 : 14      // in the middle the bar's moon hangs down
    readonly property int cardH: headH + (next ? next.wanted : 100)
    Binding { target: PopoverManager; property: "foot"; value: root.wanted ? root.cardY + root.cardH : 0 }
    readonly property bool hasSwitch: kind === "wifi" || kind === "bt"
    readonly property bool switched: kind === "wifi" ? LunarConsoleState.wifiEnabled : LunarConsoleState.btEnabled
    function flip() { if (kind === "wifi") LunarConsoleState.toggleWifi(); else LunarConsoleState.toggleBt() }

    property real drift: 0          // the new words come from the side one went to
    property int side: 1
    function aim() { target = PopoverManager.active; anchor = PopoverManager.anchorX; spot = PopoverManager.screen; onSwitch = false }
    function anew() { card.opacity = 1; page.opacity = 1; drift = 0; if (wanted) { aim(); kind = target } }
    Connections {
        target: PopoverManager
        function onScreenChanged() { if (!root.wanted && card.p === 0) root.spot = PopoverManager.screen }      // before it opens: else the window was made on the last screen, and again on this one
        function onActiveChanged() {
            if (!root.wanted) return
            root.picking = ""; root.forgetting = ""
            if (PopoverManager.active === "audio") clientNamesProc.running = true
            if (PopoverManager.active === "battery") Laptop.refresh()
            focusDelay.restart()
            if (!Motion.on || card.p === 0) { turn.stop(); leap.stop(); root.anew(); return }
            if (leap.running) return
            if (PopoverManager.screen !== root.spot || Math.abs(PopoverManager.anchorX - root.anchor) > 1.5 * root.cardW) { turn.stop(); leap.start(); return }
            root.side = PopoverManager.anchorX < root.anchor ? -1 : 1
            root.aim(); if (root.kind !== root.target || turn.running) turn.restart()
        }
    }
    SequentialAnimation {
        id: turn
        NumberAnimation { target: page; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic }
        ScriptAction { script: { root.kind = root.target; root.drift = 14 * root.side } }
        ParallelAnimation {
            NumberAnimation { target: page; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "drift"; to: 0; duration: 180; easing.type: Easing.OutCubic }
        }
    }
    SequentialAnimation {
        id: leap
        NumberAnimation { target: card; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic }
        ScriptAction { script: { card.p = 0; root.anew(); card.go() } }
    }

    // ── keys: up and down choose, left and right move a slider or go to a row's button, Enter presses, space mutes, Delete forgets ──
    property bool onSwitch: false
    Timer { id: focusDelay; interval: 60; onTriggered: keySink.forceActiveFocus() }
    Item {
        id: keySink; focus: true
        Keys.onPressed: function(e) {
            var c = root.next, k = e.key; if (!root.wanted || !c) return
            e.accepted = true
            if (k === Qt.Key_Escape) { if (root.picking !== "") root.picking = ""; else PopoverManager.close() }      // first the open choice, then the window
            else if (k === Qt.Key_Down || k === Qt.Key_Tab) { root.onSwitch = false; c.step(1) }
            else if (k === Qt.Key_Up || k === Qt.Key_Backtab) { if (!root.onSwitch && !c.step(-1) && root.hasSwitch) { root.onSwitch = true; c.mark = "" } }
            else if (k === Qt.Key_Left) c.side(-1)
            else if (k === Qt.Key_Right) c.side(1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (root.onSwitch) root.flip(); else c.enter() }
            else if (k === Qt.Key_Space) { if (root.onSwitch) root.flip(); else c.space() }
            else if (k === Qt.Key_Delete) c.remove()
            else e.accepted = false
        }
    }

    MouseArea { id: around; anchors.fill: parent; onClicked: PopoverManager.close() }

    Sheet {
        id: card
        readonly property bool glides: Motion.on && p > 0
        shown: root.wanted
        x: root.cardX; y: root.cardY; width: root.cardW; height: root.cardH
        at: root.anchor < 0 ? 0 : Math.round(Math.max(28 - root.cardW / 2, Math.min(root.cardW / 2 - 28, root.anchor - root.cardX - root.cardW / 2)))
        Behavior on x { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }
        Behavior on y { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }
        Behavior on height { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }
        Behavior on at { enabled: card.glides; NumberAnimation { duration: Theme.durMed - 40; easing.type: Easing.InOutSine } }

        Item {
            anchors.fill: parent; anchors.margins: 7; clip: true
            Item {
                id: page
                x: root.drift - 7; y: -7; width: card.width; height: card.height

                Text { textFormat: Text.PlainText
                    x: 26; width: parent.width - x - (root.hasSwitch ? 64 : 26); height: root.headH; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                    text: Config.t(root.kind === "wifi" ? "status.title_wifi" : root.kind === "bt" ? "status.title_bluetooth" : root.kind === "battery" ? "laptop.title" : root.kind === "audio" ? "status.title_audio" : root.kind === "" ? "" : root.kind + ".title")
                    color: Theme.moonstone; font.family: Theme.fontSerif; font.pixelSize: Theme.textCard; font.weight: Theme.serifTitleWeight
                }
                MoonToggle {
                    visible: root.hasSwitch
                    anchors { right: parent.right; rightMargin: 24 } y: Math.round((root.headH - height) / 2) + 1
                    tint: root.kind === "bt" ? Theme.aurora : Theme.crystal; value: root.switched; onToggled: root.flip()
                    Rectangle { visible: root.onSwitch; anchors.fill: parent; anchors.margins: -5; radius: width / 2; color: "transparent"; border.color: Theme.gold; border.width: 1 }
                }
                Rectangle { y: root.headH; anchors { left: parent.left; right: parent.right; leftMargin: 26; rightMargin: 26 } height: 1; color: Theme.tint(Theme.gold, 0.22) }

                component Card: PipCard {
                    property string name: ""
                    anchors { fill: parent; topMargin: root.headH + 1 } room: root.scr.height - Theme.barHeight - root.headH - 70
                    visible: root.kind === name; live: PopoverManager.active === name; calm: card.p > 0.3 && visible && !turn.running
                }

                // ════════ Wi-Fi: live from NetState, the radio searches while this one is open ════════
                Card {
                    id: wifiCard; name: "wifi"; steady: true
                    rows: !live || !LunarConsoleState.wifiEnabled ? [] : NetState.wifiList.map(function(n) { return {
                        key: n.ssid, title: n.ssid, signal: n.signal, tint: n.inUse ? "gold" : "cyan", bold: n.inUse, lit: n.inUse, dead: n.inUse || n.busy,
                        sub: Config.t(n.busy ? "status.connecting" : n.inUse ? "status.connected" : n.known ? "status.saved" : n.secured ? "status.secured_network" : "status.open_network"),
                        end: n.secured && !n.inUse ? "\ue897" : "", endIcon: true,
                        below: n.inUse, acts: !n.inUse ? [] : [{ label: Config.t("status.disconnect"), tint: "rose" }].concat(Config.has("qrencode") ? [{ label: Config.t("status.wifi_share") }] : []) } })
                    empty: Config.t(!NetState.available ? "status.no_nmcli" : !NetState.wifiDevice ? "status.no_wifi" : LunarConsoleState.wifiEnabled ? "status.searching" : "status.wifi_disabled")
                    askBad: NetState.failed !== "" && NetState.failed === asking; askHint: Config.t(askBad ? "status.wifi_bad_key" : "status.password_placeholder")
                    onAskingChanged: if (asking === "") keySink.forceActiveFocus()
                    onPicked: function(key) {
                        var n = NetState.wifiList.find(function(x) { return x.ssid === key }); if (!n) return
                        if (n.secured && !n.known) asking = asking === key ? "" : key; else { asking = ""; NetState.connect(key) }
                    }
                    onActed: function(key, i) { if (i === 0) NetState.disconnectWifi(); else { PopoverManager.close(); CaptureState.shareWifi(key) } }
                    onTyped: function(key, text) { if (text === "") return; asking = ""; NetState.connectWithPassword(key, text) }
                }

                // ════════ Bluetooth ════════
                Card {
                    id: btCard; name: "bt"; steady: true
                    readonly property var signs: [[/head(set|phone)/, "\uf01f"], [/mouse/, "\ue323"], [/keyboard/, "\ue312"], [/gaming|joystick/, "\uea28"], [/phone/, "\ue324"], [/tablet/, "\ue32f"], [/computer/, "\ue30a"], [/watch|wearable/, "\ue334"], [/audio|speaker/, "\ue32d"], [/print/, "\ue8ad"], [/video|display|tv/, "\ue333"]]
                    rows: !live || !LunarConsoleState.btEnabled ? [] : LunarConsoleState.btDevices.map(function(d) {
                        var sign = signs.find(function(s) { return s[0].test(d.icon || "") }), known = d.paired || d.bonded, st = d.state
                        return { key: d.address, title: d.name || d.address || Config.t("status.device_fallback"), icon: sign ? sign[1] : "\ue1a7", tint: d.connected ? "aurora" : "moonstone", dim: !known && !d.connected, bold: d.connected, lit: d.connected,
                            rank: d.connected ? 0 : known ? 1 : 2,
                            sub: Config.t(d.pairing ? "status.pairing" : st === BluetoothDeviceState.Connecting ? "status.connecting" : root.silent === d.address ? "status.no_answer" : d.connected ? "status.connected" : known ? "status.paired" : "status.available") + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : ""),
                            quiet: true, acts: !known ? [] : [{ label: root.forgetting === d.address ? Config.t("status.forget") : "✕", tint: "rose", on: root.forgetting === d.address }] }
                    }).sort(function(a, b) { return a.rank - b.rank || (a.title < b.title ? -1 : 1) })
                    empty: Config.t(LunarConsoleState.btEnabled ? "status.no_device" : "status.bluetooth_disabled")
                    foot: LunarConsoleState.btEnabled ? Config.t(footBusy ? "status.searching" : "status.pair_device") : ""
                    footBusy: LunarConsoleState.btAdapter ? LunarConsoleState.btAdapter.discovering : false
                    onFooted: { var a = LunarConsoleState.btAdapter; if (a) a.discovering = !a.discovering }
                    onLiveChanged: if (!live && footBusy) LunarConsoleState.btAdapter.discovering = false      // no search without somebody who looks
                    onMarkChanged: if (mark !== root.forgetting) root.forgetting = ""
                    onPicked: function(key) {
                        var d = root.device(key); if (!d) return
                        if (d.pairing) d.cancelPair()
                        else if (!d.paired && !d.bonded) { root.wish = key; d.pair() }
                        else if (d.connected) { root.called = ""; d.disconnect() } else root.call(d)
                    }
                    // it has to be paired anew afterwards: once to ask, once to do it
                    onActed: function(key) { if (root.forgetting !== key) { root.forgetting = key; return } var d = root.device(key); if (d) d.forget() }
                }

                // ════════ sound ════════
                Card {
                    id: soundCard; name: "audio"; most: 12
                    rows: live ? root.soundRows() : []
                    onPicked: function(key) { root.soundPick(key) }
                    onSigned: function(key) { if (key === "out") LunarConsoleState.toggleMute(); else if (key === "mic") LunarConsoleState.toggleMic(); else { var n = root.node(key.split("/")[1]); if (n && n.audio) n.audio.muted = !n.audio.muted } }
                    onMoved: function(key, v) { if (key === "out") LunarConsoleState.setVolume(v); else if (key === "mic") LunarConsoleState.setMic(v); else { var n = root.node(key.split("/")[1]); if (n && n.audio) n.audio.volume = v } }
                }

                BatteryCard { id: batteryCard; anchors { fill: parent; topMargin: root.headH + 1 } visible: root.kind === "battery"; live: PopoverManager.active === "battery" }

                // ════════ the lists ════════
                Card {
                    id: claudeCard; name: "claude"; empty: Config.t("claude.none"); steady: true
                    readonly property var looks: ({ waiting: ["\uf1c0", "rose"], busy: ["\ue1f9", "gold"], done: ["\ue86c", "aurora"], idle: ["\ue836", "starlight"] })
                    rows: !live ? [] : ClaudeState.sessions.map(function(s) { return { key: s.id, icon: looks[s.state][0], tint: looks[s.state][1], title: s.name, sub: Config.t("claude." + s.state) + (s.why ? " · " + s.why : "") + " · " + s.folder } })
                    onPicked: function(key) { var s = ClaudeState.sessions.find(function(x) { return x.id === key }); PopoverManager.close(); if (s) ClaudeState.focus(s) }
                }
                Card {
                    id: keyboardCard; name: "keyboard"; empty: keyboardList.known ? Config.t("keyboard.none") : ""
                    property var modes: []      // [{ mode, name, on }]
                    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/scripts/keyboard-layout.sh"
                    rows: !live ? [] : modes.map(function(m) { return { key: m.mode, icon: m.on ? "\ue837" : "\ue836", tint: m.on ? "gold" : "moonstone", bold: m.on, title: m.name } })
                    onLiveChanged: if (live) keyboardList.running = true
                    onPicked: function(key) { PopoverManager.close(); Quickshell.execDetached(["bash", script, key]) }
                    Process {
                        id: keyboardList
                        property bool known: false
                        running: true
                        command: ["bash", keyboardCard.script, "--list"]
                        stdout: StdioCollector { onStreamFinished: { keyboardCard.modes = text.split("\n").filter(function(l) { return l }).map(function(l) { var c = l.split("\t"); return { mode: c[0], name: c[1], on: c[2] === "1" } }); keyboardList.known = true } }
                    }
                }
                Card {
                    id: devicesCard; name: "devices"; empty: Config.t("status.no_device"); steady: true
                    onLiveChanged: if (live) Devices.look()
                    rows: !live ? [] : Devices.batteries.map(function(b) { return { key: b.id, icon: b.bt ? "\ue1a7" : b.kind === "headset" ? "\uf01f" : "\ue323", tint: b.pct <= 10 ? "rose" : b.pct <= 20 ? "gold" : "cyan", title: b.name, sub: b.charging ? Config.t("laptop.charging") : "", end: b.pct + "%", endTint: b.charging ? "aurora" : b.pct <= 10 ? "rose" : b.pct <= 20 ? "gold" : "moonstone", dead: true } })
                }
                Card {
                    id: hiddenCard; name: "hidden"; empty: Config.t("hidden.none"); steady: true
                    rows: !live ? [] : HiddenState.windows.map(function(w) { return { key: w.address, icon: "\ue3e0", tint: "starlight", title: w.title, sub: w.app } })
                    onPicked: function(key) { var w = HiddenState.windows.find(function(x) { return x.address === key }); PopoverManager.close(); if (w) HiddenState.bring(w) }
                }
                Card {
                    id: driveCard; name: "drive"; empty: Config.t("drive.none"); steady: true
                    rows: !live ? [] : DriveState.drives.map(function(d) { return { key: d.disk, icon: d.locked ? "\ue897" : "\ue1e0", tint: "cyan", title: DriveState.label(d),
                        sub: DriveState.busy === d.disk ? Config.t("drive.wait") : DriveState.size(d.size) + (DriveState.mounted(d) ? " · " + Config.t("drive.inUse") : ""), acts: DriveState.busy ? [] : [{ label: Config.t("drive.remove") }] } })
                    function drive(key) { return DriveState.drives.find(function(x) { return x.disk === key }) }
                    onPicked: function(key) { var d = drive(key); PopoverManager.close(); if (d) DriveState.open(d) }
                    onActed: function(key) { var d = drive(key); if (d) DriveState.remove(d) }
                }
            }
        }
    }

    // ── Wi-Fi: it searches until its page is gone, or the list would empty while it goes. A refused password asks again, anything else is said in a notice ──
    Binding { target: NetState; property: "looking"; value: card.there && root.kind === "wifi" }
    Connections { target: NetState
        function onFailedChanged() {
            if (NetState.failed === "") return
            if (NetState.badKey && PopoverManager.active === "wifi") wifiCard.asking = NetState.failed
            else Quickshell.execDetached(["notify-send", "-a", "Selene", "--", Config.t("status.wifi_failed").replace("%1", function() { return NetState.failed }), NetState.badKey ? Config.t("status.wifi_bad_key") : ""])
        }
    }

    // ── Bluetooth: addresses, not objects; a device is gone the moment the search ends ──
    property string forgetting: ""
    Timer { interval: 4000; running: root.forgetting !== ""; onTriggered: root.forgetting = "" }
    function device(address) { return LunarConsoleState.btDevices.find(function(d) { return d.address === address }) || null }
    // a new device: once paired it is trusted, so that it comes back by itself, and connected
    property string wish: ""
    readonly property bool wished: { var d = wish === "" ? null : device(wish); return d !== null && d.paired }
    onWishedChanged: if (wished) Qt.callLater(greet)
    function greet() { var d = device(wish); wish = ""; if (!d) return; d.trusted = true; if (!d.connected) call(d) }
    // one that does not answer says so
    property string called: ""
    property string silent: ""
    readonly property int calling: { var d = called === "" ? null : device(called); return d ? d.state : -1 }
    onCallingChanged: if (calling === BluetoothDeviceState.Disconnected) { silent = called; hush.restart() }
    Timer { id: hush; interval: 5000; onTriggered: root.silent = "" }
    function call(d) { called = ""; silent = ""; d.connect(); called = d.address }

    // ── sound ──
    property string picking: ""      // the row whose devices are offered
    // never kept in a property: a program that ends takes its object with it
    function nodes(f) { return (soundCard.live && Pipewire.nodes ? Pipewire.nodes.values : []).filter(function(n) { return n && n.audio && f(n) }) }
    function sources() { return nodes(function(n) { return !n.isSink && !n.isStream }) }
    // every program that plays or listens; not the desktop itself (the bar's ear, its own little sounds, silent wallpapers)
    function streams() { return nodes(function(n) { return n.isStream && !/^(cava|pw-play)$|wallpaperengine|linux-wallpaper/i.test((n.properties || {})["application.name"] || n.name || "") }) }
    function node(id) { return nodes(function(n) { return "" + n.id === "" + id })[0] || null }
    readonly property int playing: streams().length
    onPlayingChanged: if (playing) clientNamesProc.running = true
    PwObjectTracker { objects: root.nodes(function() { return true }) }
    // where a program plays now
    function sinkOf(stream) { var g = Pipewire.linkGroups ? Pipewire.linkGroups.values : []; for (var i = 0; i < g.length; i++) if (g[i].source === stream && g[i].target && !g[i].target.isStream) return g[i].target; return null }
    function soundRows() {
        var S = LunarConsoleState, out = []
        function pct(v) { return Math.round(v * 100) + "%" }
        function level(key, name, v, muted, tint, sign, choice, now) {
            out.push(Object.assign({ key: key, title: name, level: v, dim: muted, tint: muted ? "rose" : tint, end: muted ? Config.t("status.muted") : pct(v), endTint: muted ? "rose" : "moonstone", more: choice.length < 2 ? 0 : picking === key ? 2 : 1 }, sign))
            if (choice.length > 1 && picking === key) choice.forEach(function(n) { out.push({ key: key + "/" + n.name, pick: true, title: AudioState.label(n), on: !!now && n.name === now.name }) })
        }
        level("out", AudioState.label(S.sink) || "—", S.volume, S.muted, "cyan", { icon: S.muted ? "\ue04f" : "\ue050" }, AudioState.sinks, S.sink)
        level("mic", AudioState.label(S.source) || "—", S.micLevel, S.micMuted, "magenta", { icon: S.micMuted ? "\ue02b" : "\ue029" }, sources(), S.source)
        var l = streams(); if (l.length) out.push({ key: "line", line: true })
        l.forEach(function(n) {
            var p = n.properties || {}, name = p["application.name"] || clientNames["" + p["client.id"]] || n.name || n.description || Config.t("status.app_fallback"), ear = !n.isSink
            level("app/" + n.id, name, n.audio.volume, n.audio.muted, ear ? "magenta" : "aurora", ear ? { icon: "\ue029" } : { icon: "\ue405", image: Config.iconUrl(p["application.icon-name"] || ("" + name).toLowerCase()) },
                  ear ? [] : AudioState.sinks, picking === "app/" + n.id ? sinkOf(n) : null)
        })
        return out
    }
    function soundPick(key) {
        var k = key.split("/"), name = k.slice(k[0] === "app" ? 2 : 1).join("/")
        if (name === "") { var r = soundCard.byKey[key]; picking = picking === key || !r || !r.more ? "" : key; return }
        var n = (k[0] === "mic" ? sources() : AudioState.sinks).find(function(x) { return x.name === name }); picking = ""; if (!n) return
        if (k[0] === "out") Pipewire.preferredDefaultAudioSink = n
        else if (k[0] === "mic") Pipewire.preferredDefaultAudioSource = n
        else Quickshell.execDetached(["pw-metadata", k[1], "target.object", n.name, "Spa:String"])      // WirePlumber remembers it
    }
    // some programs (Spotify) put their name only on their connection, not on the stream
    property var clientNames: ({})
    Process {
        id: clientNamesProc
        command: ["sh", "-c", "pw-dump 2>/dev/null | jq -c '[.[]|select(.type==\"PipeWire:Interface:Client\")|{id,n:(.info.props[\"application.name\"]//.info.props[\"application.process.binary\"])}]'"]
        stdout: StdioCollector { onStreamFinished: { try { var m = {}; JSON.parse(text).forEach(function(c) { if (c.n) m["" + c.id] = c.n }); root.clientNames = m } catch (e) {} } }
    }
}
