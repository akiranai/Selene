#!/usr/bin/env bash
# capture.sh - the work behind Selene's capture tool (overlays/CaptureState.qml).
#   freeze                        picture of every screen + what is on them, as one JSON line
#   crop   <src> <WxH+X+Y>        saves it to the screenshots folder, copies it, prints the path
#   text   <src> <WxH+X+Y>        prints the text in it (tesseract: English, French, Japanese)
#   qr     <src> <WxH+X+Y>        prints what the codes in it say
#   colour <src> <X,Y>            prints #RRGGBB
#   qrmake                        stdin → a QR picture, prints its path
#   wifi   <network>              a QR picture that joins a phone to a known network, prints its path
#   file   <path> [WxH]           copies an existing picture (always as PNG), cut to that size if it is larger
#   clean                         forgets the frozen pictures
set -u
umask 077
D="${XDG_RUNTIME_DIR:-/tmp}/selene-capture"
SHOTS="${SELENE_SHOTS:-$HOME/Pictures/screenshots}"
have() { command -v "$1" >/dev/null 2>&1; }
# tesseract puts a gap between Japanese signs, where none is written
joined() { python3 -c 'import re, sys; j = "[\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]"; sys.stdin.reconfigure(encoding="utf-8", errors="replace"); sys.stdout.reconfigure(encoding="utf-8"); sys.stdout.write(re.sub(f"(?<={j}) +(?={j})", "", sys.stdin.read()))'; }
geom() { [[ "${1:-}" =~ ^[0-9]+x[0-9]+\+[0-9]+\+[0-9]+$ ]] || { echo "capture.sh: bad area" >&2; exit 2; }; }

