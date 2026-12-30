#!/usr/bin/env bash
# selene-reload.sh - the ONLY safe way to restart the shell.
# Quickshell's hot reload can segfault mid-animation; its crash handler then
# auto-relaunches, and any manual launch racing that gives you two bars.
# This script serializes it: kill everything, wait, launch exactly one,
# verify. Bind it (SUPER+SHIFT+R) instead of launching qs by hand.
set -u

# a second press while one restart is at work does nothing and says so with 75 (-o: the shell it starts does not keep the lock)
[ "${1:-}" = --only-one ] || exec flock -n -o -E 75 "${XDG_RUNTIME_DIR:-/tmp}/selene-reload.lock" bash "$0" --only-one

LOG="${XDG_RUNTIME_DIR:-/tmp}/selene-reload.log"

# 1) ask every instance to end; it has 5 s to put its things away. One that hangs never answers, and then `qs kill` would wait for ever
all="$(qs list --all 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g')"; patience=50
for id in $(awk '/^Instance/{print $2}' <<<"$all" | tr -d ':'); do
    timeout -k 1 2 qs kill -i "$id" >/dev/null 2>&1; [ $? -ge 124 ] && patience=10
done
alive() { local p; for p in $(awk '/Process ID/{print $NF}' <<<"$all"); do case "$(readlink "/proc/$p/exe" 2>/dev/null)" in */quickshell*) echo "$p" ;; esac; done; }
for _ in $(seq $patience); do [ -z "$(alive)" ] && break; sleep 0.1; done

# 2) make sure nothing survived: one that hangs, and crash-handler zombies (those are called "quickshell", a shell that was started is called "qs")
kill -9 $(alive) 2>/dev/null
pkill -9 -x quickshell 2>/dev/null
sleep 1

# 3) launch exactly one
# Hyprland starts it, not this script: the shell hands its environment on to every program it opens, and that of
# the caller (a terminal, an editor, an assistant with its own GIT_EDITOR) does not belong there
START="exec bash '$(dirname "$(readlink -f "$0")")/selene-run.sh' >'$LOG' 2>&1"
if [ "$(hyprctl eval "hl.exec_cmd([[$START]])" 2>/dev/null)" != ok ]; then
    setsid -f sh -c "$START"
fi
sleep 3

# 4) verify
# NB: grep -c prints the count itself (0 on no match) but exits non-zero - `|| true`, not `|| echo`
COUNT=$(qs list --all 2>/dev/null | grep -c '^Instance' || true)
ERRS=$(grep -cE 'ERROR' "$LOG" 2>/dev/null || true)
if [ "$COUNT" = "1" ] && [ "$ERRS" = "0" ]; then
    timeout 3 notify-send -a "Selene" "Shell restarted" "1 instance · clean log" 2>/dev/null
    exit 0
else
    timeout 3 notify-send -u critical -a "Selene" "Shell restarted, but something is wrong" "$COUNT running · $ERRS errors, see $LOG" 2>/dev/null
    exit 1
fi
