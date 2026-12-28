#!/usr/bin/env bash
# check-clip.sh - pinned pictures (clip.sh), "paste directly" (paste.sh) and a network as a QR code
# (capture.sh wifi), with stand-ins for cliphist, wl-copy, hyprctl and nmcli.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; bad=0
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT; mkdir "$t/bin"
is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got [$2], want [$3])"; bad=1; fi; }
export XDG_DATA_HOME="$t/data" XDG_RUNTIME_DIR="$t" SELENE_PASTE_WAIT=0 T="$t" PATH="$t/bin:$PATH"
magick -size 20x20 xc:red "$t/p.png"
cat > "$t/bin/cliphist" <<'S'
#!/bin/sh
[ "$2" = 7 ] && cat "$T/p.png"; [ "$2" = 8 ] && echo text; exit 0
S
cat > "$t/bin/wl-copy" <<'S'
#!/bin/sh
echo "$*" > "$T/copied"; cat > "$T/bytes"
S
cat > "$t/bin/hyprctl" <<'S'
#!/bin/sh
case "$1" in activewindow) echo "{\"class\":\"$CLASS\"}" ;; dispatch) echo "$2" > "$T/keys" ;; esac
S
cat > "$t/bin/nmcli" <<'S'
#!/bin/sh
case "$*" in
  *UUID,TYPE*) printf 'u1:802-3-ethernet\nu2:802-11-wireless\nu3:802-11-wireless\nu4:802-11-wireless\n' ;;
  *wireless.ssid*u2) echo 'My;Net' ;; *wireless.ssid*u3) echo Cafe ;; *wireless.ssid*u4) echo Work ;;
  *key-mgmt*u2) echo wpa-psk ;; *key-mgmt*u4) echo wpa-eap ;; *psk*u2) echo 'a:b"c\d' ;; *hidden*u2) echo yes ;; *hidden*) echo no ;;
esac
S
chmod +x "$t"/bin/*
C() { bash "$here/clip.sh" "$@"; }
f="$(C pin 7)"
is "a picture is kept"               "$(cmp -s "$f" "$t/p.png" && echo same)" same
is "the same one is kept once"       "$(C pin 7)" "$f"
is "a text is not a picture"         "$(C pin 8; echo $?)" 1
is "nor is an entry that is gone"    "$(C pin 9; echo $?)" 1
is "nothing half done stays"         "$(ls "$t/data/selene/clipboard" | wc -l)" 1
is "an id is a number"               "$(C pin '7;ls'; echo $?)" 2
C copy "$f"; is "back on the clipboard" "$(cat "$t/copied") $(cmp -s "$t/bytes" "$t/p.png" && echo same)" "-t image/png same"
C drop "$t/p.png"; C drop "$t/data/selene/clipboard/../../../p.png"; is "only its own files go" "$([ -f "$t/p.png" ] && echo there)" there
C drop "$f"; is "forgotten" "$([ -f "$f" ] && echo there)" ""
P() { rm -f "$t/keys"; CLASS="$1" bash "$here/paste.sh"; cat "$t/keys" 2>/dev/null; }
is "pastes in a window"              "$(P firefox | grep -o 'mods = "[A-Z ]*"')" 'mods = "CTRL"'
is "a terminal wants Shift too"      "$(P kitty | grep -o 'mods = "[A-Z ]*"')" 'mods = "CTRL SHIFT"'
is "no window: no keys"              "$(P '')" ""
if command -v qrencode >/dev/null && command -v zbarimg >/dev/null; then
  W() { bash "$here/capture.sh" wifi "$1"; }
  is "a network, special signs escaped" "$(zbarimg -q --raw "$(W 'My;Net')")" 'WIFI:T:WPA;S:My\;Net;P:a\:b\"c\\d;H:true;;'
  is "an open network"               "$(zbarimg -q --raw "$(W Cafe)")" 'WIFI:T:nopass;S:Cafe;;'
  is "a company login is not shared" "$(W Work)" none
  is "an unknown network"            "$(W Nope)" none
fi
[ $bad = 0 ] && echo "clipboard, paste, network code: all good"; exit $bad
