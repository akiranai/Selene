#!/usr/bin/env bash
# devices.sh batteries | cameras | camera-users - small reads the shell cannot do itself.
#   batteries     one {"name","pct","charging"} line per mouse, keyboard… with a battery, headsets also "kind":"headset"
#   cameras       the kernel counters that rise while a camera is open (one path per driver)
#   camera-users  the programs holding a camera open
set -u
sys="${SELENE_SYS:-/sys/class}"
case "${1:-}" in
  batteries)
    known=""
    for d in "$sys"/power_supply/*; do
      [ "$(cat "$d/scope" 2>/dev/null)" = Device ] && [ -r "$d/capacity" ] || continue
      c="$(cat "$d/capacity" 2>/dev/null)"; case "$c" in ''|*[!0-9]*) continue ;; esac
      n="$(tr -d '"\\\000-\037' < "$d/model_name" 2>/dev/null)"
      [ "$(cat "$d/status" 2>/dev/null)" = Charging ] && ch=true || ch=false
      printf '{"name":"%s","pct":%d,"charging":%s}\n' "${n:-$(basename "$d")}" "$c" "$ch"
      known="$known $(sed -n 's/^HID_ID=.*:0000\(....\):0000\(....\)$/\1:\2/p' "$d/device/uevent" 2>/dev/null)"
    done
    # a headset with a dongle of its own is unknown to the kernel; headsetcontrol, if it is installed, can ask most of them
    command -v headsetcontrol >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || exit 0
    timeout -k 2 8 headsetcontrol -b -o json 2>/dev/null | jq -c --arg known "${known,,}" '.devices[]?
      | select((.battery.status | IN("BATTERY_AVAILABLE", "BATTERY_CHARGING")) and (.battery.level | type == "number" and . >= 0 and . <= 100))
      | select("\(.id_vendor[2:]):\(.id_product[2:])" as $id | $known | contains($id) | not)
      | { name: (.device // .product // "?" | gsub("[\"\\\\\n]"; "")), pct: (.battery.level | round), charging: (.battery.status == "BATTERY_CHARGING"), kind: "headset" }' 2>/dev/null ;;
  cameras)
    for v in "$sys"/video4linux/video*; do r="$v/device/driver/module/refcnt"; [ -r "$r" ] && readlink -f "$r"; done | sort -u ;;
  camera-users)
    find /proc/[0-9]*/fd -lname '/dev/video*' 2>/dev/null | cut -d/ -f3 | sort -u | while read -r p; do cat "/proc/$p/comm" 2>/dev/null; done | sort -u ;;
  *) echo "usage: devices.sh batteries | cameras | camera-users" >&2; exit 2 ;;
esac
exit 0
