import "."
import ".."   // shell-root module: Motion, AudioState, Sounds
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

// OSD - what has just changed, for a moment at the foot of the screen: volume, brightness, muted or not, song, Caps Lock, sound output.
// A level is a blossoming twig (TwigLine); pressed again and again it goes on from where it is. Not while a menu is open or a window is
// fullscreen.
PanelWindow {
    id: root
    visible: card.there
    screen: spot
    color: "transparent"
    anchors { bottom: true; left: true; right: true }
    implicitHeight: card.height + 28 + 24
    exclusiveZone: 0
    mask: Region {}                 // it only tells: a click goes through
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "selene:osd"

    IpcHandler { target: "osd"; function showBrightness(pct: int): void { root.show({ id: "bright", icon: "\ue1ac", tint: "gold", title: Config.t("osd.titleBrightness"), sub: Config.t("osd.subBrightness"), pct: pct }) } function caps(): void { capsRead.running = true } }

    // ── Caps Lock: the key's own bind tells, Hyprland says which way it went ──
    Process {
        id: capsRead
        command: ["sh", "-c", "sleep 0.05; hyprctl devices -j | jq '[.keyboards[] | select(.main)][0].capsLock'"]
        stdout: StdioCollector { onStreamFinished: { var v = text.trim(), on = v === "true"; if (on || v === "false") root.show({ id: "caps" + on, icon: "\ue318", tint: on ? "gold" : "crystal", title: Config.t(on ? "osd.capsOn" : "osd.capsOff"), sub: Config.t(on ? "osd.subCapsOn" : "osd.subCapsOff") }) } }
    }

    // ── sound ──
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(function(n) { return n }) }
    // Only a change is shown, not the first word of a device about itself (after the start, or when it has just come into use): Quickshell
    // passes that on before the device is `ready`. So it is remembered in silence, and shown is what differs from it: [device, percent, muted]
    function told(n) { return n && n.ready && n.audio ? [n.id, Math.round(n.audio.volume * 100), n.audio.muted] : null }
    readonly property var out: told(Pipewire.defaultAudioSink)
    readonly property var ear: told(Pipewire.defaultAudioSource)
    property var outWas: null
    property var earWas: null
    onOutChanged: {
        var a = outWas, b = out, name = AudioState.label(Pipewire.defaultAudioSink); outWas = b; if (!a || !b || a[0] !== b[0]) return
        if (a[2] !== b[2]) show({ id: "sound" + b[2], icon: b[2] ? "\ue04f" : "\ue050", tint: b[2] ? "rose" : "cyan", title: Config.t(b[2] ? "osd.titleMuted" : "osd.titleUnmuted"), sub: name })
        else if (a[1] !== b[1]) {
            Sounds.tick(b[1] / 100)       // also when a menu is open and shows the level itself
            show({ id: "volume", icon: b[2] ? "\ue04f" : "\ue050", tint: b[2] ? "rose" : "cyan", title: Config.t("osd.titleVolume"), sub: name, pct: b[1], dark: b[2] })
        }
    }
    onEarChanged: {
        var a = earWas, b = ear; earWas = b; if (!a || !b || a[0] !== b[0] || a[2] === b[2]) return
        show({ id: "mic" + b[2], icon: b[2] ? "\ue02b" : "\ue029", tint: b[2] ? "rose" : "magenta", title: Config.t(b[2] ? "osd.titleMicMuted" : "osd.titleMicUnmuted"), sub: AudioState.label(Pipewire.defaultAudioSource) })
    }
    Connections { target: AudioState
        function onSwitched(name) {
            var n = AudioState.sinks.find(function(x) { return AudioState.label(x) === name })
            root.show({ id: "output" + name, icon: n && AudioState.bluetooth(n.name) ? "\uf01f" : "\ue32d", tint: "cyan", title: name, sub: Config.t(AudioState.sinks.length > 1 ? "osd.subOutputNow" : "osd.subOutputOnly") })
        }
    }

    // ── another song, or play and pause. What already played when the shell started is no news; title and state of one moment are one word ──
    readonly property string song: LunarConsoleState.mediaTitle === "" ? "" : LunarConsoleState.mediaPlaying + LunarConsoleState.mediaTitle
    property string songWas: ""
    onSongChanged: Qt.callLater(heard)
    function heard() {
        if (song === "" || song === songWas) return
        var first = songWas === "", on = LunarConsoleState.mediaPlaying; songWas = song; if (first) return
        show({ id: "song" + song, icon: on ? "\ue037" : "\ue034", tint: "crystal", title: LunarConsoleState.mediaTitle, sub: LunarConsoleState.mediaArtist || Config.t(on ? "osd.subPlaying" : "osd.subPaused") })
    }

    // ── showing it ── { id, icon, tint (name), title, sub, pct (a level: with the twig), dark }. Plain values: it keeps its words
    // while it goes. The same id goes on from what is there, another one takes its place
    property var says: ({ id: "" })
    property var next: says
    property var spot: null
    property bool up: false
    property bool fading: false
    property bool hasty: false
    function show(w) {
        if (ModalState.active !== "" || ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen) return
        stay.restart(); next = w
        if (!card.there || !Motion.on) {
            var m = Hyprland.focusedMonitor, l = Quickshell.screens.filter(function(s) { return m && s.name === m.name }); spot = l[0] || Quickshell.screens[0]
            turn.stop(); fading = false; page.opacity = 1; put()
        } else if (!fading) { if (says.id === w.id) says = w; else { fading = true; turn.restart() } }
        up = true
    }
    function put() { var other = says.id !== next.id; way.glide = false; says = next; way.glide = true; if (other && way.awake) way.begin() }
    SequentialAnimation {
        id: turn
        NumberAnimation { target: page; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InCubic }
        ScriptAction { script: { root.put(); root.fading = false } }
        NumberAnimation { target: page; property: "opacity"; to: 1; duration: 160; easing.type: Easing.OutCubic }
    }
    Timer { id: stay; interval: 1600; onTriggered: root.up = false }
    Connections { target: ModalState; function onActiveChanged() { if (ModalState.active !== "" && card.there) { stay.stop(); root.hasty = true; root.up = false; card.go(); root.hasty = false } } }

    Sheet {
        id: card
        shown: root.up; atOnce: root.hasty
        beads: Qt.vector4d(0, 0, 0, 0)
        openMs: Math.round(Motion.summonDur * 0.9); closeMs: Math.round(Motion.eclipseDur * 1.2)      // a glance has to be enough
        width: Theme.cfs(306); height: Theme.cfs(84)         // the same for all: nothing jumps when one follows another
        x: Math.round((root.width - width) / 2); y: root.height - height - 28

        Item {
            id: page
            readonly property var s: root.says
            readonly property bool level: s.pct !== undefined
            readonly property int mid: level ? Theme.cfs(28) : Math.round(height / 2)
            anchors.fill: parent
            Text { textFormat: Text.PlainText; id: sign; x: 24; width: Theme.cfs(24); y: page.mid - Math.round(height / 2); horizontalAlignment: Text.AlignHCenter
                   text: page.s.icon || ""; color: Theme.hue(page.s.tint || "cyan"); font.family: "Material Symbols Outlined"; font.pixelSize: Theme.cfs(24) }
            Item {
                id: words
                x: sign.x + sign.width + 14; y: page.mid - Math.round(height / 2); height: title.height + sub.height + 1
                width: (page.level ? pct.x - 14 : parent.width - 24) - x
                Text { textFormat: Text.PlainText; id: title; width: parent.width; elide: Text.ElideRight; text: page.s.title || ""
                       color: Theme.moonstone; font.family: Theme.fontSans; font.pixelSize: Theme.textMD; font.weight: Font.Bold }
                Text { textFormat: Text.PlainText; id: flag; y: sub.y; visible: page.s.dark === true; text: Config.t("status.muted"); color: Theme.rose; font: sub.font }
                Text { textFormat: Text.PlainText; id: sub; y: title.height + 1; x: flag.visible ? flag.width + 8 : 0; width: parent.width - x; elide: Text.ElideRight; text: page.s.sub || ""
                       color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textXS }
            }
            // room for three figures: nothing beside it moves
            Item {
                id: pct
                visible: page.level
                width: room.advanceWidth + unit.width + 2; height: num.height; x: parent.width - 24 - width; y: page.mid - Math.round(height / 2)
                TextMetrics { id: room; font: num.font; text: "100" }
                Text { textFormat: Text.PlainText; id: num; anchors { right: unit.left; rightMargin: 2 } text: page.level ? page.s.pct : ""; color: page.s.dark ? Theme.textSecondary : Theme.moonstone
                       font { family: Theme.fontMono; pixelSize: Theme.cfs(26); weight: Font.Bold; features: ({ "tnum": 1 }) } }      // the plain font has no figures of equal width: the number would tremble
                Text { textFormat: Text.PlainText; id: unit; anchors { right: parent.right; baseline: num.baseline } text: "%"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: Theme.textMD }
            }
            // out from behind the frame on the left; what falls, falls behind it below
            Item {
                anchors.fill: parent; anchors.margins: 6; clip: true; visible: page.level
                TwigLine {
                    id: way
                    property bool glide: true
                    brisk: true; held: true; awake: card.there && page.level
                    way: 100000; startA: -90; unit: (parent.width - 48) / 349.07; mid: Qt.point(24, parent.height - Theme.cfs(13) + 100000); rim: -24
                    value: page.level ? page.s.pct / 100 : 0; on: page.s.dark !== true; tint: Theme.hue(page.s.tint || "cyan")
                    Behavior on value { enabled: Motion.on && way.glide; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
