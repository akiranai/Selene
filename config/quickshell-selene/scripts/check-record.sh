#!/usr/bin/env bash
# check-record.sh - does scripts/record.sh leave other people's recordings alone?
# Runs it against a fake gpu-screen-recorder in a throwaway home and runtime folder, next to a
# decoy recorder Selene did not start. Nothing real is recorded, notified or stopped.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
t="$(mktemp -d)"; mkdir -p "$t/bin" "$t/home" "$t/run"
export HOME="$t/home" XDG_RUNTIME_DIR="$t/run" PATH="$t/bin:$PATH"
# the fake lives under a folder named after this test, so `pgrep -f` here can only see our own
cat > "$t/bin/gpu-screen-recorder" <<'F'
#!/usr/bin/env bash
trap 'echo closed > "${@: -1}"; exit 0' INT
trap 'exit 9' TERM
while :; do sleep 0.05; done
F
printf '#!/bin/sh\n' > "$t/bin/notify-send"
printf '#!/bin/sh\necho "[{\\"name\\":\\"DP-1\\",\\"focused\\":true}]"\n' > "$t/bin/hyprctl"
# the old script used pgrep/pkill by name: fence both to this test's processes so a red run
# can never reach a real recording
for c in pgrep pkill; do printf '#!/bin/sh\nfor a; do :; done\nset -- "$@"\nn=$#; i=0; for a; do i=$((i+1)); [ $i -lt $n ] && set -- "$@" "$a"; done; shift $n\nexec /usr/bin/%s "$@" "%s/bin/$a"\n' "$c" "$t" > "$t/bin/$c"; done
chmod +x "$t"/bin/*
bad=0; ok() { if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; bad=1; fi; }
wait_for() { for _ in $(seq 40); do eval "$1" && return 0; sleep 0.05; done; return 1; }
rec() { bash "$here/record.sh" "$@"; }
mine() { ls "$HOME"/Videos/recordings/rec-*.mp4 >/dev/null 2>&1; }

# bash starts background jobs with SIGINT ignored, which would make the decoy unstoppable and
# the test pointless: give both the default back, as a keybind does
env --default-signal=INT "$t/bin/gpu-screen-recorder" -w screen -o "$t/other.mp4" & decoy=$!
sleep 0.2
ok "another program's recording is not reported as ours" '[ "$(rec --status)" = idle ]'
env --default-signal=INT bash "$here/record.sh" >/dev/null 2>&1 & me=$!
ok "first press starts our recording"  'wait_for "[ \"\$(rec --status)\" = recording ]"'
timeout 3 bash "$here/record.sh" >/dev/null 2>&1
ok "second press stops ours"           'wait_for "! kill -0 $me 2>/dev/null"'
ok "ours was closed cleanly"           'wait_for mine'
ok "the other recording is still going" 'kill -0 $decoy 2>/dev/null && [ ! -e "$t/other.mp4" ]'
ok "status is idle again"              '[ "$(rec --status)" = idle ]'
# what is recorded with the picture
cat > "$t/bin/gpu-screen-recorder" <<F2
#!/usr/bin/env bash
printf '%s ' "\$@" > "$t/args"; exit 0
F2
snd() { rm -f "$t/args"; env "$@" bash "$here/record.sh" >/dev/null 2>&1; grep -o -- '-a [^ ]*' "$t/args"; }
ok "silent unless asked"               '[ "$(snd A=1)" = "" ]'
ok "the microphone alone"              '[ "$(snd SELENE_REC_MIC=1)" = "-a default_input" ]'
ok "sound and microphone, one track"   '[ "$(snd SELENE_REC_MIC=1 SELENE_REC_AUDIO=1)" = "-a default_output|default_input" ]'
# an area is asked for and Escape is pressed: nothing is recorded, not the whole screen either
printf '#!/bin/sh\nexit 1\n' > "$t/bin/slurp"; chmod +x "$t/bin/slurp"
ok "Escape while marking records nothing" 'rm -f "$t/args"; SELENE_REC_TARGET=region rec && [ ! -e "$t/args" ]'
printf '#!/bin/sh\necho "10,20 300x200"\n' > "$t/bin/slurp"
ok "a marked area is recorded"          'snd SELENE_REC_TARGET=region >/dev/null; grep -q -- "-region 300x200+10+20" "$t/args"'
rm -f "$XDG_RUNTIME_DIR/selene-record.pid"
# a leftover pid file whose number now belongs to somebody else
echo "$decoy" > "$XDG_RUNTIME_DIR/selene-record.pid"
ok "a stale pid file is not trusted"   '[ "$(rec --status)" = idle ]'
rm -f "$XDG_RUNTIME_DIR/selene-record.pid"
printf '#!/bin/sh\necho "gsr error: no such monitor" >&2; exit 3\n' > "$t/bin/gpu-screen-recorder"
printf '#!/bin/sh\necho "$@" >> "%s/said"\n' "$t" > "$t/bin/notify-send"
rec >/dev/null 2>&1; code=$?
ok "a recording that cannot start says why" '[ $code = 1 ] && grep -q "did not start: gsr error: no such monitor" "$t/said"'
kill -TERM "$decoy" "$me" 2>/dev/null; wait 2>/dev/null
rm -rf "$t"
[ $bad = 0 ] && echo "record: all good"; exit $bad
