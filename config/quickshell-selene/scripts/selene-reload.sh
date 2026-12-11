#!/usr/bin/env bash
# selene-reload.sh - the ONLY safe way to restart the shell.
# Quickshell's hot reload can segfault mid-animation; its crash handler then
# auto-relaunches, and any manual launch racing that gives you two bars.
# This script serializes it: kill everything, wait, launch exactly one,
# verify. Bind it (SUPER+SHIFT+R) instead of launching qs by hand.
set -u

LOG="${XDG_RUNTIME_DIR:-/tmp}/selene-reload.log"

# 1) ask every instance to die politely
for id in $(qs list --all 2>/dev/null | awk '/^Instance/{print $2}' | tr -d ':'); do
    qs kill -i "$id" >/dev/null 2>&1
done
sleep 1

# 2) make sure nothing survived (incl. crash-handler zombies)
pkill -9 -x quickshell 2>/dev/null
sleep 1

# 3) launch exactly one - threaded render loop: the basic loop (qs default here)
# renders on the main thread and makes every animation feel ~30fps on this setup
export QSG_RENDER_LOOP=threaded
setsid -f qs -c selene >"$LOG" 2>&1
sleep 3

# 4) verify
# NB: grep -c prints the count itself (0 on no match) but exits non-zero - `|| true`, not `|| echo`
COUNT=$(qs list --all 2>/dev/null | grep -c '^Instance' || true)
ERRS=$(grep -cE 'ERROR' "$LOG" 2>/dev/null || true)
if [ "$COUNT" = "1" ] && [ "$ERRS" = "0" ]; then
    notify-send -a "Selene" "Shell restarted" "1 instance · clean log" 2>/dev/null
    exit 0
else
    notify-send -u critical -a "Selene" "Relance Selene" "instances: $COUNT · erreurs: $ERRS - voir $LOG" 2>/dev/null
    exit 1
fi
