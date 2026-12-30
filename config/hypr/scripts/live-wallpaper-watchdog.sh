#!/bin/bash
# Reconcile Wallpaper Engine renderers with the desired per-output config:
#   • restart any crashed/missing live renderer (a `we:<id>` output with no running process)
#   • kill orphan renderers whose output is no longer connected (e.g. an unplugged monitor)
# Triggered periodically + on monitor hotplug by Selene (shell.qml). Idempotent; serialized
# against apply-wallpapers.sh via a shared flock so it can never spawn a duplicate.
J="$HOME/.config/selene/selene.json"
SCRIPTS="$(dirname "$(readlink -f "$0")")"
[ -f "$J" ] || exit 0

# share the apply lock - if a (re-)apply is in progress, skip this tick rather than overlap
exec 9>/tmp/selene-wallpapers.lock
flock -n 9 || exit 0

# master switch off, or renderer not installed → nothing to reconcile
[ "$(jq -r '.liveWallpaperEnabled' "$J" 2>/dev/null)" = "false" ] && exit 0
command -v linux-wallpaperengine >/dev/null 2>&1 || exit 0

# connected outputs as the awww daemon sees them (space-padded for word-boundary matching)
connected=" $(awww query 2>/dev/null | grep -oE '^: [^:]+' | sed 's/^: //' | tr '\n' ' ') "
[ -n "${connected// /}" ] || exit 0          # the daemon does not answer: which screens there are is not known, so nothing is stopped

# 1) restart missing renderers for connected we:<id> outputs
for out in $connected; do
    val="$(jq -r --arg o "$out" '.wallpapersByScreen[$o] // empty' "$J" 2>/dev/null)"
    case "$val" in
        we:*)
            # a power-saver-STOPPED renderer is still a live process → pgrep finds it → not restarted
            if ! pgrep -f -- "linux-wallpaperengine.*screen-root $out( |\$)" >/dev/null 2>&1; then
                echo "[watchdog] restarting renderer on $out (${val#we:})"
                "$SCRIPTS/apply-live-wallpaper.sh" "$out" "${val#we:}"
            fi ;;
    esac
done

# 1b) de-duplicate: at most one renderer per connected output. A missed kill or an
# apply/watchdog race can leave two on the same output - step 1 sees them as "running"
# (won't restart) and step 2 sees the output as "connected" (won't reap), so the extras
# would otherwise accumulate forever (and clutter the per-app audio mixer). Keep the
# most-recently-started renderer, reap the rest.
for out in $connected; do
    mapfile -t pids < <(pgrep -f -- "linux-wallpaperengine.*screen-root $out( |\$)" 2>/dev/null)
    [ "${#pids[@]}" -le 1 ] && continue
    keep="$(ps -o pid= --sort=start_time -p "${pids[*]}" 2>/dev/null | tail -n1 | tr -d ' ')"
    for p in "${pids[@]}"; do
        [ "$p" = "$keep" ] && continue
        echo "[watchdog] reaping duplicate renderer pid $p on $out (keeping $keep)"
        kill -CONT "$p" 2>/dev/null; kill "$p" 2>/dev/null
    done
done

# 2) kill orphan renderers on outputs that are no longer connected (reap stopped ones too)
ps -eo pid=,args= 2>/dev/null | grep 'linux-wallpaperengine' | grep -- '--screen-root' | grep -v grep | \
while read -r pid rest; do
    out="$(printf '%s' "$rest" | sed -n 's/.*--screen-root \([^ ]*\).*/\1/p')"
    [ -z "$out" ] && continue
    case "$connected" in
        *" $out "*) : ;;                                   # still connected → keep
        *) echo "[watchdog] reaping orphan renderer pid $pid on $out"
           kill -CONT "$pid" 2>/dev/null; kill "$pid" 2>/dev/null ;;
    esac
done
