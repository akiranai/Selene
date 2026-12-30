#!/usr/bin/env bash
# ram-probe.sh <label> - append a memory snapshot of the quickshell process to
# selene/docs/audit/ram-hunt.log. Splits RSS into anonymous (malloc/JS heap)
# vs shmem/file (GPU buffers, mapped caches) via smaps_rollup so growth can be
# attributed to heap vs graphics buffers.
set -u

LABEL="${1:-probe}"
DIR="$(cd "$(dirname "$0")/../../.." && pwd)/docs/audit"
mkdir -p "$DIR"
LOG="$DIR/ram-hunt.log"

QS=$(qs -c selene list -j 2>/dev/null | jq -r '.[0].pid // empty')      # not by name: after a crash it goes on as "quickshell"
[ -z "$QS" ] && { echo "qs not running" >> "$LOG"; exit 1; }

read -r rss <<< "$(ps -o rss= -p "$QS")"
anon=$(awk '/^Anonymous:/ {print $2}' "/proc/$QS/smaps_rollup")
shmem=$(awk '/^Shmem:/ {print $2}' "/proc/$QS/smaps_rollup")
filemap=$(awk '/^Rss:/ {rss=$2} /^Anonymous:/ {a=$2} /^Shmem:/ {s=$2} END {print rss-a-s}' "/proc/$QS/smaps_rollup")

printf '%s | %-26s | rss=%4dMB anon=%4dMB shmem=%3dMB file=%3dMB\n' \
    "$(date '+%H:%M:%S')" "$LABEL" \
    "$((rss / 1024))" "$((anon / 1024))" "$((shmem / 1024))" "$((filemap / 1024))" >> "$LOG"
tail -1 "$LOG"
