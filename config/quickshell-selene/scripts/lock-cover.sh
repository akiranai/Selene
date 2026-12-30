#!/usr/bin/env bash
# lock-cover.sh on|off - no window is seen while one lock takes the place of another: the shell has crashed or was thrown out behind the lock and
# comes back, or hyprlock stands in. Hyprland shows the windows from the moment the new one asks until it is drawn, for up to
# misc:lockdead_screen_delay (1 s). on: its black notice instead, but only behind a lock: else a locking would begin with that notice.
# off: the value from before. Hyprland itself keeps it (selene_late, a name in its Lua): it outlives the shell, and a reload resets both.
# Called by overlays/LockScreen.qml and selene-run.sh.
case "${1:-}" in
    on)  timeout 2 hyprctl -j locked 2>/dev/null | grep -q 'locked.*true' || exit 1
         lua='selene_late = selene_late or hl.get_config and hl.get_config("misc.lockdead_screen_delay") or 1000  hl.config({ misc = { lockdead_screen_delay = 0 } })' ;;
    off) lua='if selene_late then hl.config({ misc = { lockdead_screen_delay = selene_late } }) end  selene_late = nil' ;;
    *)   exit 2 ;;
esac
timeout 2 hyprctl eval "$lua" >/dev/null 2>&1
