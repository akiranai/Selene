#!/usr/bin/env bash
# history-sample.sh - one lightweight telemetry sample for the Astrolabe's
# 24h history. Invoked once per minute by HistoryStore (gated on
# Config.astrolabeHistory). Self-contained: reads /proc + hwmon, computes
# net rates against a tiny state file, appends one JSONL row, trims to 24h.
# ~70 B/line → ≈100 KB/day at ~/.cache/selene/history.jsonl
set -u
CACHE="$HOME/.cache/selene"
HIST="$CACHE/history.jsonl"
STATE="$CACHE/history.state"
mkdir -p "$CACHE"

# ── cpu% - two /proc/stat reads, 1 s apart ──
read -r _ u1 n1 s1 i1 w1 irq1 sirq1 st1 _ < /proc/stat
sleep 1
read -r _ u2 n2 s2 i2 w2 irq2 sirq2 st2 _ < /proc/stat
busy=$(( (u2+n2+s2+irq2+sirq2+st2) - (u1+n1+s1+irq1+sirq1+st1) ))
idle=$(( (i2+w2) - (i1+w1) ))
total=$(( busy + idle ))
cpu=0; [ "$total" -gt 0 ] && cpu=$(( busy * 1000 / total ))   # ‰ → one decimal

# ── mem% ──
memtotal=$(awk '/^MemTotal:/{print $2}' /proc/meminfo)
memavail=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)
mem=0; [ "$memtotal" -gt 0 ] && mem=$(( (memtotal - memavail) * 1000 / memtotal ))

# ── cpu temp - same hwmon scan as telemetry.sh ──
tmp=0
for dir in /sys/class/hwmon/hwmon*; do
    name=$(cat "$dir/name" 2>/dev/null)
    case "$name" in
        k10temp|coretemp|zenpower)
            t=$(cat "$dir/temp1_input" 2>/dev/null) || continue
            [ -n "$t" ] && { tmp=$(( t / 1000 )); break; } ;;
    esac
done

# ── net KB/s - totals (minus lo) vs the previous run's counters ──
now=$(date +%s)
rx=0; tx=0
while read -r line; do
    iface=${line%%:*}; iface=${iface// /}
    [ "$iface" = "lo" ] && continue
    set -- ${line#*:}
    rx=$(( rx + $1 )); tx=$(( tx + $9 ))
done < <(tail -n +3 /proc/net/dev)
rxr=0; txr=0
if [ -f "$STATE" ]; then
    read -r pt prx ptx < "$STATE"
    dt=$(( now - pt ))
    if [ "$dt" -gt 0 ] && [ "$rx" -ge "$prx" ]; then
        rxr=$(( (rx - prx) / dt / 1024 ))
        txr=$(( (tx - ptx) / dt / 1024 ))
    fi
fi
echo "$now $rx $tx" > "$STATE"

# ── append + trim ──
printf '{"t":%s,"cpu":%s.%s,"mem":%s.%s,"tmp":%s,"rx":%s,"tx":%s}\n' \
    "$now" $((cpu/10)) $((cpu%10)) $((mem/10)) $((mem%10)) "$tmp" "$rxr" "$txr" >> "$HIST"
lines=$(wc -l < "$HIST" 2>/dev/null || echo 0)
if [ "$lines" -gt 1600 ]; then
    tail -n 1440 "$HIST" > "$HIST.tmp" && mv "$HIST.tmp" "$HIST"
fi
