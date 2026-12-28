#!/usr/bin/env bash
# laptop.sh status | limit on|off | kbd <level> - the laptop bits the shell cannot reach itself.
#   charge limit   → UPower, which remembers it and asks polkit (no admin rule of our own)
#   keyboard light → brightnessctl on the first *kbd_backlight
set -u
sys="${SELENE_SYS:-/sys/class}"

bat() { for b in "$sys"/power_supply/BAT*; do [ -e "$b" ] && { basename "$b"; return; }; done; }
kbd() { for k in "$sys"/leds/*kbd_backlight; do [ -e "$k" ] && { basename "$k"; return; }; done; }
up()  { busctl "$1" org.freedesktop.UPower "/org/freedesktop/UPower/devices/battery_$(bat)" org.freedesktop.UPower.Device "${@:2}" 2>/dev/null; }
prop() { up get-property "$1" | awk '{ print $2 }'; }

case "${1:-}" in
  status)
    sup=false on=false end=80 k=0 max=0
    if [ -n "$(bat)" ]; then
      [ "$(prop ChargeThresholdSupported)" = true ] && sup=true
      [ "$(prop ChargeThresholdEnabled)" = true ] && on=true
      e="$(prop ChargeEndThreshold)"; case "$e" in ''|*[!0-9]*|0) ;; *) [ "$e" -le 100 ] && end=$e ;; esac
    fi
    d="$(kbd)"; [ -n "$d" ] && { k="$(cat "$sys/leds/$d/brightness")"; max="$(cat "$sys/leds/$d/max_brightness")"; }
    printf '{"limitSupported":%s,"limitOn":%s,"limitPct":%d,"kbd":%d,"kbdMax":%d}\n' "$sup" "$on" "$end" "$k" "$max" ;;
  limit)
    case "${2:-}" in on) v=true ;; off) v=false ;; *) echo "usage: laptop.sh limit on|off" >&2; exit 2 ;; esac
    up call EnableChargeThreshold b "$v" ;;
  kbd)
    case "${2:-}" in ''|*[!0-9]*) echo "usage: laptop.sh kbd <level>" >&2; exit 2 ;; esac
    d="$(kbd)"; [ -n "$d" ] && brightnessctl -q -c leds -d "$d" set "$2" ;;
  *) echo "usage: laptop.sh status | limit on|off | kbd <level>" >&2; exit 2 ;;
esac
