#!/usr/bin/env bash
# selene-check.sh - every automatic check in one go; exit 0 only when all pass.
#   selene-check.sh            files compile, recording, brightness, art, doctor, cost at rest (~15 s)
#   selene-check.sh --compile  only the QML compile check (before a reload)
#   selene-check.sh --live     also opens and closes every panel twice on your screen (~50 s more)
#                              and watches for errors, crashes and growing memory
# --live never touches the lock or the colour picker, and refuses while something is fullscreen.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
log="${XDG_RUNTIME_DIR:-/tmp}/selene-reload.log"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
fails=0
pass() { printf '  ● %s\n' "$*"; }
fail() { printf '  ✗ %s\n' "$*"; fails=$((fails+1)); }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

compile() {
  local out="$t/compile.log" p x f; : > "$out"
  # shell.qml itself cannot be loaded here (it would open a second shell), so check that every
  # Selene type it names is in the root qmldir or folder
  for x in $(sed 's://.*$::' shell.qml | grep -oE '\b[A-Z][A-Za-z]+\b' | sort -u); do
    f="$(ls "$x.qml" "overlays/$x.qml" "bar/$x.qml" 2>/dev/null | head -1)"; [ -n "$f" ] || continue
    grep -qE "^(singleton )?$x " qmldir || [ -f "$x.qml" ] || { echo "shell.qml uses $x, which is missing from qmldir"; return 1; }
  done
  SELENE_FILES="$(ls *.qml bar/*.qml overlays/*.qml overlays/*/*.qml | grep -v '^dev-\|^shell.qml')" \
    qs -p dev-compilecheck.qml -n > "$out" 2>&1 < /dev/null & p=$!
  # quickshell ignores Qt.exit(), so stop it ourselves once it has answered
  for _ in $(seq 300); do
    grep -qE 'COMPILE|caused by' "$out" && break
    kill -0 $p 2>/dev/null || break
    sleep 0.1
  done
  sleep 0.1; kill $p 2>/dev/null; wait $p 2>/dev/null
  if grep -q 'COMPILE OK' "$out"; then plain < "$out" | sed -n 's/.*COMPILE OK //p'
  else sleep 0.3; plain < "$out" | grep -E -A3 'COMPILE|caused by' | tail -5; return 1; fi   # the last line is the real cause
}
if [ "${1:-}" = "--compile" ]; then
  if r="$(compile)"; then pass "compiles: $r"; exit 0; else fail "compile: $r"; exit 1; fi
fi

echo "══ Files and scripts ══"
# independent of each other, so side by side
names=(); run() { local n="$1"; shift; names+=("$n"); { "$@" > "$t/$n" 2>&1; echo $? > "$t/$n.rc"; } & }
run compile    compile
run recording  bash scripts/check-record.sh
run is-game    bash scripts/check-is-game.sh
run brightness bash scripts/check-brightness.sh
run laptop     bash scripts/check-laptop.sh
run notifications bash scripts/check-notif.sh
run sun bash scripts/check-sun.sh
run almanac bash scripts/check-almanac.sh
run orbit bash scripts/check-orbit.sh
run watch bash scripts/check-watch.sh
run start bash scripts/check-run.sh
run install bash scripts/check-install.sh
run plugins bash scripts/check-plugins.sh
run shortcuts bash scripts/check-rebind.sh
run programs bash scripts/check-program.sh
run drives bash scripts/check-drives.sh
run steam bash scripts/check-steam.sh
run screens bash scripts/check-screens.sh
run hypr-options bash scripts/check-hypr-options.sh
run plain-text python3 scripts/check-plain-text.py
run uniform python3 scripts/check-uniform.py
run shaders python3 scripts/check-shaders.py
run names python3 scripts/check-names.py
run words python3 scripts/check-words.py
run docs python3 scripts/check-docs.py
run lists bash scripts/check-lists.sh
run paint bash scripts/check-paint.sh
run night-kit bash scripts/check-night-kit.sh
run settings bash scripts/check-settings.sh
run capture bash scripts/check-capture.sh
run battery bash scripts/check-history.sh
run low-battery bash scripts/check-battery.sh
run search bash scripts/check-search.sh
run files bash scripts/check-files.sh
run calc bash scripts/check-calc.sh
run sound bash scripts/check-sound.sh
run seats bash scripts/check-seats.sh
run telemetry bash scripts/check-telemetry.sh
run clipboard bash scripts/check-clip.sh
run settings-index python3 scripts/settings-index.py --check
run dial-art     python3 scripts/check-dial-assets.py
run engraved-art python3 scripts/check-engraved-assets.py
run pointer    python3 scripts/check-pointer.py
run trail      bash scripts/check-trail.sh
run doctor     bash scripts/selene-doctor.sh
wait
for n in "${names[@]}"; do
  if [ "$(cat "$t/$n.rc")" = 0 ]; then pass "$n"; else fail "$n"; plain < "$t/$n" | grep -iE 'fail|error|✗|caused|COMPILE' | head -6 | sed 's/^/      /'; fi
