#!/usr/bin/env bash
# Astrolabe telemetry daemon (pure-shell v1). Emits ONE compact JSON object per line,
# one per ~500 ms tick, on stdout. SystemTelemetry.qml runs this long-lived and parses
# each line. Keeps prev counters between iterations to compute CPU%/bandwidth deltas.
# No external deps beyond coreutils + ps + df + awk. See ASTROLABE-SYSTEM-MONITOR.md.
LC_ALL=C
interval="${1:-0.5}"
sort_mode="${2:-cpu}"  # top-process sort: cpu | mem  (set by Config.astrolabeTopSort)
slow_every=4          # storage/procs/top refreshed every Nth tick (they change slowly)
tick=0

declare -A p_busy p_total          # per-core prev jiffies
declare -A p_rx p_tx               # per-iface prev byte counters
p_when=0

host=$(hostname 2>/dev/null || cat /etc/hostname 2>/dev/null || echo selene)

# cached slow fields (recomputed every slow_every ticks)
cache_storage='[]'
cache_top='[]'
cache_procs='0'
cache_zombie='0'
cache_gpu='-1'        # GPU utilisation %, -1 = unavailable
cache_bat='-1'        # battery charge %, -1 = no battery
cache_temps='[]'      # all hwmon temperature sensors [{name, c}]

# GPU utilisation: NVIDIA (nvidia-smi) → AMD/Intel (sysfs) → -1
read_gpu() {
    local v f
    if command -v nvidia-smi >/dev/null 2>&1; then
        v=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -dc '0-9')
        [ -n "$v" ] && { echo "$v"; return; }
    fi
    for f in /sys/class/drm/card*/device/gpu_busy_percent; do
        [ -r "$f" ] && { tr -dc '0-9' < "$f"; echo; return; }
    done
    echo -1
}
# battery charge: first /sys BAT* capacity, else -1
read_bat() {
    local f
    for f in /sys/class/power_supply/BAT*/capacity; do
        [ -r "$f" ] && { tr -dc '0-9' < "$f"; echo; return; }
    done
    echo -1
}

jstr() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

# CPU temp: find the k10temp/coretemp hwmon, read its package temp (millideg -> deg).
cpu_temp() {
    local dir name t
    for dir in /sys/class/hwmon/hwmon*; do
        name=$(cat "$dir/name" 2>/dev/null)
        case "$name" in
            k10temp|coretemp|zenpower)
                t=$(cat "$dir/temp1_input" 2>/dev/null) || continue
                [ -n "$t" ] && { echo $(( t / 1000 )); return; } ;;
        esac
    done
    echo 0
}

# Every hwmon temperature input, labelled (temp*_label → chip name fallback). For the
# Astrolabe TEMP card's detail view. Skips unreadable / non-positive sensors.
read_temps() {
    local d hn f lbl v first=1 out='['
    for d in /sys/class/hwmon/hwmon*; do
        hn=$(cat "$d/name" 2>/dev/null); [ -n "$hn" ] || hn="capteur"
        for f in "$d"/temp*_input; do
            [ -r "$f" ] || continue
            v=$(cat "$f" 2>/dev/null); [ -n "$v" ] && [ "$v" -gt 0 ] 2>/dev/null || continue
            lbl=$(cat "${f%_input}_label" 2>/dev/null); [ -n "$lbl" ] || lbl="$hn"
            [ $first -eq 1 ] || out+=','
            out+=$(printf '{"name":"%s","c":%d}' "$(jstr "$lbl")" "$(( v / 1000 ))")
            first=0
        done
    done
    echo "$out]"
}

read_storage() {
    # Dedupe by source device (btrfs subvolumes share one device) → one planet per
    # physical filesystem, labelled with its shortest mountpoint (so / wins over /home).
    df -P -B1 -x tmpfs -x devtmpfs -x efivarfs -x squashfs -x overlay \
        -x proc -x sysfs -x cgroup -x cgroup2 -x fuse.portal 2>/dev/null \
    | awk 'NR>1 && $2+0>0 {
        src=$1;
        if (!(src in seen) || length($6) < length(mnt[src])) { mnt[src]=$6 }
        seen[src]=1; cap[src]=$2; usd[src]=$3;
    } END{
        printf "[";
        for (s in seen) {
            printf "%s{\"mount\":\"%s\",\"cap_gb\":%.1f,\"used_pct\":%d}",
                   (n++?",":""), mnt[s], cap[s]/1073741824, int(usd[s]*100/cap[s]);
        }
        printf "]";
    }'
}

