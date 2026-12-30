pragma Singleton
import "."
import "notif-logic.js" as Logic
import Quickshell
import Quickshell.Io
import QtQuick

// Shared notification history ("Journal des quêtes"). The toast layer writes every notification here (a snapshot, not the live
// object); the Journal panel reads it. Capped at 500, the oldest go. Kept on disk for Config.notifHistoryDays (0 = memory only) in a
// folder only the user can open; per-app rules (Config.notifRules, see notif-logic.js) can keep an app out of it.
Singleton {
    id: js
    // newest first: { uid, appName, desk, icon, summary, body, category, image, time(ms), read }. An entry is never changed in place,
    // a changed one takes its place, so a list on the screen sees which rows are meant
    property var entries: []
    readonly property QtObject model: QtObject { readonly property int count: js.entries.length }
    readonly property int unread: entries.reduce(function(n, e) { return e.read ? n : n + 1 }, 0)
    property bool open: false
    readonly property int cap: 500
    property int _uid: 0

    // the light and the sign of each kind
    readonly property var hues: ({ info: "aurora", celestial: "gold", critical: "rose", message: "crystal", update: "magenta" })
    readonly property var signs: ({ info: 0xe7f4, celestial: 0xef44, critical: 0xe645, message: 0xe0ca, update: 0xf090 })

    // A new line, or a new wording of an old one: a download that goes on, a setting that changes again within ten minutes. uid: the entry
    // this notification has had so far (0: none); done: how far it is (-1: it says nothing about that). An old one keeps its place and its
    // time; messages of people always get a line of their own.
    function put(entry, uid, done) {
        var old = entries.find(function(e) { return uid ? e.uid === uid : done >= 0 && e.appName === entry.appName && e.summary === entry.summary && entry.time - e.time < 600000 })
        if (old && (done >= 0 || old.summary === entry.summary && entry.category !== "message" && entry.time - old.time < 600000)) {
            entries = entries.map(function(e) { return e === old ? Object.assign(entry, { uid: old.uid, time: old.time, read: done >= 0 && old.read }) : e })
        } else { entry.uid = ++_uid; entries = [entry].concat(entries).slice(0, cap) }
        if (!save.running) _since = Date.now()
        if (Date.now() - _since < 30000) save.restart()       // something that tells how far it is every second must not put it off for ever
        return entry.uid
    }
    property double _since: 0
    function isRead(uid) { var e = entries.find(function(x) { return x.uid === uid }); return !e || e.read }      // read, or thrown away
    function markRead(uids) {                    // without a list: all of them
        if (!entries.some(function(e) { return !e.read && (!uids || uids.indexOf(e.uid) >= 0) })) return
        entries = entries.map(function(e) { return e.read || uids && uids.indexOf(e.uid) < 0 ? e : Object.assign({}, e, { read: true }) }); save.restart()
    }
    function clear(uids) {                       // without a list: all of them
        entries = uids ? entries.filter(function(e) { return uids.indexOf(e.uid) < 0 }) : []; save.stop(); _write()
    }
    function forget(app) { var k = Logic.key(app); entries = entries.filter(function(e) { return Logic.key(e.appName) !== k }); save.stop(); _write() }

    // "now", "3 min ago", "14:05", "yesterday · 14:05", "24 Dec · 14:05"; bare: without the day
    function ageText(ms, now, bare) {
        var s = Math.max(0, Math.floor((now - ms) / 1000)), d = new Date(ms)
        if (s < 60) return Config.t("notif.now")
        if (s < 3600) return Config.t("notif.ago_prefix") + Math.floor(s / 60) + Config.t("notif.ago_minutes")
        var days = daysAgo(ms, now)
        return (bare || days < 1 ? "" : days === 1 ? Config.t("notif.ago_yesterday") : d.toLocaleDateString(tongue, "d MMM") + " · ") + Config.hm(d)
    }
    readonly property var tongue: Qt.locale(Config.uiLocale === "fr" ? "fr_FR" : "en_GB")
    function daysAgo(ms, now) { return Math.round((new Date(now).setHours(12, 0, 0, 0) - new Date(ms).setHours(12, 0, 0, 0)) / 86400000) }

    // ── per-app rules ───────────────────────────────────────────────────────
    function rule(app) { return Logic.ruleFor(Config.notifRules, app) }
    function setRule(app, field, value) {
        Config.notifRules = Logic.withRule(Config.notifRules, app, field, value); Config.save()
        if (field === "keep" && !value) forget(app)
    }
    // every app with a rule or in the history, for the settings page
    function knownApps() {
        var seen = {}, out = []
        function put(n) { var k = Logic.key(n); if (k && !seen[k]) { seen[k] = true; out.push(n) } }
        for (var i = 0; i < entries.length; i++) put(entries[i].appName)
        for (var a in Config.notifRules || {}) put(/[.]/.test(a) ? a : a.charAt(0).toUpperCase() + a.slice(1))      // the rules know them in small letters
        return out.sort(function(x, y) { return Logic.key(x) < Logic.key(y) ? -1 : 1 })
    }

    // ── disk ────────────────────────────────────────────────────────────────
    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/selene"
    property bool _ready: false       // never write before the old history has been read
    Process {
        running: true
        command: ["sh", "-c", "umask 077; mkdir -p \"$1\" && chmod 700 \"$1\" && { [ -e \"$1/notifications.json\" ] || echo '[]' > \"$1/notifications.json\"; }", "sh", js.dir]
        onExited: file.path = js.dir + "/notifications.json"
    }
    FileView {
        id: file
        printErrors: false
        onLoaded: {
            if (js._ready) return
            var old = Logic.fromDisk(text(), Config.notifHistoryDays, Date.now(), js.cap - js.entries.length)
            js.entries = js.entries.concat(old.map(function(e) {
                return { uid: ++js._uid, appName: e.appName || "", desk: e.desk || "", icon: e.icon || "", summary: e.summary || "", body: e.body || "",
                         category: e.category in js.hues ? e.category : "info", image: "", time: e.time, read: !!e.read } }))
            js._ready = true
            if (js.entries.length) save.restart()     // drops what has expired
        }
    }
    Timer { id: save; interval: 2000; onTriggered: js._write() }
    // the week also passes while nothing new arrives
    Timer { interval: 6 * 3600 * 1000; repeat: true; running: js._ready; onTriggered: js._write() }
    Connections { target: Config; function onNotifHistoryDaysChanged() { if (js._ready) save.restart() } }
    function _write() { if (_ready) file.setText(Logic.toDisk(entries, Config.notifHistoryDays, Date.now(), cap)) }

    // Acknowledge on CLOSE, not open — so while the panel is open, unread entries stay visibly
    // marked (brighter words + the unread light); the bell of the bar goes out on close.
    function show()   { open = true }
    function hide()   { open = false; markRead(null) }
    function toggle() { open ? hide() : show() }
}
