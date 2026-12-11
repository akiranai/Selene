pragma Singleton
import "."
import Quickshell
import Quickshell.Io
import QtQuick

// SeleneSync (aki-rgb RGB controller) bridge. Speaks the newline-delimited
// JSON protocol of $XDG_RUNTIME_DIR/selenesync.sock — see the SeleneSync docs,
// "IPC socket protocol". The app pushes a state object on connect and on every
// change; we expose it as reactive properties and write one JSON line per
// action. Everything is gated on Config.barSync so a missing/closed app costs
// one connect attempt per retry tick at most.
QtObject {
    id: root

    property bool   available: false      // socket connected → app reachable
    property string effect: ""
    property string effectName: ""
    property bool   playing: false
    property bool   rgbConnected: false   // the app's own OpenRGB link
    property int    brightness: 100

    function togglePlay()     { _send({ cmd: "toggle-play" }) }
    function setEffect(key)   { _send({ cmd: "set-effect", effect: key }) }
    function loadProfile(i)   { _send({ cmd: "load-profile", index: i }) }
    function setBrightness(v) {
        var b = Math.max(0, Math.min(100, Math.round(v)))
        brightness = b   // optimistic — the next state push confirms
        _send({ cmd: "set-brightness", value: b })
    }
    function _send(obj) {
        if (!_sock || !_sock.connected) return
        _sock.write(JSON.stringify(obj) + "\n")
        _sock.flush()
    }

    // The Socket is created fresh for every connection attempt: after a refused
    // connect, Quickshell's Socket keeps its dead QLocalSocket around and every
    // later `connected` write becomes a no-op (it only dials when its inner
    // socket is null) — the object is wedged for good. Recreating it is the
    // only reliable retry.
    property var _sock: null
    property Component _sockComp: Component {
        Socket {
            path: Quickshell.env("XDG_RUNTIME_DIR") + "/selenesync.sock"
            onConnectionStateChanged: {
                root.available = connected
                if (!connected) { root.playing = false; root.rgbConnected = false }
            }
            parser: SplitParser {
                onRead: function(line) {
                    if (!line) return
                    try {
                        var d = JSON.parse(line)
                        if (d.error !== undefined) return   // command error reply, not state
                        root.effect       = d.effect     || ""
                        root.effectName   = d.effectName || ""
                        root.playing      = !!d.playing
                        root.rgbConnected = !!d.connected
                        if (d.brightness !== undefined) root.brightness = d.brightness
                    } catch (e) { /* partial line — ignore */ }
                }
            }
        }
    }
    function _teardown() {
        if (_sock) { _sock.connected = false; _sock.destroy(); _sock = null }
        available = false
    }
    function _reconnect() {
        _teardown()
        _sock = _sockComp.createObject(root)
        _sock.connected = true
    }

    // Connect while enabled, retry while the app is away.
    property Timer _retry: Timer {
        interval: 3000; repeat: true
        running: Config.barSync && !root.available
        onTriggered: root._reconnect()
    }
    property Connections _cfg: Connections {
        target: Config
        function onBarSyncChanged() {
            if (Config.barSync) root._reconnect()
            else root._teardown()
        }
    }
    Component.onCompleted: if (Config.barSync) _reconnect()
}
