#!/usr/bin/env bash
# Checks scripts/telemetry.sh, the figures of the Astrolabe: valid lines, a list of what is busy NOW,
# sorting that changes at once through its input, no racing when nobody writes to it.
set -u
cd "$(dirname "$0")" || exit 1
bad=0; say() { if [ "$1" = 1 ]; then echo "  ok    $2"; else echo "  FAULT $2"; bad=1; fi; }
tmp=$(mktemp -d); trap 'kill $busy $feed $far 2>/dev/null; rm -rf "$tmp"' EXIT
busy=""; feed=""; far=""

# a program of our own that keeps one core busy; its name is this run's alone (15 letters is all the kernel keeps)
me=selbusy$$; cp "$(command -v bash)" "$tmp/$me"
taskset -c 1 "$tmp/$me" -c 'while :; do :; done' & busy=$!
ticks() { awk '{ sub(/^.*\) /, ""); print $12 + $13 }' "/proc/$busy/stat"; }      # what it really got: on a full PC that is less than a core

# beside it: the same while a network drive does not answer
mkdir "$tmp/bin"; printf '#!/bin/sh\necho "$*" >> "%s/asked"\ncase " $* " in *" -l "*) exec /usr/bin/df "$@" ;; esac\nexec sleep 60\n' "$tmp" > "$tmp/bin/df"; chmod +x "$tmp/bin/df"
PATH="$tmp/bin:$PATH" bash ./telemetry.sh 0.5 cpu < /dev/null > "$tmp/far" 2>>"$tmp/err" & far=$!

mkfifo "$tmp/in"
bash ./telemetry.sh 0.5 cpu < "$tmp/in" > "$tmp/out" 2>"$tmp/err" & feed=$!
exec 7> "$tmp/in"
c0=$(ticks); t0=$(date +%s%N)
sleep 3.2
before=$(wc -l < "$tmp/out")
fresh() { local n i; n=$(wc -l < "$tmp/out"); for i in $(seq 100); do [ "$(wc -l < "$tmp/out")" -gt "$n" ] && return; sleep 0.02; done; }      # just after a line: an order that meets the next one is answered by that
fresh; asked=$(wc -l < "$tmp/out"); echo mem >&7; sleep 0.35
after=$(wc -l < "$tmp/out"); tail -n 1 "$tmp/out" > "$tmp/mem"
fresh; echo cpu >&7; sleep 0.35; tail -n 1 "$tmp/out" > "$tmp/cpu"
exec 7>&-                                   # nobody writes any more
real=$(( ($(ticks) - c0) * 1000000000 * 1000 / $(getconf CLK_TCK) / ($(date +%s%N) - t0) ))      # thousandths of a core
sleep 0.2; a=$(wc -l < "$tmp/out"); sleep 2; b=$(wc -l < "$tmp/out")
kill "$feed" "$far" 2>/dev/null; wait "$feed" "$far" 2>/dev/null; feed=""; far=""

python3 -I - "$tmp" "$before" "$asked" "$after" "$a" "$b" "$real" "$me" <<'P' && py=1 || py=0
import json, os, sys
d, before, asked, after, a, b, real = sys.argv[1], *map(int, sys.argv[2:8]); me = sys.argv[8]
bad = 0
def say(ok, what):
    global bad
    print("  ok   " if ok else "  FAULT", what); bad |= not ok
raw = open(d + "/out").read().splitlines()
try: rows = [json.loads(x) for x in raw]
except ValueError as e: print("  FAULT a line is not JSON:", e); sys.exit(1)
cores = len(rows[0]["cores"]); one = 100 / cores
say(4 <= before <= 8, f"about two lines a second ({before} in 3.2 s)")
def mine(r): return next((p["pct"] for p in r["top"] if p["name"] == me), 0)
say(rows[0]["top"] and any(isinstance(p["pct"], float) for r in rows for p in r["top"]), "the first line has a list, with a decimal")
mean = [mine(r) for r in rows if r.get("top_by", "cpu") == "cpu"]; late = [r for r in rows if r.get("top_by", "cpu") == "cpu"][-1]
shown, due = sum(mean) / len(mean), one * real / 1000
say(real > 100 and abs(shown - due) < one * 0.25, f"a busy program shows as its share of the PC ({shown:.1f} %, it had {due:.1f} %)")
r = rows[0]; mean = sum(c["util"] for c in r["cores"]) / cores
say(max(c["util"] for c in r["cores"]) >= 80, "the first line is about now, not about the time since the start")
C = [r for r in rows if r.get("top_by", "cpu") == "cpu"]      # the mean of all lines: a single one is a moment in which the load may just be changing
total = sum(p["pct"] for r in C for p in r["top"]) / len(C); whole = sum(c["util"] for r in C for c in r["cores"]) / cores / len(C)
say(total <= whole + 6, f"the list ({total:.1f} %) fits the whole ({whole:.1f} %)")
m, c = json.load(open(d + "/mem")), json.load(open(d + "/cpu"))
say(m.get("top_by") == "mem" and after > asked, "a new order arrives at once: memory")
extra = [x for x in rows if x.get("again") is True]
v = [p["pct"] for p in m["top"]]; say(v == sorted(v, reverse=True) and v[0] > 0, "sorted by memory")
say(c.get("top_by") == "cpu", "and back: CPU")
say([x["top_by"] for x in extra] == ["mem", "cpu"], "the extra lines say so (no point in the small graphs)")
say(all(isinstance(t["c"], int) and 0 < t["c"] < 130 and t["name"] for r in rows for t in r["temps"]), "temperatures: " + ", ".join(f"{t['name']} {t['c']}" for t in late["temps"]))
say(2 <= b - a <= 6, f"no racing when nobody writes ({b - a} lines in 2 s)")
say(len(late["top"]) >= 10, "ten programs, also on a quiet PC")
far, df = [json.loads(x) for x in open(d + "/far").read().splitlines()], open(d + "/asked").read().splitlines()
say(far and all(r["storage"] for r in far) and len([x for x in df if " -l " not in x]) == 1, f"a network drive that is gone: asked once, the PC's own are shown ({len(far)} lines)")
sys.exit(bad)
P
[ "$py" = 1 ] || bad=1
[ -s "$tmp/err" ] && { echo "  FAULT it complained:"; head -3 "$tmp/err"; bad=1; }
[ "$bad" = 0 ] && echo "all good" || exit 1
