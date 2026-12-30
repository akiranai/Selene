#!/usr/bin/env bash
# The Astrolabe's figures (pure shell). One compact JSON object per line on stdout, one line per beat;
# SystemTelemetry.qml runs this while the menu is open and reads the lines.
# Every figure is about NOW: the difference between two looks, never the average since the start.
#   telemetry.sh SECONDS cpu|mem
# It listens, too. One word per line on its input:
#   cpu | mem    the order of the program list; answered at once with the same figures ("again": true)
#   0.5 … 5      a new time between two lines
# Needs coreutils, df and awk; nvidia-smi only where there is such a card.
LC_ALL=C
shopt -s nullglob
sort_mode=cpu; [ "${2:-cpu}" = mem ] && sort_mode=mem
tick=0
ears=1                             # somebody may write to us; 0 once our input is closed

set_beat() {                       # seconds as text → microseconds, without a fork
    [[ $1 =~ ^([0-9]+)(\.([0-9]+))?$ ]] || return
    local f="${BASH_REMATCH[3]}000000"
    beat=$(( 10#${BASH_REMATCH[1]} * 1000000 + 10#${f:0:6} ))
    [ "$beat" -ge 200000 ] || beat=200000
    slow_every=$(( (4000000 + beat / 2) / beat ))          # what changes slowly: about every four seconds
    [ "$slow_every" -le 4 ] || slow_every=4; [ "$slow_every" -ge 1 ] || slow_every=1
}
beat=500000; slow_every=4; set_beat "${1:-0.5}"

declare -A p_busy p_total          # per core: counters at the last look
declare -A p_rx p_tx               # per interface: byte counters at the last look
p_when=0

read -r host < /proc/sys/kernel/hostname || host=selene
page=$(getconf PAGESIZE 2>/dev/null || echo 4096)

storage='[]'; by_cpu='[]'; by_mem='[]'
gpu=-1                             # graphics card in use, %; -1: not known
gpu_c=0                            # its temperature where only its own tool says it
bat=-1                             # battery, %; -1: none
temps='[]'                         # one per device: [{"name": kind or name, "c": degrees}]

jstr() { local s=${1//\\/}; s=${s//\"/}; s=${s//[[:cntrl:]]/}; printf -v "$2" '%s' "$s"; }

# ── cores: use since the last look, and their speed ──
read_cores() {
    local tag a b c idle iow irq sirq steal _ busy total dtot util fr first=1
    cores='['
    while read -r tag a b c idle iow irq sirq steal _; do
        case "$tag" in cpu[0-9]*) ;; *) continue ;; esac
        busy=$((a+b+c+irq+sirq+steal)); total=$((busy+idle+iow))
        dtot=$((total-${p_total[$tag]:-0})); util=0
        [ "$dtot" -gt 0 ] && util=$(( ((busy-${p_busy[$tag]:-0})*100 + dtot/2) / dtot ))
        [ "$util" -lt 0 ] && util=0; [ "$util" -gt 100 ] && util=100
        p_busy[$tag]=$busy; p_total[$tag]=$total
        fr=0; { read -r fr < "/sys/devices/system/cpu/$tag/cpufreq/scaling_cur_freq"; } 2>/dev/null
        [ $first -eq 1 ] || cores+=','
        cores+="{\"util\":$util,\"freq\":$((${fr:-0} / 1000))}"; first=0
    done < /proc/stat
    cores+=']'
}

# ── network: Mb/s per interface since the last look ──
read_net() {
    local line ifc rest now=${EPOCHREALTIME/./} dt rx tx r t up state part first=1
    dt=$((now - p_when)); p_when=$now; net='['
    while read -r line; do
        case "$line" in *:*) ;; *) continue ;; esac
        ifc=${line%%:*}; ifc=${ifc// /}; [ "$ifc" = lo ] && continue
        read -r rx _ _ _ _ _ _ _ tx _ <<< "${line#*:}"
        r=0; t=0
        if [ "$dt" -gt 0 ] && [ -n "${p_rx[$ifc]:-}" ]; then      # bits per microsecond are Mb/s; tenths of it
            r=$(( (rx - p_rx[$ifc]) * 80 / dt )); t=$(( (tx - p_tx[$ifc]) * 80 / dt ))
            [ "$r" -ge 0 ] || r=0; [ "$t" -ge 0 ] || t=0
        fi
        p_rx[$ifc]=$rx; p_tx[$ifc]=$tx
        state=''; { read -r state < "/sys/class/net/$ifc/operstate"; } 2>/dev/null
        up=false; [ "$state" = up ] && up=true
        [ "$up" = false ] && [ "$rx" -eq 0 ] && [ "$tx" -eq 0 ] && continue       # down, and never used
        [ $first -eq 1 ] || net+=','
        printf -v part '{"iface":"%s","rx_mbps":%d.%d,"tx_mbps":%d.%d,"up":%s}' "$ifc" $((r/10)) $((r%10)) $((t/10)) $((t%10)) "$up"
        net+=$part; first=0
    done < /proc/net/dev
    net+=']'
}

# ── programs: the ten busiest since the last look, as a part of the whole PC (so the rows fit the CPU figure),
#    and the ten with most memory. Quiet ones fill the list. ──
snap=''; snap_at=0                 # what every program had used at the last look, and the PC as a whole
read_programs() {
    local _ a b c d e f g h all out
    read -r _ a b c d e f g h _ < /proc/stat; all=$((a+b+c+d+e+f+g+h))
    out=$({ printf '%s\n--\n' "$snap"; cat /proc/[0-9]*/stat 2>/dev/null; } | awk -v dt=$((all - snap_at)) -v fresh="${snap:+1}" -v page="$page" -v memkb="$mt" '
        !seen { if ($0 == "--") seen = 1; else was[$1] = $2; next }
        {
            i = index($0, "("); n = 0; while ((k = index(substr($0, n + 1), ")")) > 0) n += k      # a name may hold brackets
            if ($1 !~ /^[0-9]+$/ || !i || n < i) next
            split(substr($0, n + 2), f, " "); ticks = f[12] + f[13]; id = $1 ":" f[20]
            m++; pid[m] = $1; nm = substr($0, i + 1, n - i - 1); gsub(/[\\"]|[[:cntrl:]]/, "", nm); name[m] = nm
            used[m] = fresh ? ticks - ((id in was) ? was[id] : 0) : 0; if (used[m] < 0) used[m] = 0
            old[m] = ticks; rss[m] = f[22]
            left = left id " " ticks "\n"
        }
        function list(kind,   j, q, best, out, taken) {
            out = "["
            for (j = 0; j < 10 && j < m; j++) {
                best = 0
                for (q = 1; q <= m; q++) if (!(q in taken)) {
                    if (!best) best = q
                    else if (kind == "cpu" ? used[q] > used[best] || (used[q] == used[best] && old[q] > old[best]) : rss[q] > rss[best]) best = q
                }
                taken[best] = 1
                out = out (j ? "," : "") sprintf("{\"name\":\"%s\",\"pct\":%.1f,\"pid\":%d}", name[best], kind == "cpu" ? (dt > 0 ? used[best] * 100 / dt : 0) : (memkb > 0 ? rss[best] * page / 10.24 / memkb : 0), pid[best])
            }
            return out "]"
        }
        END { print list("cpu"); print list("mem"); printf "%s", left }')
    by_cpu=${out%%$'\n'*}; out=${out#*$'\n'}
    by_mem=${out%%$'\n'*}
    snap=${out#*$'\n'}; snap_at=$all
}

# ── memory ──
read_memory() {
    read -r mt rp sp ram_gb used_gb < <(awk '
        /^MemTotal:/ {mt=$2} /^MemAvailable:/ {ma=$2} /^SwapTotal:/ {st=$2} /^SwapFree:/ {sf=$2}
        END { printf "%d %d %d %.1f %.1f\n", mt, (mt ? (mt-ma)*100/mt : 0), (st ? (st-sf)*100/st : 0), mt/1048576, (mt-ma)/1048576 }' /proc/meminfo)
}

# ── graphics card: NVIDIA by its tool, others by the kernel ──
smi=$(command -v nvidia-smi)
read_gpu() {
    local f v
    if [ -n "$smi" ]; then
        IFS=', ' read -r v gpu_c _ < <("$smi" --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null)
        gpu_c=${gpu_c%%.*}; [[ $gpu_c =~ ^[0-9]+$ ]] || gpu_c=0          # newer ones say 42.91
        [[ $v =~ ^[0-9]+$ ]] && { gpu=$v; return; }
    fi
    for f in /sys/class/drm/card*/device/gpu_busy_percent; do
        v=''; { read -r v < "$f"; } 2>/dev/null; [[ $v =~ ^[0-9]+$ ]] && { gpu=$v; return; }
    done
    gpu=-1
}
read_bat() {
    local f v
    for f in /sys/class/power_supply/BAT*/capacity; do
        v=''; { read -r v < "$f"; } 2>/dev/null; [[ $v =~ ^[0-9]+$ ]] && { bat=$v; return; }
    done
    bat=-1
}

# ── temperatures: one per device, its own main sensor. A known kind gets a word the menu translates (cpu, ssd …);
#    a mainboard chip has a dozen inputs, most of them not connected: only the board's own is taken. ──
cpu_file=''
read_temps() {
    local d hn kind f v best first=1 lbl
    temps='['; cpu_file=''
    for d in /sys/class/hwmon/hwmon*; do
        hn=''; { read -r hn < "$d/name"; } 2>/dev/null
        best=0; { read -r best < "$d/temp1_input"; } 2>/dev/null
        [[ $best =~ ^[0-9]+$ ]] || best=0
        case "$hn" in
            k10temp|coretemp|zenpower)      kind=cpu; [ -z "$cpu_file" ] && cpu_file=$d/temp1_input ;;
            amdgpu|radeon)                  kind=amd ;;
            i915|xe)                        kind=intel ;;
            nouveau)                        kind=nvidia ;;
            nvme|drivetemp)                 kind=drive ;;
            spd5118|jc42|ee1004)            kind=ram ;;
            iwlwifi*|mt7*|ath1*|rtw8*)      kind=wifi ;;
            r8169*|igc*|e1000*|igb*|tg3*|atlantic*|enp*|eno*) kind=lan ;;
            pch_*|prom21*)                  kind=chipset ;;
            nct6*|it8*|w83*|f718*|asus*|acpitz|gigabyte_wmi|thinkpad|dell_*) kind=board ;;
            BAT*)                           kind=battery ;;
            *)                              jstr "${hn:-?}" kind ;;
        esac
        if [ "$best" -eq 0 ] && [ "$kind" != board ]; then
            for f in "$d"/temp*_input; do v=0; { read -r v < "$f"; } 2>/dev/null; [[ $v =~ ^[0-9]+$ ]] && [ "$v" -gt "$best" ] && best=$v; done
        fi
        [ "$best" -ge 1000 ] || continue
        [ $first -eq 1 ] || temps+=','
        temps+="{\"name\":\"$kind\",\"c\":$(( (best + 500) / 1000 ))}"; first=0
    done
    [ "$gpu_c" -gt 0 ] && { [ $first -eq 1 ] || temps+=','; temps+="{\"name\":\"nvidia\",\"c\":$gpu_c}"; }
    temps+=']'
}
read_cpu_temp() {
    local v=0; temp=0
    [ -n "$cpu_file" ] && { read -r v < "$cpu_file"; } 2>/dev/null
    [[ $v =~ ^[0-9]+$ ]] && temp=$(( (v + 500) / 1000 ))
}

