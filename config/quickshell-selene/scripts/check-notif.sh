#!/usr/bin/env bash
# check-notif.sh - the notification rules and the saved history (notif-logic.js). Sends nothing.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh notif-logic.js <<'J'
var none = ruleFor({}, "Discord"), R = withRule({}, "Discord", "mode", "quiet")
is("no rule: shown",                    showToast(none, false, false, false), true)
is("no rule: hidden by DND",            showToast(none, false, true, false), false)
is("critical passes DND and fullscreen", showToast(none, true, true, true), true)
is("name case does not matter",         ruleFor(R, "DISCORD ").mode, "quiet")
is("muted app stays muted, even critical", showToast(ruleFor(R, "discord"), true, false, false), false)
var A = ruleFor(withRule({}, "Signal", "mode", "always"), "signal")
is("allowed app passes DND",            showToast(A, false, true, false), true)
is("but not a fullscreen game",         showToast(A, false, false, true), false)
is("own duration",                      duration(ruleFor(withRule({}, "x", "secs", 3), "x"), 6000, 2), 3000)
is("usual duration is scaled",          duration(none, 6000, 1.5), 9000)
is("sticky stays sticky",               duration(ruleFor(withRule({}, "x", "secs", 3), "x"), 0, 1), 0)
is("a rule back to normal disappears",  withRule(R, "Discord", "mode", ""), {})
is("changing one rule keeps others",    Object.keys(withRule(R, "Signal", "keep", false)).sort(), ["discord", "signal"])
var day = 86400000, now = 100 * day
var E = [{ appName: "a", summary: "s", body: "b", category: "info", time: now - 1000, read: false, image: "/tmp/x.png" }, { appName: "old", summary: "", body: "", category: "info", time: now - 8 * day, read: true }]
is("a week is kept, older is dropped",  JSON.parse(toDisk(E, 7, now, 500)).length, 1)
is("pictures are not saved",            toDisk(E, 7, now, 500).indexOf("x.png"), -1)
is("0 days saves nothing",              toDisk(E, 0, now, 500), "[]")
is("old entries are not read back",     fromDisk(toDisk(E, 30, now, 500), 7, now, 500).length, 1)
is("simple markup in a body stays",     safeBody("<b>Hi</b> 3 &lt; 4<br/>x"), "<b>Hi</b> 3 &lt; 4<br/>x")
is("pictures and links in a body go",   safeBody('a<img src="http://x/y">b<a href="z">c</a><IMG src=q'), "abc")
is("a < that begins no tag is text",    safeBody("I <3 you, Bob <bob@x.y>: 3 < 4 <!-- c --><p >x</P>"), "I <3 you, Bob <bob@x.y>: 3 < 4 x")
is("plain words come out as they are",  inLines("AT&T <3 a&b=1; &lt; &#39;&amp; <b>R&D</b> <"), "AT&amp;T &lt;3 a&amp;b=1; &lt; &#39;&amp; <b>R&amp;D</b> &lt;")
is("line breaks are kept on a card",      [inLines("a  \n\n b\n"), inLines(undefined)], ["a<br/>b", ""])
is("a break written over two lines",      inLines("a<br\n/>b"), "a<br/>b")
is("no body is an empty text",          safeBody(undefined), "")
is("a damaged file is an empty history", [fromDisk("{oops", 7, now, 500), fromDisk("null", 7, now, 500)], [[], []])
J
