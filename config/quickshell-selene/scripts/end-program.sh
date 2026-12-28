#!/usr/bin/env bash
# end-program.sh look <pid> <name>   - {"start","name","part","why"}: what this program is; why = it may not be ended
#                end <pid> <start>   - asks it to close, waits up to 4 s: "gone" or "stuck"
#                force <pid> <start> - ends it at once: "gone" or "stuck"
# <start> is when the process began: a number that now belongs to another program is never touched.
# Refused: other people's processes, and what the desktop stands on.
PROC="${SELENE_PROC:-/proc}"
KEEP=" Hyprland hyprland qs quickshell .quickshell-wra systemd (sd-pam) dbus-daemon dbus-broker dbus-broker-lau pipewire pipewire-pulse wireplumber Xwayland uwsm start-hyprland xdg-desktop-por xdg-desktop-portal hypridle hyprlock fcitx5 greetd sddm init "
stat() { local s; { read -r s < "$PROC/$1/stat"; } 2>/dev/null || return 1; name="${s#*(}"; name="${name%)*}"; read -ra f <<< "${s##*) }"; state=${f[0]}; parent=${f[1]}; start=${f[19]}; }
mine() { [ "$(command stat -c %u "$PROC/$1" 2>/dev/null)" = "$(id -u)" ]; }
[[ ${2:-} =~ ^[0-9]+$ ]] && [ "$2" -gt 1 ] || exit 2
stat "$2" || { [ "$1" = look ] && echo '{"why":"gone"}' || echo gone; exit 0; }
why=""; mine "$2" || why=other; [[ "$KEEP" == *" $name "* ]] && why=desktop
p=$PPID; while [[ $p =~ ^[0-9]+$ ]] && [ "$p" -gt 1 ]; do [ "$p" = "$2" ] && why=desktop; p=$( stat "$p" && echo "$parent" ); done   # never what Selene itself runs in
case "$1" in
look)
    [ "$name" = "${3:-$name}" ] || why=gone
    exe=$(readlink "$PROC/$2/exe" 2>/dev/null); exe=${exe##*/}; exe=${exe% (deleted)}
    jq -nc --arg s "$start" --arg n "$name" --arg p "$exe" --arg w "$why" '{start:$s,name:$n,part:$p,why:$w}' ;;
end|force)
    [ "$start" = "${3:-}" ] || { echo gone; exit 0; }
    [ -z "$why" ] || { echo refused; exit 1; }
    [ "$1" = end ] && kill -TERM "$2" 2>/dev/null || kill -KILL "$2" 2>/dev/null
    for _ in $(seq 40); do stat "$2" && [ "$start" = "$3" ] && [ "$state" != Z ] || { echo gone; exit 0; }; sleep 0.1; done
    echo stuck ;;
*) exit 2 ;;
esac
