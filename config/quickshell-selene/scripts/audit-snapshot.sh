#!/usr/bin/env bash
# audit-snapshot.sh <label> - append a resource snapshot of quickshell + Hyprland
# to selene/docs/audit/resources.log. Used by the stability/optimization audit to
# compare RSS/CPU before and after each refactor batch.
set -u

LABEL="${1:-unlabeled}"
DIR="$(cd "$(dirname "$0")/../../.." && pwd)/docs/audit"
mkdir -p "$DIR"
LOG="$DIR/resources.log"

snap() { # name pid
    local name="$1" pid="$2"
    [ -z "$pid" ] && { printf '%s: not-running' "$name"; return; }
    # etimes = seconds alive, pcpu = lifetime average CPU%
    local stats rss pcpu etimes
    stats=$(ps -o rss=,pcpu=,etimes= -p "$pid" 2>/dev/null) || { printf '%s: gone' "$name"; return; }
    read -r rss pcpu etimes <<< "$stats"
    printf '%s: rss=%dMB cpu_avg=%s%% up=%ds' "$name" "$((rss / 1024))" "$pcpu" "$etimes"
}

QS_PID=$(qs -c selene list -j 2>/dev/null | jq -r '.[0].pid // empty')      # not by name: after a crash it goes on as "quickshell"
HL_PID=$(pgrep -x Hyprland | head -1)

printf '%s | %-28s | %s | %s\n' \
    "$(date '+%Y-%m-%d %H:%M:%S')" "$LABEL" \
    "$(snap quickshell "$QS_PID")" \
    "$(snap hyprland "$HL_PID")" >> "$LOG"

tail -1 "$LOG"
