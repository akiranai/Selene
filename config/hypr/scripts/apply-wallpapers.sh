#!/bin/bash
# Apply Selene wallpapers per monitor from ~/.config/selene/selene.json.
# Reads `wallpapersByScreen` ({ "<output>": "<abs path>" }) with a fallback to the
# global `wallpaper` filename. A value of "we:<id>" means a Wallpaper Engine live
# wallpaper (handled by apply-live-wallpaper.sh / linux-wallpaperengine) instead of awww.
# Called at Hyprland start (after awww-daemon spawns) and re-runnable any time.
# Persists the per-screen choices made in Selene Control.
J="$HOME/.config/selene/selene.json"
DIR="$HOME/Pictures/Wallpapers/Selene"
SCRIPTS="$(dirname "$(readlink -f "$0")")"
mkdir -p "$DIR"

# fresh-machine guards: missing tools should note-and-exit, not error-spam
command -v jq >/dev/null 2>&1 || { echo "apply-wallpapers: jq missing - skipping" >&2; exit 0; }
command -v awww >/dev/null 2>&1 || { echo "apply-wallpapers: awww missing - skipping" >&2; exit 0; }

# serialize re-applies (login / hotplug / watchdog / UI) so they can't race into duplicate
# renderers. Wait briefly for a peer to finish rather than bail (we want the latest choice applied).
exec 9>/tmp/selene-wallpapers.lock
flock -w 10 9 2>/dev/null

# wait for the awww daemon to come up (up to ~5s)
for _ in $(seq 1 20); do awww query >/dev/null 2>&1 && break; sleep 0.25; done

default=""
[ -f "$J" ] && default="$(jq -r '.wallpaper // ""' "$J" 2>/dev/null)"

# master switch for Wallpaper Engine live wallpapers (default on).
# NB: read the raw value - `// true` is wrong here, jq's // treats `false` as empty → always true.
live_enabled=true
[ -f "$J" ] && live_enabled="$(jq -r '.liveWallpaperEnabled' "$J" 2>/dev/null)"

# iterate connected outputs as reported by the daemon ( ": DP-1: 2560x1440, ..." )
awww query 2>/dev/null | grep -oE '^: [^:]+' | sed 's/^: //' | while read -r out; do
    path=""
    [ -f "$J" ] && path="$(jq -r --arg o "$out" '.wallpapersByScreen[$o] // empty' "$J" 2>/dev/null)"

    # live (Wallpaper Engine) wallpaper for this output - only when the master switch is on;
    # when disabled, strip the "we:" so this output falls through to its static fallback below.
    case "$path" in
        we:*)
            if [ "$live_enabled" != "false" ]; then
                "$SCRIPTS/apply-live-wallpaper.sh" "$out" "${path#we:}"; continue
            fi
            path="" ;;
        selene:*) path="" ;;      # Selene paints it itself; the still picture lies underneath
    esac

    # static image (awww) - drop any stale live renderer left on this output first
    # (SIGCONT first so a power-saver-stopped renderer can actually be reaped)
    pkill -CONT -f -- "linux-wallpaperengine.*screen-root $out( |\$)" 2>/dev/null
    pkill -f -- "linux-wallpaperengine.*screen-root $out( |\$)" 2>/dev/null
    [ -z "$path" ] && [ -n "$default" ] && path="$DIR/$default"
    [ -z "$path" ] && continue
    [ -f "$path" ] || continue
    awww img "$path" -o "$out" --resize crop --crop-gravity center \
        --transition-type fade --transition-duration 1 --transition-fps 60
done
