#!/usr/bin/env bash
# build-cursor-theme.sh [--if-changed] - draws the mouse pointers (pointer-theme.py) in the colours of the palette into
# ~/.local/share/icons/Selene-cursors and shows them at once. It runs after a change of palette (apply-palette.sh), after
# another kind of pointer, colour or size (Settings), and once at install.
# Colours: those chosen in Settings, else those of the palette: the two of its northern light (palette.json), or its gold.
#   --if-changed   does nothing when the colours, the size and the drawings are still those of the last time
set -eu
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; conf="$HOME/.config/selene"; out="$HOME/.local/share/icons/Selene-cursors"
command -v jq >/dev/null || { echo "jq required"; exit 1; }
exec 9> "${XDG_RUNTIME_DIR:-/tmp}/selene-pointer-$UID.lock"; flock 9      # one after the other: the settings below are those of now

# read FILE FILTER PATTERN: one value, or nothing when it is missing or not what it should be
read_() { jq -r "$2 // empty" "$1" 2>/dev/null | grep -Ex "$3" || true; }
colour() { read_ "$conf/$1" "$2" '#[0-9a-fA-F]{6}'; }
size="$(read_ "$conf/selene.json" .cursorSize '[1-9][0-9]{0,2}')"; size="${size:-24}"
night="$(colour selene.json .paletteTokens.midnight)"
if [ -n "$(read_ "$conf/selene.json" .cursorLook golden)" ]; then
  body="$(colour selene.json .cursorBodyColor)";    [ -n "$body" ] || body="$(colour selene.json .paletteTokens.gold)"
  line="$(colour selene.json .cursorOutlineColor)"; [ -n "$line" ] || line="$night"
  second="$(colour selene.json .paletteTokens.indigo)"
  colours=(look=golden ${body:+"body=$body"} ${line:+"line=$line"} ${second:+"second=$second"})      # what is missing: Selene's own, as pointer-theme.py has them
else
  low="$(colour selene.json .cursorLightColor)";   [ -n "$low" ]  || low="$(colour palette.json '.night["aurora-low"]')"
  high="$(colour selene.json .cursorLightColor2)"; [ -n "$high" ] || high="$(colour palette.json '.night["aurora-high"]')"
  deep="$(colour selene.json .paletteTokens.void)"
  colours=(${low:+"low=$low"} ${high:+"high=$high"} ${night:+"night=$night"} ${deep:+"deep=$deep"})
fi

with="${colours[*]} size=$size $(sha1sum < "$here/pointer-theme.py" | cut -c1-12) $(command -v rsvg-convert xcursorgen | wc -l)"
if [ "${1:-}" = --if-changed ] && [ "$(cat "$out/drawn-with" 2>/dev/null)" = "$with" ]; then echo "the pointer is up to date"; exit 0; fi

mkdir -p "$(dirname "$out")"
echo "pointer: $(python3 "$here/pointer-theme.py" "$out" "${colours[@]}" "size=$size")"
printf '%s\n' "$with" > "$out/drawn-with"

command -v hyprctl >/dev/null || exit 0
# The plugin that lets the pointer grow draws its large pictures only when the theme has another name or size, so without this it would
# go on showing the old ones: ask it for one pixel more, or for that pixel less again. Its own size is 1.5 times the largest growth.
was="$(hyprctl getoption plugin:dynamic_cursors:hyprcursor:resolution -j 2>/dev/null | jq -r '.int // empty' 2>/dev/null || true)"
if [ -n "$was" ]; then
  base="$(hyprctl getoption plugin:dynamic_cursors:shake:base -j 2>/dev/null | jq -r '.float // empty' 2>/dev/null || true)"
  own="$(awk -v s="$size" -v b="${base:-4}" 'BEGIN { print int(s * b * 1.5 + 0.5) }')"; [ "$was" = -1 ] && was="$own"
  hyprctl eval "hl.config({ plugin = { dynamic_cursors = { hyprcursor = { resolution = $([ "$was" = "$own" ] && echo $((own + 1)) || echo "$own") } } } })" >/dev/null 2>&1 || true
fi
hyprctl setcursor Selene-cursors "$size" >/dev/null 2>&1 || true
