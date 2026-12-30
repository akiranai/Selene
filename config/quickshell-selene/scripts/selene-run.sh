#!/usr/bin/env bash
# selene-run.sh - starts the shell, and once more when Hyprland has cut its connection.
# Hyprland up to 0.57.2 does that when a window closes in the very moment the shell asks for its picture (Win+Tab, the overview): the shell
# ends, with 255, and nobody starts it again. If the screen was locked, the new shell locks it again by itself (overlays/LockScreen.qml).
# A crash is not meant: Quickshell comes back from it in the same process, so nothing ends here. A shell that cannot start, or crashes at
# once, ends with 255 too, but young. And after the third time within two minutes something else is wrong: then it stays down.
# Behind a locked screen the plain lock (hyprlock) then takes its place.
# Run by hyprland.lua at login and by selene-reload.sh.
export QSG_RENDER_LOOP=threaded       # with Quickshell's own choice every movement stutters here
unset HL_INITIAL_WORKSPACE_TOKEN       # Hyprland's note where this was started: the first program opened from the shell would land there
run=${XDG_RUNTIME_DIR:-/tmp}
mark=$run/selene-locked                # there as long as the shell's own lock is on (LockScreen.qml): the next shell locks again when it finds it
locked() { timeout 2 hyprctl -j locked 2>/dev/null | grep -q "locked.*$1"; }      # $1: true or false. No answer is neither
shell() { timeout 2 qs -c selene list 2>/dev/null | grep -q '^Instance'; }
cover() { bash "$(dirname "$(readlink -f "$0")")/lock-cover.sh" "$1"; }
# The shell stays down, it ended with $1. Hyprland keeps a locked screen locked, but shows a black picture with nothing to type into: hyprlock
# takes that over, and opens with the password. Nothing here opens the screen; the mark goes only when Hyprland says that it is open.
down() {
    [ -e "$mark" ] && command -v hyprlock >/dev/null || exit "$1"
    exec 9<"$mark"; flock 9                             # one at a time (hyprlock holds it too)
    flock -w 20 "$run/selene-reload.lock" true          # a restart at work brings a shell of its own
    conf=$HOME/.config/hypr/hyprlock.conf; [ -f "$conf" ] || conf=/usr/share/hypr/hyprlock.conf
    for _ in 1 2 3; do
        locked true || break
        sleep 1; shell && break                         # somebody has started one by hand
        if pid=$(pgrep -u "$UID" -xo hyprlock); then tail -f --pid="$pid" /dev/null       # it stands in already, the shell had called it
        else echo "selene-run: no shell behind the lock any more, hyprlock takes over ($(date +%T))"; cover on; hyprlock --config "$conf"; fi
    done
    locked false || exit "$1"                           # a new shell's own lock goes on from here; without one it stays shut, and covered
    cover off; shell || rm -f "$mark"
    exit "$1"
}
times=0
while :; do
    born=$SECONDS
    qs -c selene -n; code=$?          # -n: never a second one
    age=$((SECONDS - born))
    [ $code = 255 ] && [ $age -ge "${SELENE_YOUNG:-10}" ] || down $code
    [ $age -gt 120 ] && times=0
    times=$((times + 1)); [ $times -le 3 ] || down $code
    sleep 1                           # at the end of the session Hyprland is gone by now
    timeout 2 hyprctl version >/dev/null 2>&1 || exit $code
    echo "selene-run: Hyprland cut the connection of the shell, it starts again ($(date +%T))"
done
