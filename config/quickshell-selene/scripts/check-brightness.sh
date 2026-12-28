#!/usr/bin/env bash
# check-brightness.sh - scripts/brightness.sh on pretend machines (desktop, laptop, docked laptop).
# Fake ddcutil/brightnessctl and fake /sys folders: no real screen changes.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
t="$(mktemp -d)"; mkdir -p "$t/bin" "$t/run" "$t/drm" "$t/bl"
export XDG_RUNTIME_DIR="$t/run" SELENE_SYS_DRM="$t/drm" SELENE_SYS_BACKLIGHT="$t/bl" T="$t" PATH="$t/bin:$PATH"
cat > "$t/bin/ddcutil" <<'F'
#!/usr/bin/env bash
echo "$*" >> "$T/ddc.log"
case "$*" in
  detect*) cat "$T/detect" ;;
  *getvcp*) echo "VCP 10 C 70 100" ;;
esac
F
cat > "$t/bin/brightnessctl" <<'F'
#!/usr/bin/env bash
echo "$*" >> "$T/bl.log"
case " $* " in *" set "*) ;; *) echo "intel_backlight,backlight,48000,40%,96000" ;; esac
F
chmod +x "$t"/bin/*
bad=0; is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got '$2', want '$3')"; bad=1; fi; }
b() { bash "$here/brightness.sh" "$@"; }
plug() { rm -rf "$t/drm"/*; for c in "$@"; do mkdir -p "$t/drm/card1-$c"; echo connected > "$t/drm/card1-$c/status"; done; }
fresh() { : > "$t/ddc.log"; : > "$t/bl.log"; }
sets() { grep -c "setvcp 10 $1" "$t/ddc.log"; }

echo "desktop, two monitors"
plug DP-1 DP-2; fresh; printf 'Display 1\n   I2C bus:  /dev/i2c-4\nDisplay 2\n   I2C bus:  /dev/i2c-5\n' > "$t/detect"
is "reads the first monitor"        "$(b get)" 70
b set 55
is "sets both monitors"             "$(sets 55)" 2
is "looks for monitors only once"   "$(grep -c '^detect' "$t/ddc.log")" 1
fresh; SELENE_DDC_BUSES="7" b set 20
is "buses from settings win"        "$(grep -o 'bus 7 setvcp 10 20' "$t/ddc.log")" "bus 7 setvcp 10 20"

printf 'Display 1\n   I2C bus:  /dev/i2c-4\n   DRM connector:    card1-DP-1\nDisplay 2\n   I2C bus:  /dev/i2c-5\n   DRM connector:    card1-DP-2\n' > "$t/detect"
rm -f "$t/run"/*; fresh; b set 60 DP-2:-15
is "one monitor can be darker"      "$(sort "$t/ddc.log" | grep -o 'bus . setvcp.*' | tr '\n' ',')" "bus 4 setvcp 10 60,bus 5 setvcp 10 45,"
fresh; b set 10 DP-2:-40 DP-1:+95
is "corrections stay within 1-100"  "$(sort "$t/ddc.log" | grep -o 'bus . setvcp.*' | tr '\n' ',')" "bus 4 setvcp 10 100,bus 5 setvcp 10 1,"
fresh; b set 50 'DP-2:$(touch x)' DP-1:abc; is "a broken correction is ignored" "$(sets 50)" 2
is "reads back the common level"    "$(b get DP-1:-20)" 90
is "lists the screens by name"      "$(b screens | tr '\n' ' ')" "DP-1 DP-2 "
is "names work with fixed buses"    "$(SELENE_DDC_BUSES="5" b screens)" "DP-2"

echo "laptop, own screen only"
plug eDP-1; mkdir -p "$t/bl/intel_backlight"; fresh
printf 'Invalid display\n   I2C bus:  /dev/i2c-9\n   This is an eDP laptop display\n' > "$t/detect"
is "reads the built-in screen"      "$(b get)" 40
b set 30
is "sets the built-in screen"       "$(grep -c 'set 30%' "$t/bl.log")" 1
is "never pokes the panel over ddc" "$(sets 30)" 0

echo "laptop with a monitor plugged in"
plug eDP-1 DP-1; fresh
printf 'Invalid display\n   I2C bus:  /dev/i2c-9\n\nDisplay 1\n   I2C bus:  /dev/i2c-6\n' > "$t/detect"
b set 45
is "sets the built-in screen"       "$(grep -c 'set 45%' "$t/bl.log")" 1
is "finds the new monitor"          "$(grep -o 'bus 6 setvcp 10 45' "$t/ddc.log")" "bus 6 setvcp 10 45"
is "only that one"                  "$(sets 45)" 1
fresh; b set 900; is "caps at 100"  "$(sets 100)" 1
fresh; b set 0;   is "never fully dark"  "$(grep -c 'set 1%' "$t/bl.log")" 1
fresh; b set junk; is "refuses nonsense" "$(cat "$t/ddc.log" "$t/bl.log")" ""

rm -rf "$t"; [ $bad = 0 ] && echo "brightness: all good"; exit $bad