# Top processes by CPU or by memory (Config.astrolabeTopSort). Emits up to 10 so the
# Astrolabe panel can show any count up to 10; `pct` is %cpu or %mem accordingly.
read_top() {
    local field="%cpu"
    [ "$sort_mode" = "mem" ] && field="%mem"
    ps -eo comm,$field --sort=-$field --no-headers 2>/dev/null | awk '
        BEGIN{printf "["}
        NR<=10 { gsub(/[\\"]/,"",$1); printf "%s{\"name\":\"%s\",\"pct\":%.0f}", (n++?",":""), $1, $2 }
        END { printf "]" }'
}

while :; do
    now=$(date +%s.%N)

    # ---- CPU per-core ----
    cores='['; first=1
    while read -r tag a b c idle iow irq sirq steal _; do
        case "$tag" in
            cpu[0-9]*) ;;
            *) continue ;;
        esac
        busy=$((a+b+c+irq+sirq+steal))
        total=$((busy+idle+iow))
        pb=${p_busy[$tag]:-0}; pt=${p_total[$tag]:-0}
        dtot=$((total-pt)); dbsy=$((busy-pb))
        util=0
        [ "$dtot" -gt 0 ] && util=$(( dbsy*100/dtot ))
        [ "$util" -lt 0 ] && util=0; [ "$util" -gt 100 ] && util=100
        p_busy[$tag]=$busy; p_total[$tag]=$total
        n=${tag#cpu}
        freq=$(( $(cat /sys/devices/system/cpu/cpu$n/cpufreq/scaling_cur_freq 2>/dev/null || echo 0) / 1000 ))
        [ $first -eq 1 ] || cores+=','
        cores+="{\"util\":$util,\"freq\":$freq}"
        first=0
    done < /proc/stat
    cores+=']'

    # ---- memory ----
    eval "$(awk '
        /^MemTotal:/   {mt=$2}
        /^MemAvailable:/{ma=$2}
        /^SwapTotal:/  {st=$2}
        /^SwapFree:/   {sf=$2}
        END{
            used=mt-ma; rp=(mt>0)?int(used*100/mt):0;
            sp=(st>0)?int((st-sf)*100/st):0;
            printf "mt=%d mu=%d rp=%d sp=%d\n", mt, used, rp, sp
        }' /proc/meminfo)"
    ram_gb=$(awk "BEGIN{printf \"%.1f\", $mt/1048576}")
    used_gb=$(awk "BEGIN{printf \"%.1f\", $mu/1048576}")

    # ---- network ----
    net='['; first=1
    while read -r line; do
        case "$line" in *:*) ;; *) continue ;; esac
        ifc=${line%%:*}; ifc=${ifc// /}
        [ "$ifc" = "lo" ] && continue
        rest=${line#*:}
        set -- $rest
        rx=$1; tx=$9
        prx=${p_rx[$ifc]:-$rx}; ptx=${p_tx[$ifc]:-$tx}
        dt=$(awk "BEGIN{print $now-$p_when}")
        rxm=$(awk "BEGIN{d=$dt; print (d>0)?($rx-$prx)*8/d/1000000:0}")
        txm=$(awk "BEGIN{d=$dt; print (d>0)?($tx-$ptx)*8/d/1000000:0}")
        p_rx[$ifc]=$rx; p_tx[$ifc]=$tx
        state=$(cat /sys/class/net/$ifc/operstate 2>/dev/null || echo unknown)
        up=false; [ "$state" = "up" ] && up=true
        # skip ifaces that are down AND have never moved bytes
        [ "$up" = false ] && [ "$rx" -eq 0 ] && [ "$tx" -eq 0 ] && continue
        [ $first -eq 1 ] || net+=','
        net+=$(printf '{"iface":"%s","rx_mbps":%.1f,"tx_mbps":%.1f,"up":%s}' "$ifc" "$rxm" "$txm" "$up")
        first=0
    done < /proc/net/dev
    net+=']'
    p_when=$now

    # ---- load / uptime ----
    read -r l1 l5 l15 _ < /proc/loadavg
    up_s=$(awk '{print int($1)}' /proc/uptime)
    up_d=$((up_s/86400)); up_h=$(((up_s%86400)/3600)); up_m=$(((up_s%3600)/60))
    uptime_str="${up_d}j ${up_h}h ${up_m}m"

    # ---- slow fields ----
    if [ $((tick % slow_every)) -eq 0 ]; then
        cache_storage=$(read_storage)
        cache_top=$(read_top)
        cache_procs=$(ls -d /proc/[0-9]* 2>/dev/null | wc -l)
        cache_zombie=$(awk '{if($3=="Z")z++} END{print z+0}' /proc/[0-9]*/stat 2>/dev/null)
        cache_gpu=$(read_gpu)
        cache_bat=$(read_bat)
        cache_temps=$(read_temps)
    fi
    tick=$((tick+1))

    temp=$(cpu_temp)

    printf '{"cores":%s,"ram_pct":%d,"swap_pct":%d,"ram_gb":%s,"used_gb":%s,"storage":%s,"net":%s,"cpu_temp":%d,"load":[%s,%s,%s],"uptime":"%s","procs":%s,"zombie":%s,"top":%s,"host":"%s","gpu_pct":%s,"bat_pct":%s,"temps":%s}\n' \
        "$cores" "$rp" "$sp" "$ram_gb" "$used_gb" "$cache_storage" "$net" "$temp" "$l1" "$l5" "$l15" "$uptime_str" "$cache_procs" "$cache_zombie" "$cache_top" "$host" "${cache_gpu:--1}" "${cache_bat:--1}" "${cache_temps:-[]}"

    sleep "$interval"
done