# A network drive that is gone holds df for ever: from then on only the PC's own drives are asked, and if one of those
# does not answer either, none. Asked again with each new start.
drives=''
read_storage() {
    # one row per device (btrfs subvolumes share one), named after its shortest mount point, so / wins over /home
    [ "$drives" != none ] || return
    local rows
    rows=$(timeout 3 df -P -B1 $drives -x tmpfs -x devtmpfs -x efivarfs -x squashfs -x overlay \
        -x proc -x sysfs -x cgroup -x cgroup2 -x fuse.portal 2>/dev/null)
    if [ $? -eq 124 ]; then
        if [ -z "$drives" ]; then drives=-l; read_storage; else drives=none; fi
        return
    fi
    storage=$(awk 'NR>1 && $2+0>0 {
        src=$1; m=$0; sub(/^([^ ]+ +){5}/, "", m); gsub(/[\\"]/, "", m);     # a mount point may hold spaces
        if (!(src in seen)) order[++n]=src
        if (!(src in seen) || length(m) < length(mnt[src])) { mnt[src]=m }
        seen[src]=1; cap[src]=$2; usd[src]=$3;
    } END{
        printf "[";
        for (i=1; i<=n; i++) { s=order[i]
            printf "%s{\"mount\":\"%s\",\"cap_gb\":%.1f,\"used_pct\":%d}",
                   (i>1?",":""), mnt[s], cap[s]/1073741824, int(usd[s]*100/cap[s]);
        }
        printf "]";
    }' <<< "$rows")
}

emit() {                           # emit [true]: true = the same figures again, only the list has another order
    local up top
    read -r up _ < /proc/uptime; up=${up%%.*}
    [ "$sort_mode" = mem ] && top=$by_mem || top=$by_cpu
    printf '{"cores":%s,"ram_pct":%d,"swap_pct":%d,"ram_gb":%s,"used_gb":%s,"storage":%s,"net":%s,"cpu_temp":%d,"uptime":"%s","top":%s,"top_by":"%s","again":%s,"host":"%s","gpu_pct":%s,"bat_pct":%s,"temps":%s}\n' \
        "$cores" "$rp" "$sp" "$ram_gb" "$used_gb" "$storage" "$net" "$temp" \
        "$((up/86400))j $((up%86400/3600))h $((up%3600/60))m" "$top" "$sort_mode" "${1:-false}" "$host" "$gpu" "$bat" "$temps"
}

rest() {                           # until the next beat, listening
    local till=$(( ${EPOCHREALTIME/./} + beat )) left word rc
    while left=$(( till - ${EPOCHREALTIME/./} )); [ "$left" -gt 0 ]; do
        [ "$left" -le "$beat" ] || left=$beat                       # the clock was set back meanwhile
        printf -v left '%d.%06d' $((left/1000000)) $((left%1000000))
        [ "$ears" = 1 ] || { sleep "$left"; return; }
        IFS= read -r -t "$left" word; rc=$?
        [ $rc -le 128 ] || return                                   # nobody said anything
        if [ $rc -ne 0 ]; then ears=0; continue; fi
        case "$word" in
            cpu|mem) sort_mode=$word; emit true ;;
            [0-9]*)  set_beat "$word"; till=$(( ${EPOCHREALTIME/./} + beat )) ;;
        esac
    done
}

# a first look, so that the first line already knows what happens now
read_memory; read_cores; read_net; read_programs
sleep 0.2 &
early=$!
while :; do
    if [ $((tick % slow_every)) -eq 0 ]; then read_storage; read_gpu; read_bat; read_temps; fi
    [ "$tick" -eq 0 ] && wait "$early"
    if [ "$tick" -le 1 ] || [ $((tick % slow_every)) -eq 0 ]; then read_programs; fi
    read_cores; read_memory; read_net; read_cpu_temp
    tick=$((tick+1))
    emit
    rest
done
