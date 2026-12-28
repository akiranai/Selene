#!/usr/bin/env bash
# devices.sh batteries | cameras | camera-users - small reads the shell cannot do itself.
#   batteries     one {"name","pct","charging"} line per mouse, keyboard, headset… with a battery
#   cameras       the kernel counters that rise while a camera is open (one path per driver)
#   camera-users  the programs holding a camera open
set -u
sys="${SELENE_SYS:-/sys/class}"
case "${1:-}" in
  batteries)
    for d in "$sys"/power_supply/*; do
      [ "$(cat "$d/scope" 2>/dev/null)" = Device ] && [ -r "$d/capacity" ] || continue
      c="$(cat "$d/capacity" 2>/dev/null)"; case "$c" in ''|*[!0-9]*) continue ;; esac
      n="$(tr -d '"\\\n' < "$d/model_name" 2>/dev/null)"
      [ "$(cat "$d/status" 2>/dev/null)" = Charging ] && ch=true || ch=false
      printf '{"name":"%s","pct":%d,"charging":%s}\n' "${n:-$(basename "$d")}" "$c" "$ch"
    done ;;
  cameras)
    for v in "$sys"/video4linux/video*; do r="$v/device/driver/module/refcnt"; [ -r "$r" ] && readlink -f "$r"; done | sort -u ;;
  camera-users)
    find /proc/[0-9]*/fd -lname '/dev/video*' 2>/dev/null | cut -d/ -f3 | sort -u | while read -r p; do cat "/proc/$p/comm" 2>/dev/null; done | sort -u ;;
  *) echo "usage: devices.sh batteries | cameras | camera-users" >&2; exit 2 ;;
esac
exit 0
