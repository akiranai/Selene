#!/usr/bin/env bash
# check-almanac.sh - almanac-logic.js: dates, repeats, reminders, timers, eclipses.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
TZ=Europe/Paris bash scripts/js-check.sh almanac-logic.js <<'J'
function D(y, m, d, h, mi) { return new Date(y, m - 1, d, h || 0, mi || 0) }
function on(date, repeat, day) { return occursOn({ date: date, repeat: repeat }, day) }
is("a day stays that day", dayKey(parseDay("2026-12-30")), "2026-12-30")
is("no such day", [parseDay("2026-02-30"), parseDay("soon")], [null, null])
is("once means once", [on("2026-12-30", "", D(2026, 12, 30)), on("2026-12-30", "", D(2027, 12, 30))], [true, false])
is("weekly, also across the clock change", [on("2026-03-23", "week", D(2026, 3, 30)), on("2026-03-23", "week", D(2026, 3, 31)), on("2026-03-23", "week", D(2026, 3, 16))], [true, false, false])
is("the 31st in a short month", [on("2026-01-31", "month", D(2026, 2, 28)), on("2026-01-31", "month", D(2026, 3, 31)), on("2026-01-31", "month", D(2026, 3, 28))], [true, true, false])
is("a leap day birthday", [on("2024-02-29", "year", D(2026, 2, 28)), on("2024-02-29", "year", D(2028, 2, 29)), on("2024-02-29", "year", D(2028, 2, 28))], [true, true, false])
is("reads a time anywhere", ["14:30 Dentist", "Dentiste 14h30", "Train 18h", "Dinner at 7pm", "7:15 am run", "Buy 3 apples", "Appel à 9:05 maman"].map(parseEvent),
   [{ time: "14:30", title: "Dentist" }, { time: "14:30", title: "Dentiste" }, { time: "18:00", title: "Train" }, { time: "19:00", title: "Dinner" }, { time: "07:15", title: "run" }, { time: "", title: "Buy 3 apples" }, { time: "09:05", title: "Appel maman" }])
is("an impossible time is text", parseEvent("25:99 odd"), { time: "", title: "25:99 odd" })
var now = D(2026, 12, 25, 18, 0).getTime()
is("countdowns", ["25", "10 tea", "1h30 bread", "90s", "2h", "5min eggs", "0", "tea", "99999"].map(function(t) { var r = parseTimer(t, now); return r && [r.ms / 1000, r.label] }),
   [[1500, ""], [600, "tea"], [5400, "bread"], [90, ""], [7200, ""], [300, "eggs"], null, null, null])
is("an alarm later today, or tomorrow", [parseTimer("19:15 oven", now).at - now, parseTimer("7:30", now).at - now], [75 * 60000, 13.5 * 3600000])
is("the clock", [clock(61000), clock(3661000), clock(400), clock(-5)], ["1:01", "1:01:01", "0:01", "0:00"])
var ev = [{ date: "2026-12-26", time: "09:00", title: "a", remind: 1440 }, { date: "2026-12-20", time: "18:10", title: "b", remind: 10, repeat: "day" }, { date: "2026-12-25", time: "18:00", title: "c", remind: -1 }, { date: "2026-12-26", time: "", title: "d", remind: 0 }]
function due(a, b) { return reminders(ev, a.getTime(), b.getTime()).map(function(r) { return r.event.title }) }
is("reminders come once, in their window", [due(D(2026, 12, 25, 17, 59), D(2026, 12, 25, 18, 0)), due(D(2026, 12, 25, 18, 0), D(2026, 12, 25, 18, 1)), due(D(2026, 12, 25, 8, 59), D(2026, 12, 25, 9, 1))], [["b"], [], ["a"]])
is("an all-day event reminds at nine", due(D(2026, 12, 26, 8, 59), D(2026, 12, 26, 9, 0)), ["d"])
function ecl(a, b) { return eclipses(a.getTime(), b.getTime()).map(function(e) { return new Date(e.ms).toISOString().slice(0, 10) + " " + e.kind + " " + e.type }) }
is("the eclipses of 2026 to 2028", ecl(D(2026, 1, 1), D(2029, 1, 2)), ["2026-02-17 solar annular", "2026-03-03 lunar total", "2026-08-12 solar total", "2026-08-28 lunar partial", "2027-02-06 solar annular", "2027-08-02 solar total",
   "2028-01-12 lunar partial", "2028-01-26 solar annular", "2028-07-06 lunar partial", "2028-07-22 solar total", "2028-12-31 lunar total"])
var t = eclipses(D(2027, 8, 1).getTime(), D(2027, 8, 3).getTime())[0]; is("2 August 2027 peaks at 10:07 UTC", Math.abs(t.ms - Date.UTC(2027, 7, 2, 10, 7)) < 4 * 60000, true)
// the moments after another method (Meeus ch. 49, checked with the examples in the book)
var q = nextFace(Date.UTC(2026, 10, 30)), want = [[3, "2026-12-01T06:08"], [0, "2026-12-09T00:51"], [1, "2026-12-17T05:42"], [2, "2026-12-24T01:28"], [3, "2026-12-30T18:59"], [0, "2027-01-07T20:24"], [1, "2027-01-15T20:34"], [2, "2027-01-22T12:17"], [3, "2027-01-29T10:55"]]
is("the moon's quarters, to four minutes", want.map(function(w, i) { var f = moonFace(q + i); return f.face === w[0] && Math.abs(f.ms - Date.parse(w[1] + ":00Z")) < 240000 }), want.map(function() { return true }))
is("each on its own day here", [facesIn(D(2026, 12, 5)), facesIn(D(2027, 4, 30)), facesIn(D(2026, 5, 1))], [{ 1: 3, 9: 0, 17: 1, 24: 2, 30: 3 }, { 7: 0, 14: 1, 21: 2, 28: 3 }, { 1: 2, 9: 3, 16: 0, 23: 1, 31: 2 }])
is("between them it goes on evenly", [phaseAt(moonFace(1300).ms), phaseAt(moonFace(1301).ms), phaseAt(moonFace(1302).ms - 86400000)].map(function(p) { return Math.round(p * 100) % 100 }), [0, 25, 47])
var same = [], at = { 5: "08:00", 6: "08:00", 7: "07:00" }; for (var i = 0; i < 20; i++) same.push({ date: "2026-12-26", time: at[i] || "", title: i })
is("a day's events: by time, else as written", eventsOn(same, D(2026, 12, 26)).map(function(e) { return e.title }), [0, 1, 2, 3, 4, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 7, 5, 6])
is("meteor showers around New Year", meteors(D(2026, 12, 1).getTime(), D(2027, 1, 31).getTime()).map(function(m) { return m.type }), ["geminids", "ursids", "quadrantids"])
J
