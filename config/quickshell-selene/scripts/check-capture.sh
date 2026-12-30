#!/usr/bin/env bash
# check-capture.sh - capture-logic.js and scripts/capture.sh. Fake screens and clipboard: nothing
# is captured, saved or copied for real.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bad=0
bash scripts/js-check.sh capture-logic.js <<'J' || bad=1
var a = { name: "A", x: 440, y: 0, w: 2560, h: 1440, k: 1 }, b = { name: "B", x: 0, y: 1440, w: 1280, h: 720, k: 1.5 }
var wins = [ { screen: "A", x: 540, y: 100, w: 300, h: 200 }, { screen: "A", x: 440, y: 0, w: 2560, h: 1440 }, { screen: "B", x: -50, y: 1440, w: 400, h: 300 } ]
is("a drag works in any direction", rect(300, 200, 100, 50, 2560, 1440), { x: 100, y: 50, w: 200, h: 150 })
is("and stops at the edge", rect(1200, 700, 5000, -20, 1280, 720), { x: 1200, y: 0, w: 80, h: 700 })
is("a shaky click is not a drag", [isDrag({ w: 3, h: 40 }), isDrag({ w: 6, h: 6 })], [false, true])
is("the front window wins", windowAt(150, 150, a, wins), { x: 100, y: 100, w: 300, h: 200 })
is("a window half off the screen is cut", windowAt(10, 10, b, wins), { x: 0, y: 0, w: 350, h: 300 })
is("no window there: the whole screen", clickTarget("picture", 900, 600, b, wins), { x: 0, y: 0, w: 1280, h: 720 })
is("monitor mode ignores windows", clickTarget("monitor", 150, 150, a, wins), { x: 0, y: 0, w: 2560, h: 1440 })
is("scaled screens use real pixels", geometry({ x: 10, y: 20, w: 100, h: 33 }, 1.5), "150x50+15+30")
is("a full scaled screen is complete", geometry({ x: 0, y: 0, w: 1280, h: 720 }, 1.5), "1920x1080+0+0")
is("the recorder gets desktop places", desktopRegion({ x: 100, y: 50, w: 640, h: 360 }, b), "640x360+100+1490")
is("web links only", [link(" https://a.example/x?y=1 "), link("javascript:alert(1)"), link("https://a b"), link("file:///etc/passwd"), link("WIFI:S:home;;")], ["https://a.example/x?y=1", "", "", "", ""])
var h = arrowHead(0, 0, 100, 0, 20); is("arrow barbs sit behind the tip", [h[0].x < 100, Math.round(h[0].y + h[1].y)], [true, 0])
J
t="$(mktemp -d)"; trap 'rm -rf "${t:?}"' EXIT; mkdir -p "$t/bin" "$t/run"
export T="$t" XDG_RUNTIME_DIR="$t/run" SELENE_SHOTS="$t/shots" PATH="$t/bin:$PATH"
printf '#!/bin/sh\ncat > "$T/clip"\n' > "$t/bin/wl-copy"
printf '#!/bin/sh\nfor f; do :; done; echo P > "$f"\n' > "$t/bin/grim"
cat > "$t/bin/hyprctl" <<'F'
#!/bin/sh
case "$1" in
monitors) echo '[{"id":0,"name":"A","focused":false,"activeWorkspace":{"id":1,"name":"1"},"specialWorkspace":{"type":"","name":""}},{"id":1,"name":"B","focused":true,"activeWorkspace":{"id":2,"name":"2"},"specialWorkspace":{"type":"special","name":"special:magic"}}]' ;;
*) echo '[{"mapped":true,"hidden":false,"at":[1,2],"size":[3,4],"workspace":{"id":1,"name":"1"},"floating":false,"fullscreen":0,"focusHistoryID":0,"monitor":0},
{"mapped":true,"hidden":false,"at":[5,6],"size":[7,8],"workspace":{"id":1,"name":"1"},"floating":true,"fullscreen":0,"focusHistoryID":3,"monitor":0},
{"mapped":true,"hidden":false,"at":[0,0],"size":[1,1],"workspace":{"id":7,"name":"7"},"floating":true,"fullscreen":0,"focusHistoryID":1,"monitor":0},
{"mapped":true,"hidden":false,"at":[0,0],"size":[2,2],"workspace":{"type":"special","name":"special:minimized"},"floating":false,"fullscreen":0,"focusHistoryID":2,"monitor":1},
{"mapped":true,"hidden":false,"at":[9,9],"size":[9,9],"workspace":{"type":"special","name":"special:magic"},"floating":false,"fullscreen":0,"focusHistoryID":4,"monitor":1}]' ;;
esac
F
chmod +x "$t"/bin/*
C() { bash scripts/capture.sh "$@"; }
is() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got '$2', want '$3')"; bad=1; fi; }
j="$(C freeze)"
is "freezes every screen"             "$(jq -r '.files | keys | join(" ")' <<<"$j")" "A B"
is "knows the screen in use"          "$(jq -r .focused <<<"$j")" "B"
is "hidden workspaces and windows put away do not count, front first" "$(jq -c '[.windows[].x]' <<<"$j")" "[9,5,1]"
is "frozen pictures are private"      "$(stat -c %a "$t/run/selene-capture")" 700
C clean; is "and are thrown away"     "$(find "$t/run" -name '*.ppm' | wc -l)" 0
magick -size 400x200 xc:'#102030' -fill '#C08040' -draw 'rectangle 100,50 199,99' "$t/s.ppm"
f="$(C crop "$t/s.ppm" 100x50+100+50)"
is "cuts exactly the area"            "$(magick "$f" -format '%wx%h %[hex:p{0,0}] %[hex:p{99,49}]' info:)" "100x50 C08040 C08040"
is "copies it too"                    "$(cmp "$f" "$t/clip" && echo same)" same
C crop "$t/s.ppm" 10x10+0+0 >/dev/null; C crop "$t/s.ppm" 10x10+0+0 >/dev/null
is "never overwrites a picture"       "$(find "$t/shots" -name '*.png' | wc -l)" 3
magick -size 41x31 xc:'#102030' "$t/e.png"; C file "$t/e.png" 40x30
is "an edited picture keeps its size" "$(magick "$t/e.png" -format '%wx%h%O' info:)" "40x30+0+0"
is "another one is left as it was"    "$(a="$(cksum < "$f")"; C file "$f"; [ "$a" = "$(cksum < "$f")" ] && echo same)" same
mkdir "$t/b2"; printf '#!/bin/sh\nfor f; do :; done; echo half > "$f"; exit 1\n' > "$t/b2/magick"      # a full disk
printf '#!/bin/sh\nfor f; do :; done; case "$f" in */A-*) exit 1 ;; esac; echo P > "$f.part"; sleep 0.3; mv "$f.part" "$f"\n' > "$t/b2/grim"; chmod +x "$t"/b2/*
is "half a picture is not kept"       "$(PATH="$t/b2:$PATH" C crop "$t/s.ppm" 10x10+0+0; find "$t/shots" -name '*.png' | wc -l)" 3
is "one screen fails: no pictures left" "$(PATH="$t/b2:$PATH" C freeze; sleep 0.5; find "$t/run" -name '*.ppm' | wc -l)" $'{"error":"grim"}\n0'
is "reads one colour"                 "$(C colour "$t/s.ppm" 150,70)" "#C08040"
is "refuses a broken area"            "$(C crop "$t/s.ppm" '1x1+0+0;ls' 2>/dev/null; echo $?)" 2
if command -v qrencode >/dev/null && command -v zbarimg >/dev/null; then
  q="$(printf 'https://example.org/?a=é' | C qrmake)"
  is "a code made here reads back"    "$(C qr "$q" "$(magick "$q" -format '%wx%h+0+0' info:)")" "https://example.org/?a=é"
  q="$(head -c 2600 /dev/zero | tr '\0' a | C qrmake)"
  is "2,600 characters still fit"     "$(C qr "$q" "$(magick "$q" -format '%wx%h+0+0' info:)" | tr -d '\n' | wc -c)" 2600
  is "too long is said, never cut"    "$(head -c 3000 /dev/zero | tr '\0' a | C qrmake)" long
  is "no code: nothing, no error"     "$(C qr "$t/s.ppm" 400x200+0+0; echo $?)" 0
fi
if command -v tesseract >/dev/null; then
  magick -size 700x80 xc:'#0b1030' -fill '#e8ecff' -pointsize 30 -gravity center -annotate 0 'Moonrise at nine' "$t/x.ppm"
  is "reads light text on dark"       "$(C text "$t/x.ppm" 700x80+0+0)" "Moonrise at nine"
  jp="$(fc-match -f '%{file}' 'sans:lang=ja' 2>/dev/null)"
  if tesseract --list-langs 2>/dev/null | grep -qx jpn && [ -n "$jp" ]; then
    magick -size 900x70 xc:'#0b1030' -font "$jp" -fill '#e8ecff' -pointsize 28 -gravity center -annotate 0 '今夜の月はとてもきれいです' "$t/j.ppm"
    is "no gaps between Japanese signs" "$(C text "$t/j.ppm" 900x70+0+0)" "今夜の月はとてもきれいです"
  fi
else echo "  --    text recognition not tested: tesseract is not installed"; fi
[ "$bad" = 0 ] && echo "capture: all good"; exit $bad
