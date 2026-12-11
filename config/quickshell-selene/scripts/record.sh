#!/usr/bin/env bash
# record.sh - toggle a screen recording with gpu-screen-recorder.
#   first call  → start recording to ~/Videos/recordings/
#   second call → stop + finalise (SIGINT lets gpu-screen-recorder close the mp4 cleanly)
# Tunables (env, set by the Selene shell from Config; sane defaults for the keybind path):
#   SELENE_REC_FPS     frame rate           (default 60)
#   SELENE_REC_TARGET  focused | all | region   (default focused - the active monitor)
#   SELENE_REC_AUDIO   1 → also capture the default audio output (default 0)
# Bound to SUPER+SHIFT+R; also driven by the Lunar Console `rec` tile / `record` IPC.
set -u
DIR="$HOME/Videos/recordings"; mkdir -p "$DIR"

# already recording? finalise. SIGINT (not SIGTERM) so the container is closed cleanly.
# Match on the full command line (-f): the process `comm` is truncated to 15 chars
# ("gpu-screen-reco"), so `pgrep -x gpu-screen-recorder` never matches.
if pgrep -f gpu-screen-recorder >/dev/null; then
  pkill -INT -f gpu-screen-recorder
  notify-send -t 2500 "Selene ◈ Screen" "⏹ Recording stopped → $DIR" 2>/dev/null
  exit 0
fi

command -v gpu-screen-recorder >/dev/null \
  || { notify-send "Selene ◈ Screen" "gpu-screen-recorder is not installed" 2>/dev/null; exit 1; }

fps="${SELENE_REC_FPS:-60}"
case "$fps" in ''|*[!0-9]*) fps=60 ;; esac
target="${SELENE_REC_TARGET:-focused}"

focused_mon() { hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused==true) | .name' 2>/dev/null; }

# Resolve the gpu-screen-recorder source token (-w):
#   focused → the active monitor's name (robust per-output capture under Hyprland)
#   all     → "screen" (every output)
#   region  → slurp selection → "region -region WxH+X+Y" (experimental; falls back to focused)
region_arg=()
case "$target" in
  all)    w="screen" ;;
  region)
    if command -v slurp >/dev/null && geom=$(slurp 2>/dev/null) && [ -n "$geom" ]; then
      xy="${geom%% *}"; wh="${geom##* }"          # slurp: "X,Y WxH"
      w="region"; region_arg=(-region "${wh}+${xy%,*}+${xy#*,}")   # → "WxH+X+Y"
    else
      w="$(focused_mon)"; [ -z "$w" ] && w="screen"
    fi ;;
  focused|*)
    w="$(focused_mon)"; [ -z "$w" ] && w="screen" ;;
esac

audio=(); [ "${SELENE_REC_AUDIO:-0}" = "1" ] && audio=(-a default_output)
f="$DIR/rec-$(date +%Y%m%d-%H%M%S).mp4"

notify-send -t 1800 "Selene ◈ Screen" "⏺ Recording… (SUPER+SHIFT+R to stop)" 2>/dev/null
exec gpu-screen-recorder -w "$w" "${region_arg[@]}" -f "$fps" "${audio[@]}" -o "$f"