case "${1:-}" in
  freeze)
    mkdir -p "$D"; rm -f "${D:?}"/*.ppm
    id="$(date +%s%N)"; mons="$(hyprctl monitors -j)"; wins="$(hyprctl clients -j)"; pos="$(hyprctl cursorpos -j 2>/dev/null)"
    pids=()
    for o in $(jq -r '.[] | select(.disabled != true) | .name' <<<"$mons"); do timeout 5 grim -t ppm -o "$o" "$D/$o-$id.ppm" & pids+=($!); done
    for p in "${pids[@]}"; do wait "$p" || { kill "${pids[@]}" 2>/dev/null; wait; rm -f "${D:?}"/*-"$id".ppm; echo '{"error":"grim"}'; exit 1; }; done
    # windows you can see now: on a shown workspace (by name: a special one has no number), front first
    jq -cn --argjson m "$mons" --argjson c "$wins" --argjson p "${pos:-null}" --arg d "$D" --arg id "$id" '
      ($m | map(.activeWorkspace.name, .specialWorkspace.name)) as $shown
      | { focused: ($m | map(select(.focused)) | .[0].name),
          pointer: (if ($p | type) == "object" then $p else null end),
          files: ($m | map({ key: .name, value: "\($d)/\(.name)-\($id).ppm" }) | from_entries),
          windows: ($c | map(select(.mapped and (.hidden | not) and (.workspace.name as $w | $shown | index($w))))
            | sort_by([(if .workspace.name | startswith("special") then 0 else 1 end), (if .fullscreen > 0 then 0 else 1 end), (if .floating then 0 else 1 end), .focusHistoryID])
            | map(. as $w | { x: .at[0], y: .at[1], w: .size[0], h: .size[1], screen: ($m | map(select(.id == $w.monitor)) | .[0].name) })) }' ;;
  crop)
    geom "${3:-}"; mkdir -p "$SHOTS"; base="$SHOTS/$(date +%Y-%m-%d-%H%M%S)_selene"; f="$base.png"
    n=2; while [ -e "$f" ]; do f="$base-$n.png"; n=$((n+1)); done
    magick "$2" -crop "$3" +repage -define png:compression-level=4 "$f" || { rm -f "$f"; exit 1; }
    have wl-copy && wl-copy -t image/png < "$f"
    echo "$f" ;;
  text)
    geom "${3:-}"; have tesseract || { echo "capture.sh: tesseract is not installed" >&2; exit 3; }
    langs="$(tesseract --list-langs 2>/dev/null | grep -xE 'eng|fra|jpn' | paste -sd+)"
    [ -n "$langs" ] || { echo "capture.sh: no language data" >&2; exit 3; }
    # small screen text reads far better enlarged, grey, and dark on light
    m="$(magick "$2" -crop "$3" +repage -colorspace Gray -format '%[fx:mean]' info:)"
    neg=(); awk "BEGIN{exit !($m < 0.5)}" && neg=(-negate)
    magick "$2" -crop "$3" +repage -colorspace Gray "${neg[@]}" -resize 300% -bordercolor white -border 20 png:- \
      | timeout 25 tesseract - - -l "$langs" --psm 6 2>/dev/null | joined | sed -e 's/[[:space:]]*$//' | sed -e '/./,$!d' ;;
  qr)
    geom "${3:-}"; have zbarimg || { echo "capture.sh: zbar is not installed" >&2; exit 3; }
    # raw bytes when they are proper UTF-8 (zbar guesses an alphabet otherwise, and often wrongly)
    pic() { magick "$1" -crop "$2" +repage png:-; }
    raw="$(pic "$2" "$3" | timeout 10 zbarimg -q --raw --oneshot -Sbinary - 2>/dev/null | tr -d '\0' | iconv -f utf-8 -t utf-8 2>/dev/null)" && [ -n "$raw" ] && { printf '%s\n' "$raw"; exit 0; }
    pic "$2" "$3" | timeout 10 zbarimg -q --raw - 2>/dev/null; exit 0 ;;
  colour)
    [[ "${3:-}" =~ ^[0-9]+,[0-9]+$ ]] || exit 2
    magick "$2[1x1+${3%,*}+${3#*,}]" -depth 8 txt:- | grep -m1 -oiE '#[0-9A-F]{6}' ;;
  qrmake)
    have qrencode || { echo "capture.sh: qrencode is not installed" >&2; exit 3; }
    mkdir -p "$D"; rm -f "${D:?}"/code-*.png; f="$D/code-$(date +%s%N).png"
    # a code holds 2331 bytes at this strength, 2953 at the lowest: more is said, not cut
    cat > "$f.txt"; n=$(stat -c %s "$f.txt"); l=M; [ "$n" -gt 2331 ] && l=L
    [ "$n" -gt 2953 ] && { rm -f "$f.txt"; echo long; exit 0; }
    qrencode -8 -r "$f.txt" -o "$f" -s 12 -m 3 -l $l && echo "$f"; rm -f "$f.txt" ;;
  wifi)
    esc() { sed 's/[\\;,:"]/\\&/g'; }
    ssid="${2:-}"; [ -n "$ssid" ] || exit 2
    id="$(nmcli -t -f UUID,TYPE connection show 2>/dev/null | sed -n 's/:802-11-wireless$//p' | while read -r u; do
            [ "$(nmcli -e no -g 802-11-wireless.ssid connection show "$u" 2>/dev/null)" = "$ssid" ] && { echo "$u"; break; }; done)"
    [ -n "$id" ] || { echo none; exit 0; }
    km="$(nmcli -e no -g 802-11-wireless-security.key-mgmt connection show "$id" 2>/dev/null)"
    case "$km" in ""|none|owe) t=nopass ;; wpa-psk|sae) t=WPA ;; *) echo none; exit 0 ;; esac      # a company login has no key to share
    { printf 'WIFI:T:%s;S:%s;' "$t" "$(printf %s "$ssid" | esc)"
      [ $t = WPA ] && { printf 'P:'; nmcli -s -e no -g 802-11-wireless-security.psk connection show "$id" 2>/dev/null | tr -d '\n' | esc; printf ';'; }
      [ "$(nmcli -e no -g 802-11-wireless.hidden connection show "$id" 2>/dev/null)" = yes ] && printf 'H:true;'
      printf ';'; } | bash "$0" qrmake ;;
  file)
    [ -f "${2:-}" ] || exit 1
    [ -n "${3:-}" ] && [ "$(magick identify -format '%wx%h ' "$2" 2>/dev/null | cut -d' ' -f1)" != "$3" ] && geom "$3+0+0" && magick "$2" -crop "$3+0+0" +repage "$2"
    if [ "$(head -c 4 "$2" | tail -c 3)" = PNG ]; then wl-copy -t image/png < "$2"; else magick "${2}[0]" png:- | wl-copy -t image/png; fi ;;
  clean)
    rm -f "${D:?}"/*.ppm ;;
  *) sed -n '2,11p' "$0" >&2; exit 2 ;;
esac
