#!/usr/bin/env bash
# replay.sh start <seconds> <fps> <audio: 0, 1, 2 = with the microphone> [monitor] - keeps the last seconds of the screen in memory
#           save <seconds>                    - writes them to ~/Videos/replays, prints the file
#           stop | status                     - "running" or "idle"
# gpu-screen-recorder in replay mode, spoken to over a socket of our own: a normal recording
# (record.sh), or another program's recorder, is never touched. Nothing is written until `save`.
set -u
DIR="$HOME/Videos/replays"; SOCK="${XDG_RUNTIME_DIR:?}/selene-replay.sock"; log="$XDG_RUNTIME_DIR/selene-replay.log"
up() { [ -S "$SOCK" ] && gsr-cli -ipc "$SOCK" status >/dev/null 2>&1; }
num() { [[ $1 =~ ^[0-9]+$ ]] && [ "$1" -ge "$2" ] && [ "$1" -le "$3" ] && echo "$1" || echo "$4"; }
case "${1:-}" in
status) up && echo running || echo idle ;;
stop) up || exit 0; timeout 5 gsr-cli -ipc "$SOCK" stop >/dev/null 2>&1 ;;
save)
    up || { echo "no replay is running" >&2; exit 1; }
    timeout 20 gsr-cli -ipc "$SOCK" save-replay "$(num "${2:-30}" 5 600 30)" ;;
start)
    up && exit 0
    command -v gpu-screen-recorder >/dev/null && command -v gsr-cli >/dev/null || { echo "gpu-screen-recorder is not installed" >&2; exit 1; }
    mkdir -p "$DIR"; rm -f "$SOCK"
    mon="${5:-$(hyprctl monitors -j | jq -r '.[]|select(.focused)|.name')}"; audio=(); case "${4:-1}" in 1) audio=(-a default_output) ;; 2) audio=(-a "default_output|default_input") ;; esac
    # constant bitrate: the memory it takes is known beforehand (about 5 MB a second)
    env --default-signal=INT setsid gpu-screen-recorder -w "${mon:-screen}" -c mp4 -f "$(num "${3:-60}" 24 240 60)" "${audio[@]}" -bm cbr -q 40000 \
        -r "$(num "${2:-30}" 5 600 30)" -replay-storage ram -ipc "$SOCK" -o "$DIR" > "$log" 2>&1 < /dev/null & pid=$!
    for _ in $(seq 40); do up && exit 0; kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
    kill -INT "$pid" 2>/dev/null
    grep -v '^ *$' "$log" | tail -n 1 | cut -c1-200 >&2; exit 1 ;;
*) sed -n '2,6p' "$0" >&2; exit 2 ;;
esac
