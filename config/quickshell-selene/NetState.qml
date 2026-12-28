pragma Singleton
import Quickshell
import Quickshell.Networking
import QtQuick

// NetState — network status from Quickshell's native Networking service (0.3, NetworkManager
// over D-Bus): live, event-driven, no nmcli polling or process forks. The bar pips, the console
// and the Wi-Fi popover all read this one object.
Singleton {
    id: net

    readonly property bool available: Networking.backend !== NetworkBackendType.None
    readonly property var devices: Networking.devices ? Networking.devices.values : []

    readonly property var wifiDevice: {
        for (var i = 0; i < devices.length; i++)
            if (devices[i].type === DeviceType.Wifi) return devices[i]
        return null
    }
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiConnected: wifiDevice !== null && wifiDevice.connected
    readonly property bool ethConnected: {
        for (var i = 0; i < devices.length; i++)
            if (devices[i].type === DeviceType.Wired && devices[i].connected) return true
        return false
    }
    readonly property var wifiNetworks: wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
    // keep plain values only: network objects are freed when a scan drops them, and a live one
    // parked in a property or a JS row would be read after it is gone (segfaults qs)
    readonly property string ssid: {
        for (var i = 0; i < wifiNetworks.length; i++) if (wifiNetworks[i] && wifiNetworks[i].connected) return wifiNetworks[i].name
        return ""
    }

    // Wi-Fi list for the popover: one row per SSID (strongest wins), connected first, then signal.
    readonly property var wifiList: {
        var best = {}
        for (var i = 0; i < wifiNetworks.length; i++) {
            var n = wifiNetworks[i]
            if (!n.name) continue
            var s = Math.round((n.signalStrength <= 1 ? n.signalStrength * 100 : n.signalStrength))
            if (!best[n.name] || n.connected || s > best[n.name].signal)
                best[n.name] = { ssid: n.name, inUse: n.connected, signal: s, busy: n.state === ConnectionState.Connecting,
                                 secured: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
                                 known: n.known }
        }
        var rows = Object.keys(best).map(function(k) { return best[k] })
        rows.sort(function(a, b) { return (b.inUse - a.inUse) || (b.signal - a.signal) })
        return rows
    }

    // the radio searches as long as somebody looks at the list (StatusPopovers)
    property bool looking: false
    Binding { when: net.wifiDevice !== null; target: net.wifiDevice; property: "scannerEnabled"; value: net.looking }

    function toggleWifi() { Networking.wifiEnabled = !Networking.wifiEnabled }
    function _find(ssid) {
        for (var i = 0; i < wifiNetworks.length; i++) if (wifiNetworks[i].name === ssid) return wifiNetworks[i]
        return null
    }
    // open or already-known network: NetworkManager supplies the saved secrets
    function connect(ssid) { failed = ""; asked = _find(ssid); isNew = false; if (asked) asked.connect() }
    function connectWithPassword(ssid, pw) { failed = ""; asked = _find(ssid); isNew = !!asked && !asked.known; if (asked) asked.connectWithPsk(pw) }
    property var asked: null             // the network last chosen here
    property bool isNew: false
    property string failed: ""           // its name when it would not connect; badKey: because of the password
    property bool badKey: false
    Connections { target: net.asked; ignoreUnknownSignals: true
        function onConnectionFailed(reason) {
            net.badKey = reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout || reason === ConnectionFailReason.WifiClientDisconnected
            net.failed = net.asked.name
            if (net.isNew) net.asked.forget()        // or the wrong password would be kept and tried again
        }
        // it is there: from now on it may go without having failed (Quickshell remembers an old wrong password and tells it again)
        function onConnectedChanged() { if (net.asked && net.asked.connected) { net.failed = ""; net.asked = null } }
    }
    function disconnectWifi() { if (wifiDevice) wifiDevice.disconnect() }
}
