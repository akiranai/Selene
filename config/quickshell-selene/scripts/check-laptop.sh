#!/usr/bin/env bash
# check-laptop.sh - scripts/laptop.sh and hypr/scripts/lid.sh on a pretend laptop.
# Fake busctl, brightnessctl and hyprctl: no real battery, light or screen is touched.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"; lid="$here/../../hypr/scripts/lid.sh"
t="$(mktemp -d)"; mkdir -p "$t/bin" "$t/run" "$t/sys/power_supply/BAT1" "$t/sys/leds/samsung-galaxybook::kbd_backlight"
export SELENE_SYS="$t/sys" XDG_RUNTIME_DIR="$t/run" T="$t" PATH="$t/bin:$PATH"
echo 1 > "$t/sys/leds/samsung-galaxybook::kbd_backlight/brightness"; echo 3 > "$t/sys/leds/samsung-galaxybook::kbd_backlight/max_brightness"
cat > "$t/bin/busctl" <<'F'
#!/usr/bin/env bash
echo "$*" >> "$T/log"
case "$*" in *Supported) echo "b true" ;; *Enabled) echo "b false" ;; *EndThreshold) echo "u 80" ;; esac
F
printf '#!/bin/sh\necho "brightnessctl $*" >> "$T/log"\n' > "$t/bin/brightnessctl"
printf '#!/bin/sh\ncase "$*" in *monitors*) cat "$T/mons" ;; *) echo "$*" >> "$T/log" ;; esac\n' > "$t/bin/hyprctl"
chmod +x "$t"/bin/*
bad=0; is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got '$2', want '$3')"; bad=1; fi; }
has() { if grep -qF -- "$2" "$t/log"; then echo "  ok    $1"; else echo "  FAIL  $1 (log: $(cat "$t/log"))"; bad=1; fi; }
L() { bash "$here/laptop.sh" "$@"; }
P='{"name":"eDP-1","width":1920,"height":1080,"refreshRate":60.0,"x":0,"y":0,"scale":1.5}'
M='{"name":"DP-1","width":3440,"height":1440,"refreshRate":59.97,"x":1280,"y":0,"scale":1}'

is  "reads limit and keyboard light" "$(L status)" '{"limitSupported":true,"limitOn":false,"limitPct":80,"kbd":1,"kbdMax":3}'
: > "$t/log"; L limit on;  has "limit on goes through UPower" "battery_BAT1 org.freedesktop.UPower.Device EnableChargeThreshold b true"
: > "$t/log"; L kbd 2;     has "sets the keyboard light" "-d samsung-galaxybook::kbd_backlight set 2"
: > "$t/log"; L kbd x 2>/dev/null; is "refuses nonsense" "$(cat "$t/log")" ""

echo "[$P]" > "$t/mons"; : > "$t/log"; bash "$lid" closed
is  "lid closed, no monitor: left to suspend" "$(cat "$t/log")" ""
echo "[$P,$M]" > "$t/mons"; bash "$lid" closed; has "lid closed with a monitor: panel off" 'output = "eDP-1", disabled = true'
echo "[$M]" > "$t/mons"; : > "$t/log"; bash "$lid" check; is "still a screen on: nothing to do" "$(cat "$t/log")" ""
echo "[]" > "$t/mons"; bash "$lid" check;  has "monitor pulled out: panel comes back" 'output = "eDP-1", mode = "1920x1080@60.0", position = "0x0", scale = 1.5, disabled = false'
: > "$t/log"; bash "$lid" open; is "opening twice is harmless" "$(cat "$t/log")" ""
m="$t/sys/power_supply/hidpp_battery_0"; mkdir -p "$m"; echo Device > "$m/scope"; echo 18 > "$m/capacity"; echo 'Mouse "X"' > "$m/model_name"; echo Discharging > "$m/status"
echo System > "$t/sys/power_supply/BAT1/scope"; echo 50 > "$t/sys/power_supply/BAT1/capacity"
is "the mouse is listed, the laptop battery is not" "$(bash "$here/devices.sh" batteries)" '{"name":"Mouse X","pct":18,"charging":false}'
echo unknown > "$m/capacity"; is "an unreadable level is left out" "$(bash "$here/devices.sh" batteries)" ""
rm -rf "$t/sys/power_supply" "$t/sys/leds"; is "a desktop has none of it" "$(L status)" '{"limitSupported":false,"limitOn":false,"limitPct":80,"kbd":0,"kbdMax":0}'
mkdir -p "$t/h/.config/hypr" "$t/h/.config/selene"; echo '{}' > "$t/h/.config/selene/selene.json"
HOME="$t/h" SELENE_IDLE_DRY=1 bash "$here/../../hypr/scripts/apply-idle.sh"
is "sleep waits until the screen is locked" "$(grep -c '^ *inhibit_sleep *= *3' "$t/h/.config/hypr/hypridle.conf")" 1
# the shipped file is what the default settings give (its timeouts follow the settings of this machine)
same() { sed 's/timeout  *= *[0-9]*/timeout/' "$1" | sed '/^listener {$/{N;}' | head -12; }
is "the shipped idle file and the generated one agree" "$(same "$here/../../hypr/hypridle.conf")" "$(same "$t/h/.config/hypr/hypridle.conf")"
rm -rf "$t"; [ $bad = 0 ] && echo "laptop: all good"; exit $bad
