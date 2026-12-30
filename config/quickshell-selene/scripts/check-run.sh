#!/usr/bin/env bash
# check-run.sh - selene-run.sh (a shell that Hyprland threw out starts again, any other end stays an end, and behind a locked screen hyprlock
# takes its place) and selene-reload.sh against a shell that hangs. With stand-ins for qs, hyprctl, hyprlock, pgrep, pkill and notify-send and
# a runtime folder of its own for each case: nothing here reaches the real ones.
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
t=$(mktemp -d); trap 'kill -9 $(cat "$t"/*/pid 2>/dev/null) 2>/dev/null; rm -rf "$t"' EXIT
bad=0; ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
mkdir "$t/bin"
cat > "$t/bin/qs" <<'Q'
#!/bin/bash
case " $* " in
  *" list "*) [ -s "$D/pid" ] && kill -0 "$(cat "$D/pid")" 2>/dev/null && printf 'Instance abc:\n  Process ID: %s\n' "$(cat "$D/pid")"; exit 0 ;;
  *" kill "*) echo "$*" >> "$D/asked"; exec sleep 60 ;;                       # a shell that hangs never answers
esac
echo "$QSG_RENDER_LOOP${HL_INITIAL_WORKSPACE_TOKEN:+ token} $*" >> "$D/starts"; n=$(wc -l < "$D/starts"); c=$(cut -d' ' -f$n <<<"$CODES"); exit "${c:-0}"
Q
cat > "$t/bin/hyprctl" <<'H'
#!/bin/bash
[ "$1" = eval ] && { echo "$2" >> "$D/started"; echo ok; exit 0; }
[ -z "$GONE" ] || exit 1
case "$*" in *locked) cat "$D/locked" ;; esac
H
cat > "$t/bin/hyprlock" <<'L'
#!/bin/bash
echo "$*" >> "$D/plain"; sleep 0.3; [ -z "$CRASH" ] || exit 139
echo '{ "locked": false }' > "$D/locked"                                     # the right password
L
printf '#!/bin/bash\n[ -s "$D/stands" ] && cat "$D/stands"\n' > "$t/bin/pgrep"
printf '#!/bin/bash\necho "$*" >> "$D/pkilled"\n' > "$t/bin/pkill"
printf '#!/bin/bash\n:\n' > "$t/bin/notify-send"
chmod +x "$t"/bin/*; export PATH="$t/bin:$PATH"
runs=1; go() { local n=$1; shift; runs=$((runs + 1)); mkdir -p "$t/$n"; (env D="$t/$n" XDG_RUNTIME_DIR="$t/$n" "$@" bash ./selene-run.sh > "$t/$n/log" 2>&1; echo $? > "$t/$n/code") & }
behind() { mkdir "$t/$1"; touch "$t/$1/selene-locked"; echo "{ \"locked\": ${OPEN:-true} }" > "$t/$1/locked"; }      # the screen is locked, and the mark is there
is() { ok "$1" "$(wc -l < "$t/$2/starts") starts, ends with $(cat "$t/$2/code")" "$3"; }
go cut   HL_INITIAL_WORKSPACE_TOKEN=x SELENE_YOUNG=0 CODES="255 0"
go twice SELENE_YOUNG=0 CODES="255 255 143"
go often SELENE_YOUNG=0 CODES="255 255 255 255 255 255"
go ended SELENE_YOUNG=0 CODES="143 0"
go asked SELENE_YOUNG=0 CODES="0 0"
go young CODES="255 0"
go over  SELENE_YOUNG=0 GONE=1 CODES="255 0"

# the same ends behind a locked screen
behind plain; go plain CODES="137"
behind third; go third SELENE_YOUNG=0 CODES="255 255 255 255"
behind crash; go crash CRASH=1 HOME="$t/nobody" CODES="143"
behind there; sleep 60 & echo $! > "$t/there/pid"; go there CODES="0"
behind mute;  go mute  GONE=1 CODES="255"
OPEN=false behind stale; go stale CODES="137"
behind called; (sleep 2; echo '{ "locked": false }' > "$t/called/locked") & echo $! > "$t/called/stands"; go called CODES="137"
behind busy; flock -o "$t/busy/selene-reload.lock" bash -c 'sleep 2; sleep 60 & echo $! > "$0/pid"' "$t/busy" & go busy CODES="0"
behind both;  go both CODES="137"; D="$t/both" XDG_RUNTIME_DIR="$t/both" CODES="0 0" bash ./selene-run.sh > /dev/null 2>&1 &
mkdir "$t/few"; for p in bash wc cut; do ln -s "$(command -v $p)" "$t/few/"; done; ln -s "$t/bin/qs" "$t/few/"
behind bare;  go bare PATH="$t/few" CODES="137"                              # a PC without hyprlock

# a restart while the shell hangs: a program called quickshell that ends for nobody
mkdir "$t/hang" "$t/hang/run"; cp "$(command -v sleep)" "$t/hang/quickshell"; "$t/hang/quickshell" 90 & echo $! > "$t/hang/pid"
(D="$t/hang" XDG_RUNTIME_DIR="$t/hang/run" timeout 25 bash ./selene-reload.sh; echo $? > "$t/hang/code") > "$t/hang/log" 2>&1 &
sleep 0.5; D="$t/hang" XDG_RUNTIME_DIR="$t/hang/run" timeout 5 bash ./selene-reload.sh; ok "a second press during a restart does nothing" "$?, $(wc -l < "$t/hang/asked") asked" "75, 1 asked"
for _ in $(seq 300); do [ "$(ls "$t"/*/code 2>/dev/null | wc -l)" = $runs ] && break; sleep 0.1; done
is "Hyprland cut the connection: it starts again"       cut   "2 starts, ends with 0"
is "twice"                                              twice "3 starts, ends with 143"
is "again and again: it stays down after the third"     often "4 starts, ends with 255"
is "ended by somebody"                                  ended "1 starts, ends with 143"
is "ended by the restart"                               asked "1 starts, ends with 0"
is "it cannot start, or crashes at once"                young "1 starts, ends with 255"
is "the session is over"                                over  "1 starts, ends with 255"
lk() { ok "$1" "$(cat "$t/$2/plain" 2>/dev/null | wc -l) times, mark $([ -e "$t/$2/selene-locked" ] && echo there || echo gone), ends with $(cat "$t/$2/code")" "$3"; }
lk "the shell is gone behind the lock: hyprlock, and the mark goes with the password" plain "1 times, mark gone, ends with 137"
lk "thrown out again and again behind the lock"           third "1 times, mark gone, ends with 255"
lk "hyprlock crashes: three times, and it stays locked"   crash "3 times, mark there, ends with 143"
lk "a shell is there again: no hyprlock"                  there "0 times, mark there, ends with 0"
lk "Hyprland does not answer: no hyprlock, mark stays"    mute  "0 times, mark there, ends with 255"
lk "a mark left behind, nothing is locked: it goes"       stale "0 times, mark gone, ends with 137"
lk "the shell had called hyprlock itself: no second one"  called "0 times, mark gone, ends with 137"
lk "a restart is at work: it brings its own shell"        busy  "0 times, mark there, ends with 0"
lk "two start scripts give up: one hyprlock"              both  "1 times, mark gone, ends with 137"
lk "without hyprlock on the PC all stays as it was"       bare  "0 times, mark there, ends with 137"
cv() { ok "$1" "$(grep -o 'delay = [a-z0-9_]*' "$t/$2/started" 2>/dev/null | cut -d' ' -f3 | uniq | tr '\n' ' ')" "$3"; }      # lock-cover.sh
cv "no window is seen while hyprlock comes up, and the value from before is back at the end" plain "0 selene_late "
cv "a new shell looks after that itself"                  there ""
cv "a screen that stays shut stays covered"               crash "0 "
cv "never without a lock"                                 stale "selene_late "
ok "without settings of its own hyprlock takes those it came with" "$(sort -u "$t/crash/plain")" "--config /usr/share/hypr/hyprlock.conf"
ok "nothing was locked: hyprlock was never asked" "$(cat "$t"/{cut,twice,often,ended,asked,young,over}/plain 2>/dev/null | wc -l)" 0
ok "with the smooth way of drawing, and never a second one" "$(sort -u "$t/cut/starts")" "threaded -c selene -n"
ok "a shell that hangs is gone after a restart" "$(kill -0 "$(cat "$t/hang/pid")" 2>/dev/null && echo there || echo gone)" gone
ok "and one is started, through selene-run.sh"  "$(wc -l < "$t/hang/started") $(grep -o 'selene-run.sh' "$t/hang/started")" "1 selene-run.sh"
bash -c "$(sed "s/.*\[\[//; s/\]\].*//; s/>.*//" "$t/hang/started" | sed 's/^exec bash /test -f /')"; ok "its place is right" $? 0
exit $bad
