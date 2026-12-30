#!/usr/bin/env bash
# record.sh - toggle a screen recording with gpu-screen-recorder.
#   first call  → start recording to ~/Videos/recordings/
#   second call → stop + finalise (SIGINT lets gpu-screen-recorder close the mp4 cleanly)
# Tunables (env, set by the Selene shell from Config; sane defaults for the keybind path):
#   SELENE_REC_FPS     frame rate           (default 60)
#   SELENE_REC_TARGET  focused | all | region   (default focused - the active monitor)
#   SELENE_REC_REGION  WxH+X+Y - this area, whatever the target (set by the capture tool)
#   SELENE_REC_AUDIO   1 → also capture the default audio output (default 0)
#   SELENE_REC_MIC     1 → also capture the microphone, mixed into the same track (default 0)
# Bound to SUPER+SHIFT+R; also driven by the Lunar Console `rec` tile / `record` IPC.
set -u
DIR="$HOME/Videos/recordings"; mkdir -p "$DIR"

# Which recording is ours? Another program may be using gpu-screen-recorder too (a replay buffer,
# its own GUI), so never match by name: we note our process id when we start, and only trust it
# while that process is still a recorder writing one of our files (ids get reused).
PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/selene-record.pid"
ours() {
  local pid cmd
  pid="$(cat "$PIDFILE" 2>/dev/null)"
  case "$pid" in ''|*[!0-9]*) return 1 ;; esac
  cmd="$(tr '\0' ' ' 2>/dev/null < "/proc/$pid/cmdline")" || return 1
  case "$cmd" in *gpu-screen-recorder*"$DIR/rec-"*) echo "$pid" ;; *) return 1 ;; esac
}

# --status: "recording" or "idle", for the shell's tile
if [ "${1:-}" = "--status" ]; then
  ours >/dev/null && echo recording || echo idle
  exit 0
fi

# already recording? finalise. SIGINT (not SIGTERM) so the container is closed cleanly.
if pid="$(ours)"; then
  film="$(tr '\0' '\n' < "/proc/$pid/cmdline" | grep -m1 "^$DIR/rec-")"
  kill -INT "$pid"
  for _ in $(seq 100); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done      # the film is ready once it has closed it
  # Selene shows the film on its capture card; a plain notice when the shell is not there
  [ "$(timeout 3 qs ipc -c selene call capture recorded "$film" 2>/dev/null)" = ok ] && exit 0
  notify-send -a Selene -t 2500 "Recording" "The film is in $DIR" 2>/dev/null
  exit 0
fi

command -v gpu-screen-recorder >/dev/null \
  || { notify-send -a Selene "Recording" "gpu-screen-recorder is not installed" 2>/dev/null; exit 1; }

fps="${SELENE_REC_FPS:-60}"
case "$fps" in ''|*[!0-9]*) fps=60 ;; esac
target="${SELENE_REC_TARGET:-focused}"
[ -n "${SELENE_REC_REGION:-}" ] && target=chosen

focused_mon() { hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused==true) | .name' 2>/dev/null; }

# Resolve the gpu-screen-recorder source token (-w):
#   focused → the active monitor's name (robust per-output capture under Hyprland)
#   all     → "screen" (every output)
#   region  → slurp selection → "region -region WxH+X+Y" (experimental); Escape there: nothing is recorded
#             (without slurp installed: focused)
region_arg=()
case "$target" in
  all)    w="screen" ;;
  chosen) w="region"; region_arg=(-region "$SELENE_REC_REGION") ;;
  region)
    if command -v slurp >/dev/null; then
      geom=$(slurp 2>/dev/null) && [ -n "$geom" ] || exit 0      # Escape: not the whole screen instead
      xy="${geom%% *}"; wh="${geom##* }"          # slurp: "X,Y WxH"
      w="region"; region_arg=(-region "${wh}+${xy%,*}+${xy#*,}")   # → "WxH+X+Y"
    else
      w="$(focused_mon)"; [ -z "$w" ] && w="screen"
    fi ;;
  focused|*)
    w="$(focused_mon)"; [ -z "$w" ] && w="screen" ;;
esac

a=""; [ "${SELENE_REC_AUDIO:-0}" = "1" ] && a=default_output
[ "${SELENE_REC_MIC:-0}" = "1" ] && a="${a:+$a|}default_input"      # one track: most players only play the first
audio=(); [ -n "$a" ] && audio=(-a "$a")
f="$DIR/rec-$(date +%Y%m%d-%H%M%S).mp4"

log="${XDG_RUNTIME_DIR:-/tmp}/selene-record.log"
# a script's background jobs ignore SIGINT unless told otherwise, and SIGINT is what closes the film
env --default-signal=INT gpu-screen-recorder -w "$w" "${region_arg[@]}" -f "$fps" "${audio[@]}" -o "$f" > "$log" 2>&1 &
pid=$!; echo "$pid" > "$PIDFILE"
sleep 0.8
if kill -0 "$pid" 2>/dev/null; then
  # Selene has a light in its bar and marks round the area; a notice would stand in the first seconds of the film
  timeout 2 qs ipc -c selene call record state >/dev/null 2>&1 || notify-send -a Selene -e -t 1800 "Recording" "SUPER+SHIFT+R stops it" 2>/dev/null
  wait "$pid"
else
  wait "$pid"; [ $? = 0 ] && exit 0                    # stopped at once by a second press
  notify-send -a Selene -u critical "Recording" "The recording did not start: $(grep -v '^ *$' "$log" | tail -n 1 | cut -c1-200)" 2>/dev/null
  exit 1
fi
