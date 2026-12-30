#!/usr/bin/env bash
# check-program.sh - end-program.sh on processes of its own, and replay.sh with a stand-in recorder.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; t="$(mktemp -d)"; bad=0; pids=()
trap 'kill -9 "${pids[@]}" 2>/dev/null; rm -rf "$t"' EXIT
ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
ep() { bash "$here/end-program.sh" "$@"; }
sleep 300 & a=$!; pids+=($a); disown $a
bash -c 'trap "" TERM; echo up; while :; do sleep 0.2; done' > "$t/up" & b=$!; pids+=($b); disown $b
until [ -s "$t/up" ]; do sleep 0.05; done
s=$(ep look $a sleep | jq -r .start); sb=$(ep look $b bash | jq -r .start)
ok "a program of yours may be ended"        "$(ep look $a sleep | jq -r '.why+.name')" sleep
ok "another start time: not touched"        "$(ep force $a 1; kill -0 $a && echo alive)" $'gone\nalive'
ok "it closes when asked"                   "$(ep end $a "$s"; for i in 1 2 3 4 5 6 7 8 9 10; do kill -0 $a 2>/dev/null || { echo dead; break; }; sleep 0.05; done)" $'gone\ndead'
ep end $b "$sb" > "$t/stuck" & w=$!
ok "what the desktop needs is refused"      "$(ep look $PPID | jq -r .why)" desktop
ok "and not ended either"                   "$(ep force $$ "$(ep look $$ | jq -r .start)"; echo $?)" $'refused\n1'
ok "somebody else's too"                    "$(p=$(pgrep -u root . | awk '$1>1{print; exit}'); ep look "$p" | jq -r .why)" other   # the oldest: it is still there
ok "number 1 never"                         "$(ep force 1 0; echo $?)" 2
wait $w; ok "one that does not answer is stuck" "$(cat "$t/stuck")" stuck
ok "and can be forced"                      "$(ep force $b "$sb")" gone
# the replay buffer
mkdir -p "$t/bin" "$t/run" "$t/home"; export HOME="$t/home" XDG_RUNTIME_DIR="$t/run" PATH="$t/bin:$PATH"
cat > "$t/bin/gpu-screen-recorder" <<'F'
#!/usr/bin/env python3
import os, socket, sys, time
a = sys.argv; open(os.environ["HOME"] + "/args", "w").write(" ".join(a[1:]))
if "nowhere" in a: sys.exit("gsr error: no such monitor")
s = socket.socket(socket.AF_UNIX); s.bind(a[a.index("-ipc") + 1]); s.listen(); time.sleep(60)
F
cat > "$t/bin/gsr-cli" <<'F'
#!/bin/sh
case "$3" in status) python3 -c 'import socket,sys; socket.socket(socket.AF_UNIX).connect(sys.argv[1])' "$2" 2>/dev/null;; save-replay) echo "$HOME/Videos/replays/r$4.mp4";; stop) pkill -f "gpu-screen-recorder.*$2";; esac
F
printf '#!/bin/sh\necho "[{\\"name\\":\\"DP-9\\",\\"focused\\":true}]"\n' > "$t/bin/hyprctl"; chmod +x "$t"/bin/*
rp() { bash "$here/replay.sh" "$@"; }
ok "nothing runs at first"                  "$(rp status; rp save 30 2>/dev/null; echo $?)" $'idle\n1'
rp start 30 60 1; ok "it starts"            "$(rp status)" running
ok "on the screen in use, in memory"        "$(grep -c -- '-w DP-9 .*-a default_output .*-r 30 -replay-storage ram' "$HOME/args")" 1
ok "it saves the last seconds"              "$(rp save 30)" "$HOME/Videos/replays/r30.mp4"
rp stop; sleep 0.2; ok "it stops"           "$(rp status)" idle
ok "a failed start says why"                "$(rp start 30 60 1 nowhere 2>&1; echo $?)" $'gsr error: no such monitor\n1'
exit $bad
