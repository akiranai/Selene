#!/usr/bin/env bash
# lock.sh - lock the screen. Selene's lock first; if the shell is down or hangs, hyprlock.
# Run by hypridle for SUPER+L, the idle lock and before sleep (which waits for it, 5 s at most).
fcitx5-remote -c 2>/dev/null          # Japanese off: the password field gets plain keys
locked() { hyprctl -j locked 2>/dev/null | grep -q 'locked.*true'; }
# An answer is not a lock: qs also exits 0 when the shell has no such call, so ask the compositor. But it deserves patience:
# the first lock after a start took 3 s on a laptop on battery, and a second lock program on top of Selene's is trouble.
tries=10; timeout 2 qs ipc -c selene call lock lock >/dev/null 2>&1 && tries=30
for ((i = 0; i < tries; i++)); do locked && exit 0; sleep 0.1; done
command -v hyprlock >/dev/null || { notify-send -u critical "Selene" "The screen could not be locked"; exit 1; }
conf="$HOME/.config/hypr/hyprlock.conf"; [ -f "$conf" ] || conf=/usr/share/hypr/hyprlock.conf
pkill -x hyprlock                     # one left behind: nothing is locked, so it holds nothing
exec hyprlock --config "$conf"
