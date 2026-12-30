#!/usr/bin/env bash
# check-laptop.sh - scripts/laptop.sh and hypr/scripts/lid.sh on a pretend laptop.
# Fake busctl, brightnessctl and hyprctl: no real battery, light or screen is touched.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"; lid="$here/../../hypr/scripts/lid.sh"
t="$(mktemp -d)"; mkdir -p "$t/bin" "$t/run" "$t/sys/power_supply/BAT1" "$t/sys/leds/samsung-galaxybook::kbd_backlight"
export SELENE_SYS="$t/sys" XDG_RUNTIME_DIR="$t/run" HYPRLAND_INSTANCE_SIGNATURE=here T="$t" PATH="$t/bin:$PATH"
echo 1 > "$t/sys/leds/samsung-galaxybook::kbd_backlight/brightness"; echo 3 > "$t/sys/leds/samsung-galaxybook::kbd_backlight/max_brightness"
cat > "$t/bin/busctl" <<'F'
#!/usr/bin/env bash
echo "$*" >> "$T/log"
case "$*" in *Supported) echo "b true" ;; *Enabled) echo "b false" ;; *EndThreshold) echo "u 80" ;; esac
F
printf '#!/bin/sh\necho "brightnessctl $*" >> "$T/log"\n' > "$t/bin/brightnessctl"
printf '#!/bin/sh\ncase "$*" in *monitors*) cat "$T/mons" ;; *) echo "$*" >> "$T/log" ;; esac\n' > "$t/bin/hyprctl"
printf '#!/bin/sh\ncat "$T/headset" 2>/dev/null; [ -s "$T/headset" ]\n' > "$t/bin/headsetcontrol"     # says what the test wants, never the real headset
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
back='output = "eDP-1", mode = "1920x1080@60.0", position = "0x0", scale = 1.5, disabled = false'
echo '[{"name":"FALLBACK","width":1920,"height":1080}]' > "$t/mons"; bash "$lid" check; has "monitor pulled out, only Hyprland's stand-in left: panel comes back" "$back"
echo "[$P,$M]" > "$t/mons"; bash "$lid" closed; echo "[]" > "$t/mons"; : > "$t/log"; bash "$lid" check; has "the same with none at all" "$back"
echo "[$P,$M]" > "$t/mons"; bash "$lid" closed; : > "$t/mons"; : > "$t/log"; bash "$lid" check; has "the same without an answer" "$back"
echo "[$P,$M]" > "$t/mons"; : > "$t/log"; XDG_RUNTIME_DIR="$t/nowhere" bash "$lid" closed 2>/dev/null; is "no way back can be noted: panel stays on" "$(cat "$t/log")" ""
: > "$t/log"; bash "$lid" open; is "opening twice is harmless" "$(cat "$t/log")" ""
m="$t/sys/power_supply/hidpp_battery_0"; mkdir -p "$m"; echo Device > "$m/scope"; echo 18 > "$m/capacity"; printf 'Mouse "X"\t\n' > "$m/model_name"; echo Discharging > "$m/status"
echo System > "$t/sys/power_supply/BAT1/scope"; echo 50 > "$t/sys/power_supply/BAT1/capacity"
is "the mouse is listed, the laptop battery is not" "$(bash "$here/devices.sh" batteries)" '{"name":"Mouse X","pct":18,"charging":false}'
echo unknown > "$m/capacity"; is "an unreadable level is left out" "$(bash "$here/devices.sh" batteries)" ""
# a headset with a dongle of its own: the kernel does not know it, headsetcontrol does
hs() { printf '{"device_count":1,"devices":[{"status":"success","device":"Cloud \\"S\\"","id_vendor":"0x03f0","id_product":"0x02cc","battery":{"status":"%s","level":%s}}]}' "$1" "$2" > "$t/headset"; }
B() { bash "$here/devices.sh" batteries 2>&1; }
hs BATTERY_AVAILABLE 42;    is "a headset is listed" "$(B)" '{"name":"Cloud S","pct":42,"charging":false,"kind":"headset"}'
hs BATTERY_CHARGING 50;     is "a charging headset says so" "$(B)" '{"name":"Cloud S","pct":50,"charging":true,"kind":"headset"}'
hs BATTERY_UNAVAILABLE -1;  is "a headset that is switched off is left out" "$(B)" ""
hs BATTERY_CHARGING -1;     is "no level, no line" "$(B)" ""
echo "no JSON at all" > "$t/headset"; is "nonsense from the tool is left out" "$(B)" ""
hs BATTERY_AVAILABLE 42; echo 60 > "$m/capacity"; is "mouse and headset, one line each" "$(B | jq -r .name | paste -sd,)" "Mouse X,Cloud S"
mkdir -p "$m/device"; echo "HID_ID=0003:000003F0:000002CC" > "$m/device/uevent"; is "a headset the kernel knows too is listed once" "$(B | wc -l)" 1
rm -f "$t/headset"; rm -r "$m/device"; is "without a headset only the mouse" "$(B)" '{"name":"Mouse X","pct":60,"charging":false}'
rm -rf "$t/sys/power_supply" "$t/sys/leds"; is "a desktop has none of it" "$(L status)" '{"limitSupported":false,"limitOn":false,"limitPct":80,"kbd":0,"kbdMax":0}'
mkdir -p "$t/h/.config/hypr" "$t/h/.config/selene"; echo '{}' > "$t/h/.config/selene/selene.json"
HOME="$t/h" SELENE_IDLE_DRY=1 bash "$here/../../hypr/scripts/apply-idle.sh"
is "sleep waits until the screen is locked" "$(grep -c '^ *inhibit_sleep *= *3' "$t/h/.config/hypr/hypridle.conf")" 1
# the shipped file is what the default settings give (its timeouts follow the settings of this machine)
same() { sed 's/timeout  *= *[0-9]*/timeout/' "$1" | sed '/^listener {$/{N;}' | head -12; }
is "the shipped idle file and the generated one agree" "$(same "$here/../../hypr/hypridle.conf")" "$(same "$t/h/.config/hypr/hypridle.conf")"
rm -rf "$t"; [ $bad = 0 ] && echo "laptop: all good"; exit $bad