done

shell() { timeout 3 qs -c selene list -j 2>/dev/null | jq -r '.[0].pid // empty'; }      # by name it is not found after a crash: it goes on as "quickshell"
pid="$(shell)"
if [ -z "$pid" ] || ! timeout 3 qs ipc -c selene call sleeptimer state >/dev/null 2>&1; then
  echo "  ○ Selene is not running - skipped the running-shell checks"
  [ $fails = 0 ]; exit
fi
ticks() { awk '{ sub(/^.*\) /, ""); print $12 + $13 }' "/proc/$pid/stat"; }
rss()   { awk '/^VmRSS/ { print int($2 / 1024) }' "/proc/$pid/status"; }

echo "══ Cost at rest ══"
# a moving pointer (cursor trail) or an open panel is not rest: take the calmest of three looks
best=9999
for _ in 1 2 3; do a=$(ticks); sleep 3; b=$(ticks); d=$(( (b - a) * 1000 / 3 / $(getconf CLK_TCK) )); [ $d -lt $best ] && best=$d; done
pct="$((best / 10)).$((best % 10))% of one core"
if [ $best -le 130 ]; then pass "$pct"; else fail "$pct (limit 13%): something is animating that nobody can see"; fi

if [ "${1:-}" = "--live" ]; then
  echo "══ Every panel, live ══"
  if hyprctl clients -j | jq -e 'any(.[]; .fullscreen > 0)' >/dev/null; then
    fail "something is fullscreen - not popping panels over it"
  else
    ipc() { timeout 3 qs ipc -c selene call "$@" >/dev/null 2>&1; }
    lines=$(wc -l < "$log" 2>/dev/null || echo 0)
    round() { for p in launcher console calendar overview power settings shortcuts vision clipboard sigils astrolabe skychart meteore journal switcher; do
        ipc $p toggle || fail "$p does not answer"; sleep 0.9; ipc $p toggle; sleep 0.6; done; }
    round; sleep 1; m1=$(rss)          # the first round loads pictures; only growth after it counts
    round; sleep 1; m2=$(rss)
    if [ "$(shell)" = "$pid" ]; then pass "no crash"; else fail "the shell restarted during the pass"; fi
    errs="$(tail -n +$((lines + 1)) "$log" 2>/dev/null | plain | grep -E 'ERROR|TypeError|ReferenceError|Binding loop' | sort | uniq -c | head -8)"
    if [ -z "$errs" ]; then pass "no errors in the log"; else fail "errors in the log:"; echo "$errs"; fi
    if [ $((m2 - m1)) -le 40 ]; then pass "memory steady (${m1} → ${m2} MB)"; else fail "memory grew ${m1} → ${m2} MB"; fi
  fi
fi

echo
if [ $fails = 0 ]; then echo "✓ all good"; else echo "✗ $fails failed"; exit 1; fi
