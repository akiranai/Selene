pragma Singleton
import "."
import ".."
import QtQuick
import Quickshell
import Quickshell.Io
import "../almanac-logic.js" as Logic

// AlmanacState — events (~/.config/selene/calendar-local.json), their reminders, timers, alarms, the
// stopwatch, focus sessions and the coming sky events. Shown by the calendar disc, the bar moon and
// the toasts. Ends are kept as clock times on disk, so a reload or a suspend loses nothing.
Singleton {
    id: st

    // ── events ──
    property var events: []
    property bool broken: false            // the file is there but unreadable: never write over it
    property int serial: 0
    FileView {
        id: evFile
        path: Quickshell.env("HOME") + "/.config/selene/calendar-local.json"
        watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: reload()
        onLoaded: st._read(text())
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) st._read(""); else st.broken = true }
        // on a full disk it says "saved" as well: then the old ones are still there
        onSaved: { there.reload(); st.unsaved = there.text() !== text(); if (!st.unsaved) st.disk = text().trim() }
        onSaveFailed: st.unsaved = true
    }
    FileView { id: there; path: evFile.path; preload: false; blockAllReads: true; printErrors: false }
    property bool unsaved: false
    property string disk: ""               // what lies in the file as far as we know
    Timer { interval: 10000; repeat: true; running: st.unsaved && !st.broken; onTriggered: st._save() }      // until there is room again
    // what the file says, and what is not in it yet. The lists know an event by its id; "9:05" is 09:05
    function _list(l) { return Logic.named(l.filter(function(e) { return e && Logic.parseDay(e.date) }).map(function(e) { if (/^\d:/.test(e.time)) e.time = "0" + e.time; return e }), "title") }
    function _read(t) {
        try {
            t = t.trim() || "[]"; var l = JSON.parse(t); if (!Array.isArray(l)) throw 0
            var good = _list(l), all = Logic.merge(_list(JSON.parse(disk || "[]")), events, good)
            unsaved = JSON.stringify(all) !== JSON.stringify(good); events = all; broken = l.length !== good.length; disk = t
        } catch (x) { broken = true }
    }
    function _write(l) { if (broken) return false; events = l; _save(); return true }
    function _save() {
        evFile.waitForJob(); there.reload(); var on = there.text().trim(); if (on && on !== disk) _read(on)        // changed from outside, and not read yet
        if (broken) { unsaved = true; return }
        var t = JSON.stringify(events, null, 2) + "\n"; evFile.setText(t === evFile.text() ? t + "\n" : t)      // the same words again: it would not even try
    }
    function newId() { return Date.now().toString(36) + (serial++) }
    // adds the event, or replaces the one with the same id
    function put(e) {
        if (!e.id) e.id = newId()
        // sooner than its own reminder: remind when it starts. One that repeats does so on this day, and keeps it for the next time
        var d = Logic.parseDay(e.date), m = Logic.minutes(e.time), now = Date.now(), at = d && m >= 0 && e.remind > 0 ? Logic.moment(d, m) : 0, late = at > now && at - e.remind * 60000 <= now
        if (late && !e.repeat) e.remind = 0
        e.late = late && e.repeat ? Logic.dayKey(d) : undefined
        if (!reminding && e.remind >= 0) { seen = now; save() }       // nobody looked at the clock until now: what is over is not told any more
        var i = events.findIndex(function(x) { return x.id === e.id }), l = events.slice()
        if (i >= 0) l[i] = Object.assign({}, l[i], e); else l.push(e)
        return _write(l)
    }
    function remove(e) { return _write(events.filter(function(x) { return x !== e && !(e.id && x.id === e.id) })) }
    function on(day) { return Logic.eventsOn(events, day) }

    // ── state on disk ──
    property double seen: Date.now()       // reminders up to here have been given
    property var timers: []                // [{id, kind: timer|alarm|focus|break, label, end, total, left (paused), round}]
    property double watchSince: 0          // stopwatch: running since, plus what it had before
    property double watchHeld: 0
    property bool ready: false
    FileView {
        id: tmFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/selene/almanac.json"
        printErrors: false; atomicWrites: true
        onLoaded: { try { var s = JSON.parse(text()); st.timers = s.timers || []; st.watchSince = s.since || 0; st.watchHeld = s.held || 0; st.seen = Math.max(Date.now() - 6 * 3600000, Math.min(Date.now(), s.seen || Date.now())) } catch (x) {} st.ready = true; st.tick() }
        onLoadFailed: st.ready = true
    }
    function save() { if (ready) tmFile.setText(JSON.stringify({ timers: timers, since: watchSince, held: watchHeld, seen: seen })) }

    // ── reminders ──
    readonly property bool reminding: events.some(function(e) { return e.remind >= 0 })
    Timer {
        interval: 15000; repeat: true; triggeredOnStart: true; running: st.ready && st.reminding
        onTriggered: {
            var now = Date.now(), due = Logic.reminders(st.events, st.seen, now)
            st.seen = now
            if (due.length) st.save()
            Logic.gathered(due, now).forEach(function(r) {
                var min = Math.round((r.at - now) / 60000), say = Math.abs(min) < 1 ? Config.t("almanac.now") : min > 0 ? Config.t("almanac.inTime").replace("%1", st.span(min)) : Config.t("almanac.ago").replace("%1", st.span(-min))
                if (r.missed) say = min < 0 ? Config.t("almanac.missedLast").replace("%1", r.missed).replace("%2", st.span(-min).replace(/ /g, "\u00a0")) : Config.t(r.missed === 1 ? "almanac.alsoMissedOnce" : "almanac.alsoMissed").replace("%1", say).replace("%2", r.missed)
                st.toast(r.event.title, say, "reminder", null)
            })
        }
    }
    Timer { interval: 600000; repeat: true; running: st.reminding; onTriggered: st.save() }
    function span(min) { return min < 60 ? min + " min" : min < 1440 ? Math.floor(min / 60) + " h" + (min % 60 ? " " + min % 60 : "") : Math.round(min / 1440) + " " + Config.t(min < 2160 ? "almanac.day" : "almanac.days") }

    // ── timers ──
    property double now: Date.now()
    readonly property var running: timers.filter(function(t) { return !t.left })
    readonly property var next: running.reduce(function(a, t) { return !a || t.end < a.end ? t : a }, null)
    readonly property real nextFrac: next ? Math.max(0, Math.min(1, (next.end - now) / next.total)) : 0
    readonly property bool focusing: running.some(function(t) { return t.kind === "focus" })
    readonly property bool watching: watchSince > 0
    readonly property double watchMs: watchHeld + (watching ? Math.max(0, now - watchSince) : 0)
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: st.running.length > 0 || st.watching; onTriggered: st.tick() }
    function left(t) { return t.left || Math.max(0, t.end - now) }
    function clock(ms) { return Logic.clock(ms) }
    function tick() {
        now = Date.now()
        var done = timers.filter(function(t) { return !t.left && t.end <= now })
        if (!done.length) return
        timers = timers.filter(function(t) { return done.indexOf(t) < 0 })
        done.forEach(_ended); save()
    }
    function _start(kind, label, ms, round) { now = Date.now(); timers = timers.concat([{ id: newId(), kind: kind, label: label, end: now + ms, total: ms, round: round || 0 }]); save() }
    // "25 tea", "1h30", "7:30 wake up"; false when it is neither
    function startText(text) {
        var r = Logic.parseTimer(text, Date.now()); if (!r) return false
        _start(r.at ? "alarm" : "timer", r.label, r.at ? r.at - Date.now() : r.ms); return true
    }
    function cancel(t) { timers = timers.filter(function(x) { return x.id !== t.id }); save() }
    function pause(t) {
        now = Date.now()
        timers = timers.map(function(x) { if (x.id !== t.id) return x; var c = Object.assign({}, x); if (c.left) { c.end = now + c.left; c.left = 0 } else c.left = Math.max(1, c.end - now); return c }); save()
    }
    function toggleWatch() { now = Date.now(); if (watching) { watchHeld += now - watchSince; watchSince = 0 } else watchSince = now; save() }
    function resetWatch() { watchHeld = 0; watchSince = 0; save() }

    // ── focus: work, short break, … and a long break after every fourth ──
    readonly property var session: timers.find(function(t) { return t.kind === "focus" || t.kind === "break" }) || null
    function toggleFocus() { if (session) cancel(session); else _start("focus", "", Config.focusMin * 60000, 1) }
    function _ended(t) {
        if (t.kind === "focus") {
            var long = t.round % 4 === 0, m = long ? Config.focusBreakMin * 3 : Config.focusBreakMin
            _start("break", "", m * 60000, t.round); toast(Config.t("almanac.breakNow"), Config.t("almanac.minutes").replace("%1", m), "note", null, true); chime(t.id, 1)
        } else if (t.kind === "break") {
            _start("focus", "", Config.focusMin * 60000, t.round + 1); toast(Config.t("almanac.focusNow"), Config.t("almanac.minutes").replace("%1", Config.focusMin), "note", null, true); chime(t.id, 1)
        } else {
            var late = Date.now() - t.end > 60000
            toast(t.label || Config.t(t.kind === "alarm" ? "almanac.alarm" : "almanac.timerDone"), late ? Config.t("almanac.missed").replace("%1", Config.hm(t.end)) : Config.hm(Date.now()), "reminder", late ? null : t, !late)
            if (!late) chime(t.id, t.kind === "alarm" ? 26 : 5)
        }
    }

    // ── toasts and sound ──
    // rings: a sound of its own is on its way, the card itself comes without one.
    // ring: the timer that ended adds "Stop" and "5 more minutes", and the sound lasts until that card is
    // answered. Each has its own process: a second alarm must not silence the first, nor the reverse.
    property var ringing: ({})                  // timer id → chimes left
    function toast(title, body, kind, ring, rings) {
        var a = ["notify-send", "-a", "Selene", "-h", "string:category:x-selene." + kind].concat(rings ? ["-h", "boolean:suppress-sound:true"] : [])
        if (ring) bell.createObject(st, { snooze: ring, command: a.concat(["-A", "stop=" + Config.t("almanac.stop"), "-A", "more=" + Config.t("almanac.more"), "--", title, body]) })
        else Quickshell.execDetached(a.concat(["--", title, body]))
    }
    Component { id: bell
        Process {
            id: card
            property var snooze: null
            running: true
            stdout: StdioCollector { onStreamFinished: if (text.trim() === "more") st._start("timer", card.snooze.label, 300000) }
            onExited: { delete st.ringing[card.snooze.id]; card.destroy(1000) }
        }
    }
    function chime(id, times) { ringing[id] = times; if (!ringer.running) ringer.start() }
    Timer {
        id: ringer
        interval: 4000; repeat: true; triggeredOnStart: true
        onTriggered: {
            var any = false; for (var k in st.ringing) { if (st.ringing[k]-- > 0) any = true; else delete st.ringing[k] }
            if (!any) { stop(); return }
            Quickshell.execDetached(["pw-play", "--volume", String(Math.max(0.5, Config.uiSoundVolume)), Sounds.pathFor("reminder")]) }
    }

    // ── the sky, a year ahead; worked out again each day ──
    property string skyDay: ""
    property var sky: []
    function readSky() {
        var d = new Date(), k = Logic.dayKey(d) + " " + SkyData.lat + " " + SkyData.lon; if (k === skyDay) return       // of that day at that place
        skyDay = k; d.setHours(0, 0, 0, 0)
        sky = Logic.skyEvents(d.getTime(), d.getTime() + 420 * 86400000).map(function(e) { e.here = e.kind === "meteors" || seenHere(e); return e })
    }
    // from the weather location: the Moon is up exactly when the Sun is down during a lunar eclipse;
    // for a solar one, do the two discs ever touch while the Sun is up?
    function seenHere(e) {
        function at(ms) {
            var t = new Date(ms), d = SkyData.dayNumber(t), ut = t.getUTCHours() + t.getUTCMinutes() / 60 + t.getUTCSeconds() / 3600, l = SkyData.lstDeg(d, ut), s = SkyData.sunPos(d), m = SkyData.moonPos(d, s)
            return { s: SkyData.eqToHoriz(s.ra, s.dec, l), m: SkyData.eqToHoriz(m.ra, m.dec, l) }
        }
        if (e.kind === "lunar") return at(e.ms).s.alt < 0
        for (var i = -36; i <= 36; i++) {
            var p = at(e.ms + i * 300000); if (p.s.alt < 0) continue
            var R = Math.PI / 180, ma = p.m.alt - 0.95 * Math.cos(p.m.alt * R), dx = (((p.m.az - p.s.az + 540) % 360) - 180) * Math.cos(p.s.alt * R), dy = ma - p.s.alt
            if (dx * dx + dy * dy < 0.25) return true
        }
        return false
    }
    function skyOn(day) { var k = Logic.dayKey(day); return sky.filter(function(e) { return Logic.dayKey(new Date(e.ms)) === k }) }
    function skyName(e) { return e.kind === "meteors" ? Config.t("sky.shower-" + e.type) : Config.t("sky." + e.kind + "-" + e.type) }

    IpcHandler {
        target: "almanac"
        function timer(text: string): string { return st.startText(text) ? "ok" : "not understood" }
        function focus(): string { st.toggleFocus(); return st.session ? "on" : "off" }
        function stopwatch(): void { st.toggleWatch() }
        // "14:30 Dentist" on "2026-12-30" (or "" for today)
        function add(day: string, text: string): string { var d = day ? Logic.parseDay(day) : new Date(), e = Logic.parseEvent(text); return d && e.title && st.put({ date: Logic.dayKey(d), time: e.time, title: e.title, category: "personal", repeat: "", remind: e.time ? 10 : -1 }) ? "ok" : "not understood" }
        function state(): string { st.readSky(); return JSON.stringify({ events: st.events.length, broken: st.broken, timers: st.timers.map(function(t) { return [t.kind, t.label, Math.round(st.left(t) / 1000)] }), watch: Math.round(st.watchMs / 1000), eclipses: st.sky.filter(function(e) { return e.kind !== "meteors" }).map(function(e) { return new Date(e.ms).toISOString().slice(0, 16) + " " + e.kind + " " + e.here }) }) }
    }
}
