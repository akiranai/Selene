#!/usr/bin/env bash
# check-watch.sh - watch-logic.js: Claude sessions and hidden windows; scripts/claude-sessions.sh against made-up session files.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bad=0
bash scripts/js-check.sh watch-logic.js <<'J' || bad=1
function s(pid, status, at, more) { return Object.assign({ pid: pid, sessionId: "s" + pid, name: "n" + pid, cwd: "/srv/x/proj", status: status, statusUpdatedAt: at }, more || {}) }
function st(l) { return l.map(function(x) { return x.id + " " + x.state }) }
var a = sessions([s(1, "busy", 10), s(2, "idle", 20)], {}, false)
is("nothing is 'done' at the start", st(a), ["s1 busy", "s2 idle"])
var b = sessions([s(1, "idle", 30), s(2, "idle", 20)], index(a), false)
is("work that ends is done until seen", st(b), ["s1 done", "s2 idle"])
is("and stays done", st(sessions([s(1, "idle", 30), s(2, "idle", 20)], index(b), false)), ["s1 done", "s2 idle"])
is("not when you were looking", st(sessions([s(1, "idle", 30)], index(a), true)), ["s1 idle"])
is("seen", st(seen(b)), ["s1 idle", "s2 idle"])
is("busy again", st(sessions([s(1, "busy", 40)], index(b), false)), ["s1 busy"])
is("waiting comes first, then working, done, idle (newest first)", st(sessions([s(1, "idle", 5), s(2, "busy", 1), s(3, "waiting", 2), s(4, "idle", 9), s(5, "idle", 3)], { s5: "busy" }, false)), ["s3 waiting", "s2 busy", "s5 done", "s4 idle", "s1 idle"])
is("a status we do not know is idle", st(sessions([s(1, "dreaming", 1)], {}, false)), ["s1 idle"])
is("no name: the folder; the reason is kept short", [sessions([s(1, "waiting", 1, { name: "", waitingFor: "a\nb" })], {}, false)[0]].map(function(x) { return [x.name, x.why, x.folder] })[0], ["proj", "a b", "proj"])
is("broken entries are skipped", sessions([null, 3, {}, { pid: "x" }], {}, false), [])
is("counts", counts(sessions([s(1, "busy", 1), s(2, "waiting", 1), s(3, "idle", 1)], { s3: "busy" }, false)), { waiting: 1, busy: 1, done: 1, idle: 0 })
is("hidden windows", hidden([{ address: "0xab", title: "T", appId: "kitty", ws: "special:minimized" }, { address: "cd", title: "", appId: "zen", ws: "3" }, { address: "x'y", title: "", appId: "", ws: "special:magic" }, { address: "ef", title: "", appId: "zen", ws: "special" }]),
   [{ address: "ab", title: "T", app: "kitty", place: "minimized" }, { address: "ef", title: "zen", app: "zen", place: "" }])
J
# the watcher: only live sessions, only .json files, one line per change
t=$(mktemp -d); trap 'rm -rf "$t"; kill $w 2>/dev/null' EXIT
start=$(s=$(</proc/$$/stat); s=${s##*) }; set -- $s; echo "${20}")
echo "{\"pid\":$$,\"procStart\":\"$start\",\"status\":\"busy\"}" > "$t/$$.json"
echo "{\"pid\":$$,\"procStart\":\"1\",\"status\":\"old\"}" > "$t/1.json"        # the number was given to another program
echo '{"pid":999999999,"procStart":"1","status":"gone"}' > "$t/2.json"
echo secret > "$t/$$.abc.key"; echo '{broken' > "$t/3.json"
bash scripts/claude-sessions.sh "$t" 0.2 > "$t/out" & w=$!
sleep .7; sed 's/busy/idle/' "$t/$$.json" > "$t/n"; mv "$t/n" "$t/$$.json"; sleep .7
ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
ok "one line per change" "$(wc -l < "$t/out")" 2
ok "only the live session" "$(sed -n 1p "$t/out" | jq -c '[.[].status]')" '["busy"]'
ok "then its new state" "$(sed -n 2p "$t/out" | jq -c '[.[].status]')" '["idle"]'
ok "keys are never read" "$(grep -c secret "$t/out")" 0
exit $bad
